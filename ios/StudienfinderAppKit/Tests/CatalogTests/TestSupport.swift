import Compression
import CryptoKit
import Foundation
import Synchronization
@testable import Catalog

// Hilfen für die Katalog-Tests. Grundlage ist das echte, mit dem Entwicklungsschlüssel signierte Release unter
// `Fixtures/release` (erzeugt von backend/studienfinder/publish.py). Abgewandelte Releases werden mit einem
// Testschlüssel neu signiert, der dem Store als zusätzlicher vertrauenswürdiger Schlüssel übergeben wird.

enum Fixture {
    /// Release-Layout: manifest.json, manifest.sig, NOTICE.txt, packs/…, places/…
    static var releaseDirectory: URL {
        guard let fixtures = Bundle.module.url(forResource: "Fixtures", withExtension: nil) else {
            fatalError("Fixtures fehlen im Test-Bundle")
        }
        return fixtures.appending(path: "release", directoryHint: .isDirectory)
    }

    static func manifestData() throws -> Data {
        try Data(contentsOf: releaseDirectory.appending(path: "manifest.json"))
    }

    static func signature() throws -> String {
        try String(contentsOf: releaseDirectory.appending(path: "manifest.sig"), encoding: .utf8)
    }

    static func manifest() throws -> Manifest {
        try Manifest.makeDecoder().decode(Manifest.self, from: manifestData())
    }

    /// Fester Zeitpunkt für Ablaufprüfungen (Fixture läuft am 2026-12-18T23:58:47Z ab).
    static let referenceDate = Timestamp.parse("2026-12-05T12:00:00Z")!
}

/// Testschlüssel (Ed25519) mit `key_id` wie in publish.py.
struct TestSigner {
    let privateKey = Curve25519.Signing.PrivateKey()
    var publicKeyRaw: Data { privateKey.publicKey.rawRepresentation }
    var keyID: String { ManifestVerifier.keyID(forPublicKey: publicKeyRaw) }

    func sign(_ data: Data) throws -> String {
        try privateKey.signature(for: data).base64EncodedString() + "\n"
    }
}

/// Eindeutiges temporäres Verzeichnis; wird mit `remove()` aufgeräumt.
struct TemporaryDirectory {
    let url: URL

    init(_ label: String = "catalog") throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "StudienfinderCatalogTests-\(label)-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func remove() {
        try? FileManager.default.removeItem(at: url)
    }

    func file(_ name: String) -> URL { url.appending(path: name, directoryHint: .notDirectory) }

    func contents() -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: url.path(percentEncoded: false))) ?? [])
    }
}

/// Bearbeitbare Kopie des Fixture-Releases (Release-Layout).
struct ReleaseBuilder {
    let directory: URL

    /// Kopiert das Fixture-Release nach `directory` (muss noch nicht existieren oder leer sein).
    init(copyingFixtureTo directory: URL) throws {
        self.directory = directory
        let fileManager = FileManager.default
        try? fileManager.removeItem(at: directory)
        try fileManager.copyItem(at: Fixture.releaseDirectory, to: directory)
    }

    var manifestURL: URL { directory.appending(path: "manifest.json") }
    var signatureURL: URL { directory.appending(path: "manifest.sig") }

    func manifestObject() throws -> [String: Any] {
        guard let object = try JSONSerialization.jsonObject(with: Data(contentsOf: manifestURL)) as? [String: Any] else {
            throw CatalogError.corrupt("Testmanifest")
        }
        return object
    }

    func manifest() throws -> Manifest {
        try Manifest.makeDecoder().decode(Manifest.self, from: Data(contentsOf: manifestURL))
    }

    /// Ändert das Manifest und signiert es mit `signer` neu (`key_id` wird gesetzt).
    func editManifest(signer: TestSigner, _ edit: (inout [String: Any]) throws -> Void) throws {
        var object = try manifestObject()
        try edit(&object)
        object["key_id"] = signer.keyID
        let data = try JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: manifestURL)
        try signer.sign(data).write(to: signatureURL, atomically: true, encoding: .utf8)
    }

    /// Ersetzt den Inhalt eines Pakets (neuer Hash, neuer Dateiname) und trägt es ins Manifest ein.
    /// Das Manifest muss danach mit `editManifest` neu signiert werden (geschieht hier bereits mit `signer`).
    @discardableResult
    func replacePack(id: String, signer: TestSigner, _ edit: (inout [String: Any]) throws -> Void) throws -> String {
        var object = try manifestObject()
        guard var packs = object["packs"] as? [[String: Any]],
              let index = packs.firstIndex(where: { $0["id"] as? String == id }),
              let oldPath = packs[index]["path"] as? String
        else { throw CatalogError.corrupt("Paket \(id) fehlt") }

        let oldURL = directory.appending(path: oldPath)
        let json = try Gzip.decompress(Data(contentsOf: oldURL))
        guard var pack = try JSONSerialization.jsonObject(with: json) as? [String: Any] else {
            throw CatalogError.corrupt("Paket \(id)")
        }
        try edit(&pack)
        let blob = try GzipWriter.compress(JSONSerialization.data(withJSONObject: pack, options: [.sortedKeys]))
        let digest = ReleaseReader.sha256Hex(blob)
        let newPath = "packs/\(digest).json.gz"
        try FileManager.default.removeItem(at: oldURL)
        try blob.write(to: directory.appending(path: newPath))

        packs[index]["path"] = newPath
        packs[index]["sha256"] = digest
        packs[index]["bytes"] = blob.count
        packs[index]["trial_count"] = (pack["trials"] as? [Any])?.count ?? 0
        object["packs"] = packs
        try editManifest(signer: signer) { $0 = object }
        return newPath
    }

    /// Setzt `rule_schema_version` in den Paketen `packIDs` (`nil` = alle) und im Manifest; signiert mit `signer` neu.
    func setRuleSchemaVersion(_ version: String, packs packIDs: [String]? = nil, signer: TestSigner) throws {
        for id in try packIDs ?? manifest().packs.map(\.id) {
            try replacePack(id: id, signer: signer) { $0["rule_schema_version"] = version }
        }
        try editManifest(signer: signer) { $0["rule_schema_version"] = version }
    }

    /// Pfad eines Pakets laut Manifest.
    func packPath(_ id: String) throws -> String {
        guard let pack = try manifest().packs.first(where: { $0.id == id }) else { throw CatalogError.corrupt(id) }
        return pack.path
    }

    /// Kopiert alle Dateien flach (wie im App-Bundle) nach `target`.
    func flatten(into target: URL) throws {
        let fileManager = FileManager.default
        try fileManager.createDirectory(at: target, withIntermediateDirectories: true)
        guard let enumerator = fileManager.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey]) else { return }
        for case let url as URL in enumerator where (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true {
            try fileManager.copyItem(at: url, to: target.appending(path: url.lastPathComponent))
        }
    }
}

/// Konfiguration mit Entwicklungs- und Testschlüssel.
func testConfiguration(signer: TestSigner? = nil, baseURL: URL? = nil, appVersion: String = "1.0.0") -> CatalogConfiguration {
    var keys = CatalogConfiguration.development.trustedPublicKeys
    if let signer { keys[signer.keyID] = signer.publicKeyRaw }
    return CatalogConfiguration(baseURL: baseURL, trustedPublicKeys: keys, appVersion: appVersion)
}

// MARK: - Fake-CDN

/// CDN-Attrappe: liefert Dateien aus einem Release-Verzeichnis, protokolliert Anfragen, kann Fehler einspeisen.
final class FakeCDN: Sendable {
    static let baseURL = URL(string: "https://cdn.example.test/release")!

    private struct State {
        var directory: URL
        var requests: [String] = []
        var failures: [String: CatalogTransport.Failure] = [:]
        var overrides: [String: Data] = [:]
        var limits: [String: Int] = [:]
    }

    private let state: Mutex<State>

    init(serving directory: URL) {
        state = Mutex(State(directory: directory))
    }

    var requests: [String] { state.withLock { $0.requests } }
    /// Größenlimit der letzten Anfrage je Pfad.
    var limits: [String: Int] { state.withLock { $0.limits } }

    func serve(_ directory: URL) { state.withLock { $0.directory = directory } }
    func fail(_ path: String, with failure: CatalogTransport.Failure?) { state.withLock { $0.failures[path] = failure } }
    func override(_ path: String, with data: Data?) { state.withLock { $0.overrides[path] = data } }
    func resetRequests() { state.withLock { $0.requests = [] } }

    /// Wie der echte Transport: mehr als `limit` Bytes → `.tooLarge`.
    var fetch: CatalogTransport.Fetch {
        { [self] url, limit async throws(CatalogTransport.Failure) -> Data in
            let prefix = Self.baseURL.path() + "/"
            let path = String(url.path().dropFirst(prefix.count))
            let (failure, override, fileURL) = state.withLock { state in
                state.requests.append(path)
                state.limits[path] = limit
                return (state.failures[path], state.overrides[path], state.directory.appending(path: path))
            }
            if let failure { throw failure }
            let data: Data
            if let override {
                data = override
            } else {
                guard let fileData = try? Data(contentsOf: fileURL) else { throw .http(404) }
                data = fileData
            }
            guard data.count <= limit else { throw .tooLarge }
            return data
        }
    }
}

// MARK: - gzip-Erzeugung für Tests (unabhängig von der Implementierung im Modul)

enum GzipWriter {
    struct Options {
        var extra: Data?
        var fileName: String?
        var comment: String?
        var headerCRC = false
    }

    static func compress(_ data: Data, options: Options = Options()) throws -> Data {
        var header = Data([0x1F, 0x8B, 0x08])
        var flags: UInt8 = 0
        if options.headerCRC { flags |= 0x02 }
        if options.extra != nil { flags |= 0x04 }
        if options.fileName != nil { flags |= 0x08 }
        if options.comment != nil { flags |= 0x10 }
        header.append(flags)
        header.append(contentsOf: [0, 0, 0, 0, 0x02, 0xFF])  // MTIME 0, XFL 2, OS unbekannt
        if let extra = options.extra {
            header.append(UInt8(extra.count & 0xFF))
            header.append(UInt8(extra.count >> 8))
            header.append(extra)
        }
        if let name = options.fileName {
            header.append(Data(name.utf8))
            header.append(0)
        }
        if let comment = options.comment {
            header.append(Data(comment.utf8))
            header.append(0)
        }
        if options.headerCRC {
            let crc = bitwiseCRC32(header)
            header.append(UInt8(crc & 0xFF))
            header.append(UInt8((crc >> 8) & 0xFF))
        }
        var result = header
        result.append(try rawDeflate(data))
        result.append(littleEndian: bitwiseCRC32(data))
        result.append(littleEndian: UInt32(truncatingIfNeeded: data.count))
        return result
    }

    /// Bitweise CRC-32 (bewusst ohne Tabelle, als unabhängige Gegenprobe).
    static func bitwiseCRC32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc ^= UInt32(byte)
            for _ in 0..<8 {
                crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xEDB8_8320 : crc >> 1
            }
        }
        return ~crc
    }

    static func rawDeflate(_ data: Data) throws -> Data {
        let stream = UnsafeMutablePointer<compression_stream>.allocate(capacity: 1)
        defer { stream.deallocate() }
        guard compression_stream_init(stream, COMPRESSION_STREAM_ENCODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK else {
            throw CatalogError.corrupt("Encoder")
        }
        defer { compression_stream_destroy(stream) }
        let chunkSize = 64 * 1024
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: chunkSize)
        defer { buffer.deallocate() }
        var output = Data()
        let input = [UInt8](data)
        try input.withUnsafeBufferPointer { source in
            stream.pointee.src_ptr = source.baseAddress ?? UnsafePointer(buffer)
            stream.pointee.src_size = source.count
            while true {
                stream.pointee.dst_ptr = buffer
                stream.pointee.dst_size = chunkSize
                let status = compression_stream_process(stream, Int32(bitPattern: COMPRESSION_STREAM_FINALIZE.rawValue))
                output.append(buffer, count: chunkSize - stream.pointee.dst_size)
                if status == COMPRESSION_STATUS_END { return }
                guard status == COMPRESSION_STATUS_OK else { throw CatalogError.corrupt("Encoder") }
            }
        }
        return output
    }
}

extension Data {
    mutating func append(littleEndian value: UInt32) {
        append(contentsOf: [UInt8(value & 0xFF), UInt8((value >> 8) & 0xFF), UInt8((value >> 16) & 0xFF), UInt8(value >> 24)])
    }
}

/// Deterministische Testdaten (teils komprimierbar, teils zufällig).
func sampleData(count: Int, seed: UInt64) -> Data {
    var state = seed &+ 0x9E37_79B9_7F4A_7C15
    var bytes = [UInt8]()
    bytes.reserveCapacity(count)
    while bytes.count < count {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        let value = UInt8(truncatingIfNeeded: state >> 33)
        // Abschnitte mit Wiederholungen, damit DEFLATE echte Rückverweise erzeugt.
        if value < 96 {
            bytes.append(contentsOf: Array("Studienfinder ".utf8).prefix(count - bytes.count))
        } else {
            bytes.append(value)
        }
    }
    return Data(bytes)
}
