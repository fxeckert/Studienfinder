import Compression
import Foundation

/// gzip-Dekompression (RFC 1952) mit dem Compression-Framework (`COMPRESSION_ZLIB` = rohes DEFLATE, RFC 1951).
///
/// Unterstützt genau ein gzip-Mitglied, wie es `gzip.compress` in `publish.py` erzeugt. Kopffelder FEXTRA, FNAME,
/// FCOMMENT und FHCRC werden gelesen bzw. geprüft; CRC32 und ISIZE am Ende werden immer geprüft. Mehrere
/// aneinandergehängte Mitglieder oder Daten zwischen DEFLATE-Ende und Trailer werden abgelehnt.
public enum Gzip {
    /// Obergrenze für die entpackte Größe (Schutz vor Dekompressionsbomben).
    public static let defaultMaxOutputSize = 256 * 1024 * 1024

    /// Entpackt `data`. Fehler werden als `CatalogError.corrupt` gemeldet.
    public static func decompress(_ data: Data) throws -> Data {
        try decompress(data, maxOutputSize: defaultMaxOutputSize)
    }

    /// Entpackt `data` und bricht ab, sobald mehr als `maxOutputSize` Byte entstehen.
    public static func decompress(_ data: Data, maxOutputSize: Int) throws -> Data {
        try data.withUnsafeBytes { (raw: UnsafeRawBufferPointer) throws -> Data in
            let headerLength = try parseHeader(raw)
            guard raw.count - headerLength >= trailerLength + 2 else {
                throw CatalogError.corrupt("gzip: Daten zu kurz")
            }
            let payload = UnsafeRawBufferPointer(rebasing: raw[headerLength..<(raw.count - trailerLength)])
            let (output, crc) = try inflate(payload, maxOutputSize: maxOutputSize)

            let expectedCRC = readUInt32LE(raw, at: raw.count - trailerLength)
            let expectedSize = readUInt32LE(raw, at: raw.count - 4)
            guard crc == expectedCRC else {
                throw CatalogError.corrupt("gzip: CRC32 stimmt nicht")
            }
            guard UInt32(truncatingIfNeeded: output.count) == expectedSize else {
                throw CatalogError.corrupt("gzip: Länge (ISIZE) stimmt nicht")
            }
            return output
        }
    }

    // MARK: - Kopf (RFC 1952, Abschnitt 2.3)

    private static let trailerLength = 8

    private enum Flag {
        static let text: UInt8 = 0x01
        static let headerCRC: UInt8 = 0x02
        static let extra: UInt8 = 0x04
        static let name: UInt8 = 0x08
        static let comment: UInt8 = 0x10
        static let reserved: UInt8 = 0xE0
    }

    /// Liefert die Länge des Kopfes in Byte.
    static func parseHeader(_ raw: UnsafeRawBufferPointer) throws -> Int {
        guard raw.count >= 10 else { throw CatalogError.corrupt("gzip: Kopf zu kurz") }
        guard raw[0] == 0x1F, raw[1] == 0x8B else { throw CatalogError.corrupt("gzip: keine gzip-Daten") }
        guard raw[2] == 8 else { throw CatalogError.corrupt("gzip: unbekanntes Kompressionsverfahren \(raw[2])") }
        let flags = raw[3]
        guard flags & Flag.reserved == 0 else { throw CatalogError.corrupt("gzip: reservierte Flags gesetzt") }
        // Bytes 4–9: MTIME (4), XFL (1), OS (1) – für die Dekompression ohne Bedeutung.
        var offset = 10

        if flags & Flag.extra != 0 {
            guard raw.count - offset >= 2 else { throw CatalogError.corrupt("gzip: FEXTRA unvollständig") }
            let extraLength = Int(raw[offset]) | Int(raw[offset + 1]) << 8
            offset += 2
            guard raw.count - offset >= extraLength else { throw CatalogError.corrupt("gzip: FEXTRA unvollständig") }
            offset += extraLength
        }
        if flags & Flag.name != 0 {
            offset = try skipZeroTerminated(raw, from: offset, field: "FNAME")
        }
        if flags & Flag.comment != 0 {
            offset = try skipZeroTerminated(raw, from: offset, field: "FCOMMENT")
        }
        if flags & Flag.headerCRC != 0 {
            guard raw.count - offset >= 2 else { throw CatalogError.corrupt("gzip: FHCRC unvollständig") }
            let expected = UInt16(raw[offset]) | UInt16(raw[offset + 1]) << 8
            let actual = UInt16(truncatingIfNeeded: CRC32.checksum(UnsafeRawBufferPointer(rebasing: raw[0..<offset])))
            guard expected == actual else { throw CatalogError.corrupt("gzip: Kopf-Prüfsumme (FHCRC) stimmt nicht") }
            offset += 2
        }
        return offset
    }

    private static func skipZeroTerminated(_ raw: UnsafeRawBufferPointer, from start: Int, field: String) throws -> Int {
        var index = start
        while index < raw.count {
            if raw[index] == 0 { return index + 1 }
            index += 1
        }
        throw CatalogError.corrupt("gzip: \(field) nicht abgeschlossen")
    }

    private static func readUInt32LE(_ raw: UnsafeRawBufferPointer, at offset: Int) -> UInt32 {
        UInt32(raw[offset]) | UInt32(raw[offset + 1]) << 8 | UInt32(raw[offset + 2]) << 16 | UInt32(raw[offset + 3]) << 24
    }

    // MARK: - DEFLATE

    /// Entpackt einen rohen DEFLATE-Datenstrom vollständig und berechnet dabei CRC32 über die Ausgabe.
    ///
    /// Das Compression-Framework übernimmt immer die ganze Eingabe und meldet nicht, wo der DEFLATE-Strom endet.
    /// Deshalb zwei Phasen: erst alle Bytes außer dem letzten ohne `FINALIZE` – endet der Strom schon dort, folgen ihm
    /// fremde Daten (Fehler). Dann das letzte Byte mit `FINALIZE`; erst jetzt muss der Strom enden.
    private static func inflate(_ input: UnsafeRawBufferPointer, maxOutputSize: Int) throws -> (Data, UInt32) {
        guard let source = input.baseAddress?.assumingMemoryBound(to: UInt8.self), input.count >= 2 else {
            throw CatalogError.corrupt("gzip: keine komprimierten Daten")
        }
        let stream = UnsafeMutablePointer<compression_stream>.allocate(capacity: 1)
        defer { stream.deallocate() }
        guard compression_stream_init(stream, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK else {
            throw CatalogError.corrupt("gzip: Dekompressor nicht verfügbar")
        }
        defer { compression_stream_destroy(stream) }

        let chunkSize = 64 * 1024
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: chunkSize)
        defer { buffer.deallocate() }

        stream.pointee.src_ptr = source
        stream.pointee.src_size = input.count - 1
        var finalizing = false
        var output = Data()
        var crc = CRC32()

        while true {
            stream.pointee.dst_ptr = buffer
            stream.pointee.dst_size = chunkSize
            let sourceBefore = stream.pointee.src_size
            let flags = finalizing ? Int32(bitPattern: COMPRESSION_STREAM_FINALIZE.rawValue) : 0
            let status = compression_stream_process(stream, flags)
            let produced = chunkSize - stream.pointee.dst_size
            if produced > 0 {
                guard output.count + produced <= maxOutputSize else {
                    throw CatalogError.corrupt("gzip: entpackte Daten zu groß")
                }
                crc.update(UnsafeRawBufferPointer(start: buffer, count: produced))
                output.append(buffer, count: produced)
            }
            switch status {
            case COMPRESSION_STATUS_END:
                guard finalizing else { throw CatalogError.corrupt("gzip: Daten nach dem Ende des DEFLATE-Stroms") }
                return (output, crc.value)
            case COMPRESSION_STATUS_OK:
                guard produced == 0 && stream.pointee.src_size == sourceBefore else { continue }
                // Kein Fortschritt mehr möglich.
                guard !finalizing else { throw CatalogError.corrupt("gzip: Daten abgeschnitten") }
                finalizing = true
                stream.pointee.src_size += 1  // src_ptr zeigt auf den unverbrauchten Rest, das letzte Byte schließt an
            default:
                throw CatalogError.corrupt("gzip: DEFLATE-Daten fehlerhaft oder abgeschnitten")
            }
        }
    }
}

/// CRC-32 (IEEE 802.3, Polynom 0xEDB88320), wie von gzip verwendet.
struct CRC32: Sendable {
    private(set) var value: UInt32 = 0

    private static let table: [UInt32] = (0..<256).map { index in
        var crc = UInt32(index)
        for _ in 0..<8 {
            crc = crc & 1 != 0 ? 0xEDB8_8320 ^ (crc >> 1) : crc >> 1
        }
        return crc
    }

    mutating func update(_ bytes: UnsafeRawBufferPointer) {
        var crc = ~value
        Self.table.withUnsafeBufferPointer { table in
            for byte in bytes {
                crc = table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8)
            }
        }
        value = ~crc
    }

    static func checksum(_ bytes: UnsafeRawBufferPointer) -> UInt32 {
        var crc = CRC32()
        crc.update(bytes)
        return crc.value
    }

    static func checksum(_ data: Data) -> UInt32 {
        data.withUnsafeBytes { checksum($0) }
    }
}
