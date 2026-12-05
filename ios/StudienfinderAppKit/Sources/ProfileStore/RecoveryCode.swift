import CryptoKit
import Foundation

/// Wiederherstellungscode für Exportdateien: 128 Zufallsbit als 26 Zeichen Base32 (RFC 4648, ohne Auffüllung),
/// angezeigt in Vierergruppen, z. B. `ABCD-EFGH-IJKL-MNOP-QRST-UVWX-YZ`.
///
/// Bei der Eingabe sind Klein-/Großschreibung, Leerzeichen und Bindestriche egal; die im Alphabet nicht
/// vorkommenden Ziffern 0, 1 und 8 werden als O, I und B gelesen.
public enum RecoveryCode {
    /// Anzahl der Code-Zeichen ohne Trennzeichen.
    public static let characterCount = 26
    static let secretByteCount = 16
    static let groupSize = 4
    static let separator: Character = "-"

    private static let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
    private static let values: [Character: UInt32] = Dictionary(
        uniqueKeysWithValues: alphabet.enumerated().map { ($0.element, UInt32($0.offset)) })
    private static let lookalikes: [Character: Character] = ["0": "O", "1": "I", "8": "B"]
    private static let ignored: Set<Character> = [" ", "-", "–", "—", "_", ".", "\t", "\n", "\r"]

    /// `true`, wenn die Eingabe ein formal gültiger Code ist (sagt nichts darüber, ob er zur Datei passt).
    public static func isWellFormed(_ input: String) -> Bool {
        secret(from: input) != nil
    }

    /// Normalisiert eine (Teil-)Eingabe und setzt Bindestriche, z. B. für ein Eingabefeld.
    public static func formatted(_ input: String) -> String {
        group(normalizedCharacters(input))
    }

    // MARK: - Intern

    static func generateSecret() -> Data {
        SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
    }

    static func format(_ secret: Data) -> String {
        group(encode(secret))
    }

    /// Geheimnis aus einem eingegebenen Code oder `nil`, wenn der Code formal ungültig ist.
    static func secret(from input: String) -> Data? {
        let characters = normalizedCharacters(input)
        guard characters.count == characterCount else { return nil }
        return decode(characters)
    }

    private static func normalizedCharacters(_ input: String) -> [Character] {
        input.uppercased().compactMap { character in
            if ignored.contains(character) { return nil }
            return lookalikes[character] ?? character
        }
    }

    private static func group(_ characters: some Collection<Character>) -> String {
        var result = ""
        for (index, character) in characters.enumerated() {
            if index > 0, index.isMultiple(of: groupSize) { result.append(separator) }
            result.append(character)
        }
        return result
    }

    static func encode(_ bytes: Data) -> [Character] {
        var output: [Character] = []
        var buffer: UInt32 = 0
        var bitCount = 0
        for byte in bytes {
            buffer = (buffer << 8) | UInt32(byte)
            bitCount += 8
            while bitCount >= 5 {
                bitCount -= 5
                output.append(alphabet[Int((buffer >> UInt32(bitCount)) & 0x1F)])
            }
            buffer &= (1 << UInt32(bitCount)) - 1
        }
        if bitCount > 0 {
            output.append(alphabet[Int((buffer << UInt32(5 - bitCount)) & 0x1F)])
        }
        return output
    }

    /// Dekodiert genau `characterCount` Zeichen zu `secretByteCount` Byte; die zwei überzähligen Bit müssen 0 sein.
    private static func decode(_ characters: [Character]) -> Data? {
        var output = Data(capacity: secretByteCount)
        var buffer: UInt32 = 0
        var bitCount = 0
        for character in characters {
            guard let value = values[character] else { return nil }
            buffer = (buffer << 5) | value
            bitCount += 5
            if bitCount >= 8 {
                bitCount -= 8
                output.append(UInt8((buffer >> UInt32(bitCount)) & 0xFF))
            }
            buffer &= (1 << UInt32(bitCount)) - 1
        }
        guard output.count == secretByteCount, buffer == 0 else { return nil }
        return output
    }
}
