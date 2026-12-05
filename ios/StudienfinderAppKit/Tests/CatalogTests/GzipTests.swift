import Foundation
import Testing
@testable import Catalog

@Suite("gzip (RFC 1952)")
struct GzipTests {
    @Test("CRC-32 Prüfwert")
    func crc32KnownVector() {
        #expect(CRC32.checksum(Data("123456789".utf8)) == 0xCBF4_3926)
        #expect(CRC32.checksum(Data()) == 0)
        let data = sampleData(count: 10_000, seed: 7)
        #expect(CRC32.checksum(data) == GzipWriter.bitwiseCRC32(data))
    }

    @Test("Echte Pakete und Ortsliste aus publish.py")
    func decompressesRealReleaseFiles() throws {
        let manifest = try Fixture.manifest()
        var trialTotal = 0
        for pack in manifest.packs {
            let compressed = try Data(contentsOf: Fixture.releaseDirectory.appending(path: pack.path))
            let json = try Gzip.decompress(compressed)
            let object = try #require(try JSONSerialization.jsonObject(with: json) as? [String: Any])
            let trials = try #require(object["trials"] as? [[String: Any]])
            #expect(trials.count == pack.trialCount)
            #expect(object["format_version"] as? Int == 1)
            trialTotal += trials.count
            #if os(macOS)
            #expect(json == (try systemGunzip(compressed)), "Abweichung zu /usr/bin/gzip bei \(pack.id)")
            #endif
        }
        #expect(trialTotal == 25)

        let places = try Data(contentsOf: Fixture.releaseDirectory.appending(path: manifest.places.path))
        let placesJSON = try Gzip.decompress(places)
        let object = try #require(try JSONSerialization.jsonObject(with: placesJSON) as? [String: Any])
        #expect((object["places"] as? [Any])?.count == manifest.places.count)
    }

    @Test("Hin und zurück mit allen optionalen Kopffeldern", arguments: [0, 1, 1_000, 70_000, 600_000])
    func roundTripWithHeaderFields(size: Int) throws {
        let data = sampleData(count: size, seed: UInt64(size))
        let variants: [GzipWriter.Options] = [
            .init(),
            .init(extra: Data([0x41, 0x50, 0x02, 0x00, 0x01, 0x02])),
            .init(fileName: "studien.json"),
            .init(comment: "Kommentar äöü"),
            .init(headerCRC: true),
            .init(extra: Data(repeating: 7, count: 300), fileName: "a.json", comment: "c", headerCRC: true),
        ]
        for options in variants {
            let compressed = try GzipWriter.compress(data, options: options)
            #expect(try Gzip.decompress(compressed) == data)
        }
    }

    #if os(macOS)
    @Test("Von /usr/bin/gzip erzeugte Datei mit Dateinamen (FNAME)")
    func systemGzipWithFileName() throws {
        let directory = try TemporaryDirectory("gzip")
        defer { directory.remove() }
        let data = sampleData(count: 200_000, seed: 42)
        let file = directory.file("probe.json")
        try data.write(to: file)
        let compressed = try run("/usr/bin/gzip", ["-c", "-9", "-N", file.path(percentEncoded: false)])
        #expect(compressed[3] & 0x08 != 0, "FNAME sollte gesetzt sein")
        #expect(try Gzip.decompress(compressed) == data)
    }
    #endif

    @Test("Fehlerhafte Daten werden abgelehnt")
    func rejectsMalformedInput() throws {
        let data = sampleData(count: 5_000, seed: 3)
        let valid = try GzipWriter.compress(data, options: .init(fileName: "x", headerCRC: true))
        let headerLength = 10 + 2 + 2  // fester Kopf + "x\0" + FHCRC

        func expectCorrupt(_ input: Data, _ comment: Comment) {
            #expect(throws: CatalogError.self, comment) { try Gzip.decompress(input) }
        }

        expectCorrupt(Data(), "leer")
        expectCorrupt(valid.prefix(9), "Kopf zu kurz")
        expectCorrupt(mutate(valid) { $0[0] = 0x1E }, "falsche Kennung")
        expectCorrupt(mutate(valid) { $0[2] = 7 }, "unbekanntes Verfahren")
        expectCorrupt(mutate(valid) { $0[3] |= 0x20 }, "reserviertes Flag")
        expectCorrupt(mutate(valid) { $0[headerLength - 1] ^= 0xFF }, "Kopf-Prüfsumme")
        expectCorrupt(mutate(valid) { $0[headerLength + 3] ^= 0x55 }, "DEFLATE-Daten verändert")
        expectCorrupt(mutate(valid) { $0[$0.count - 6] ^= 0x01 }, "CRC32 falsch")
        expectCorrupt(mutate(valid) { $0[$0.count - 1] ^= 0x01 }, "ISIZE falsch")
        expectCorrupt(valid.prefix(valid.count - 20), "abgeschnitten")
        expectCorrupt(valid + Data([0, 0, 0, 0]), "Daten nach dem Ende")
        expectCorrupt(valid + valid, "mehrere Mitglieder")
        expectCorrupt(Data([0x1F, 0x8B, 0x08, 0x08, 0, 0, 0, 0, 0, 0]) + Data("ohne Ende".utf8), "FNAME ohne Abschluss")
        expectCorrupt(Data([0x1F, 0x8B, 0x08, 0x04, 0, 0, 0, 0, 0, 0, 0xFF, 0x00, 1, 2]), "FEXTRA zu lang")
    }

    @Test("Obergrenze für die entpackte Größe")
    func enforcesOutputLimit() throws {
        let compressed = try GzipWriter.compress(Data(repeating: 0, count: 1_000_000))
        #expect(throws: CatalogError.self) { try Gzip.decompress(compressed, maxOutputSize: 100_000) }
        #expect(try Gzip.decompress(compressed, maxOutputSize: 1_000_000).count == 1_000_000)
    }

    // MARK: - Hilfen

    private func mutate(_ data: Data, _ change: (inout [UInt8]) -> Void) -> Data {
        var bytes = [UInt8](data)
        change(&bytes)
        return Data(bytes)
    }

    #if os(macOS)
    private func systemGunzip(_ data: Data) throws -> Data {
        let directory = try TemporaryDirectory("gunzip")
        defer { directory.remove() }
        let file = directory.file("input.gz")
        try data.write(to: file)
        return try run("/usr/bin/gzip", ["-dc", file.path(percentEncoded: false)])
    }

    private func run(_ executable: String, _ arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CatalogError.corrupt("\(executable) \(process.terminationStatus)") }
        return output
    }
    #endif
}
