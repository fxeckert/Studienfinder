import CryptoKit
import Foundation
import Security
import StudienfinderCore
import Testing

@testable import ProfileStore

private func makeState() throws -> StoredState {
    let profile = try StudienfinderJSON.decodeProfile(from: Data(Fixtures.fictionalProfileJSON.utf8))
    return StoredState(
        profile: profile,
        isExample: true,
        selfAssessment: ["NCT09999999": ["I1": true, "E2": false]],
        placeName: "Köln",
        updatedAt: Date(timeIntervalSince1970: 1_796_342_400.25))
}

private func isExcludedFromBackup(_ url: URL) throws -> Bool {
    let fresh = URL(filePath: url.path(percentEncoded: false))  // ohne zwischengespeicherte Ressourcenwerte
    return try fresh.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true
}

/// Jede Testfunktion bekommt eine eigene Instanz mit frischen temporären Ordnern; `deinit` räumt auf.
@Suite("ProfileStore")
final class ProfileStoreTests: Sendable {
    private let root = FileManager.default.temporaryDirectory
        .appending(path: "ProfileStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    /// Profilordner (wird erst beim Speichern angelegt).
    private var directory: URL { root.appending(path: "Profile", directoryHint: .isDirectory) }
    /// Zweiter Ordner, z. B. für ein „anderes Gerät“ beim Import.
    private var otherDirectory: URL { root.appending(path: "Other", directoryHint: .isDirectory) }
    private var profileFile: URL { directory.appending(path: ProfileStore.fileName) }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    // MARK: Speichern und Laden

    @Test func loadWithoutProfileReturnsNil() async throws {
        let store = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        #expect(try await store.load() == nil)
    }

    @Test func roundTrip() async throws {
        let keys = InMemoryKeyStore()
        let state = try makeState()

        try await ProfileStore(directory: directory, keyStore: keys).save(state)
        // Neue Instanz: liest nur aus Datei und Schlüsselablage.
        let loaded = try await ProfileStore(directory: directory, keyStore: keys).load()

        #expect(loaded == state)
        #expect(loaded?.profile.conditions.first?.diseaseStatus?["locally_advanced"] == false)
        #expect(loaded?.profile.reproductive.postmenopausal == true)
        #expect(try keys.loadKey()?.count == 32)
    }

    @Test func secondSaveReplacesStateAndKeepsKey() async throws {
        let keys = InMemoryKeyStore()
        let store = ProfileStore(directory: directory, keyStore: keys)
        var state = try makeState()
        try await store.save(state)
        let firstKey = try keys.loadKey()

        state.placeName = "Regensburg"
        state.selfAssessment["NCT09999999"]?["I1"] = false
        try await store.save(state)

        #expect(try keys.loadKey() == firstKey)
        #expect(try await store.load() == state)
    }

    @Test func fileIsEncryptedAndUsesVersionedContainer() async throws {
        let store = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        try await store.save(try makeState())

        let raw = try Data(contentsOf: profileFile)
        #expect(raw.prefix(4) == Data("SFPR".utf8))
        #expect(raw[4] == 1)
        for needle in ["Adenokarzinom", "FIKTIV", "P1-test", "Köln", "NCT09999999", "birth_date"] {
            #expect(raw.range(of: Data(needle.utf8)) == nil, "Klartext in der Datei: \(needle)")
        }
    }

    @Test func plaintextIsSnakeCaseJSON() async throws {
        let keys = InMemoryKeyStore()
        try await ProfileStore(directory: directory, keyStore: keys).save(try makeState())

        let key = SymmetricKey(data: try #require(try keys.loadKey()))
        let plaintext = try ProfileContainer.open(try Data(contentsOf: profileFile), key: key)
        let json = try #require(try JSONSerialization.jsonObject(with: plaintext) as? [String: Any])
        #expect(Set(json.keys) == ["profile", "is_example", "self_assessment", "place_name", "updated_at"])
        let profile = try #require(json["profile"] as? [String: Any])
        #expect(profile["birth_date"] as? String == "1965-06-14")
        #expect(json["updated_at"] as? String == "2026-12-04T00:00:00.250Z")
    }

    // MARK: Beschädigte Dateien

    @Test func tamperedFileThrowsCorrupt() async throws {
        let store = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        try await store.save(try makeState())
        var raw = try Data(contentsOf: profileFile)
        raw[raw.count / 2] ^= 0x01
        try raw.write(to: profileFile)

        await #expect(throws: ProfileStoreError.corrupt) { try await store.load() }
    }

    @Test(arguments: [Data(), Data("SFPR".utf8), Data("SFPR\u{01}kurz".utf8), Data("{\"v\":1}".utf8)])
    func malformedFileThrowsCorrupt(content: Data) async throws {
        let store = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        try await store.save(try makeState())
        try content.write(to: profileFile)

        await #expect(throws: ProfileStoreError.corrupt) { try await store.load() }
    }

    @Test func newerContainerVersionThrowsUnsupportedVersion() async throws {
        let store = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        try await store.save(try makeState())
        var raw = try Data(contentsOf: profileFile)
        raw[4] = 2
        try raw.write(to: profileFile)

        await #expect(throws: ProfileStoreError.unsupportedVersion) { try await store.load() }
    }

    @Test func fileWithoutKeyThrowsCorrupt() async throws {
        let keys = InMemoryKeyStore()
        try await ProfileStore(directory: directory, keyStore: keys).save(try makeState())
        try keys.deleteKey()

        await #expect(throws: ProfileStoreError.corrupt) {
            try await ProfileStore(directory: directory, keyStore: keys).load()
        }
    }

    @Test func fileWithForeignKeyThrowsCorrupt() async throws {
        try await ProfileStore(directory: directory, keyStore: InMemoryKeyStore()).save(try makeState())
        let other = InMemoryKeyStore(key: SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) })

        await #expect(throws: ProfileStoreError.corrupt) {
            try await ProfileStore(directory: directory, keyStore: other).load()
        }
    }

    // MARK: Löschen

    @Test func deleteAllRemovesFileAndKey() async throws {
        let keys = InMemoryKeyStore()
        let store = ProfileStore(directory: directory, keyStore: keys)
        try await store.save(try makeState())

        try await store.deleteAll()

        #expect(!FileManager.default.fileExists(atPath: profileFile.path(percentEncoded: false)))
        #expect(try keys.loadKey() == nil)
        #expect(try await store.load() == nil)
    }

    @Test func deleteAllWithoutDataSucceeds() async throws {
        try await ProfileStore(directory: directory, keyStore: InMemoryKeyStore()).deleteAll()
    }

    @Test func saveAfterDeleteAllUsesNewKey() async throws {
        let keys = InMemoryKeyStore()
        let store = ProfileStore(directory: directory, keyStore: keys)
        let state = try makeState()
        try await store.save(state)
        let oldKey = try keys.loadKey()
        try await store.deleteAll()

        try await store.save(state)

        #expect(try keys.loadKey() != oldKey)
        #expect(try await store.load() == state)
    }

    // MARK: Backup und Dateischutz

    @Test func everySaveExcludesFileAndDirectoryFromBackup() async throws {
        let store = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        var state = try makeState()

        try await store.save(state)
        #expect(try isExcludedFromBackup(profileFile))
        #expect(try isExcludedFromBackup(directory))

        // Atomares Schreiben legt eine neue Datei an; das Flag muss danach wieder gesetzt sein.
        state.placeName = "Hamburg"
        try await store.save(state)
        #expect(try isExcludedFromBackup(profileFile))
    }

    #if os(iOS) && !targetEnvironment(simulator)
    /// Nur auf echten Geräten prüfbar: Der Simulator liefert für `.protectionKey` kein Attribut.
    @Test func fileHasCompleteProtection() async throws {
        try await ProfileStore(directory: directory, keyStore: InMemoryKeyStore()).save(try makeState())
        let attributes = try FileManager.default.attributesOfItem(atPath: profileFile.path(percentEncoded: false))
        #expect(attributes[.protectionKey] as? FileProtectionType == .complete)
    }
    #endif

    // MARK: Export und Import

    @Test func exportImportRoundTrip() async throws {
        let state = try makeState()
        let sourceStore = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        try await sourceStore.save(state)

        let (file, code) = try await sourceStore.exportEncrypted()

        let targetKeys = InMemoryKeyStore()
        let targetStore = ProfileStore(directory: otherDirectory, keyStore: targetKeys)
        let imported = try await targetStore.importEncrypted(file, recoveryCode: code)
        #expect(imported == state)
        #expect(try await targetStore.load() == state)
        #expect(try targetKeys.loadKey() != nil)
    }

    @Test func exportFileIsEncryptedWithOwnKey() async throws {
        let keys = InMemoryKeyStore()
        let store = ProfileStore(directory: directory, keyStore: keys)
        try await store.save(try makeState())

        let first = try await store.exportEncrypted()
        let second = try await store.exportEncrypted()

        #expect(first.file.prefix(5) == Data("SFEX".utf8) + [1])
        #expect(first.recoveryCode != second.recoveryCode)
        #expect(first.file != second.file)
        for needle in ["Adenokarzinom", "FIKTIV", "Köln", "NCT09999999"] {
            #expect(first.file.range(of: Data(needle.utf8)) == nil)
        }
        // Der Geräteschlüssel öffnet die Exportdatei nicht.
        let deviceKey = SymmetricKey(data: try #require(try keys.loadKey()))
        #expect(throws: ProfileStoreError.corrupt) { try ProfileContainer.open(first.file, key: deviceKey) }
    }

    @Test func importAcceptsLenientCodeInput() async throws {
        let store = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        let state = try makeState()
        try await store.save(state)
        let (file, code) = try await store.exportEncrypted()

        let typed = " " + code.replacingOccurrences(of: "-", with: " ").lowercased() + "\n"
        #expect(try ProfileStore.decryptExport(file, recoveryCode: typed) == state)
        #expect(try ProfileStore.decryptExport(file, recoveryCode: code.replacingOccurrences(of: "-", with: "")) == state)
    }

    @Test func wrongRecoveryCodeIsRejectedAndKeepsLocalProfile() async throws {
        let sourceStore = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        try await sourceStore.save(try makeState())
        let (file, code) = try await sourceStore.exportEncrypted()

        let targetStore = ProfileStore(directory: otherDirectory, keyStore: InMemoryKeyStore())
        var existing = try makeState()
        existing.placeName = "München"
        existing.isExample = false
        try await targetStore.save(existing)

        let otherCode = RecoveryCode.format(RecoveryCode.generateSecret())
        #expect(otherCode != code)
        await #expect(throws: ProfileStoreError.wrongRecoveryCode) {
            try await targetStore.importEncrypted(file, recoveryCode: otherCode)
        }
        for malformed in ["", "ABCD-EFGH", code + "A", String(code.dropLast()), code.replacingOccurrences(of: "A", with: "9")]
        where malformed != code {
            await #expect(throws: ProfileStoreError.wrongRecoveryCode) {
                try await targetStore.importEncrypted(file, recoveryCode: malformed)
            }
        }
        #expect(try await targetStore.load() == existing)
    }

    @Test func corruptExportFileIsRejected() async throws {
        let store = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        try await store.save(try makeState())
        let (file, code) = try await store.exportEncrypted()

        var tampered = file
        tampered[tampered.count - 20] ^= 0x80
        #expect(throws: ProfileStoreError.corrupt) { try ProfileStore.decryptExport(tampered, recoveryCode: code) }

        #expect(throws: ProfileStoreError.corrupt) { try ProfileStore.decryptExport(file.prefix(40), recoveryCode: code) }
        #expect(throws: ProfileStoreError.corrupt) { try ProfileStore.decryptExport(Data("hallo".utf8), recoveryCode: code) }

        // Die Profildatei des Geräts ist keine Exportdatei.
        let deviceFile = try Data(contentsOf: profileFile)
        #expect(throws: ProfileStoreError.corrupt) { try ProfileStore.decryptExport(deviceFile, recoveryCode: code) }

        var newer = file
        newer[4] = 9
        #expect(throws: ProfileStoreError.unsupportedVersion) { try ProfileStore.decryptExport(newer, recoveryCode: code) }
    }

    @Test func exportWithoutProfileThrowsNoProfile() async throws {
        let store = ProfileStore(directory: directory, keyStore: InMemoryKeyStore())
        await #expect(throws: ProfileStoreError.noProfile) { try await store.exportEncrypted() }
    }

    // MARK: Verwaister Schlüssel nach Neuinstallation

    @Test func orphanedKeyIsRemovedOnFirstLaunchOnly() throws {
        let suite = "ProfileStoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let keys = InMemoryKeyStore(key: Data(repeating: 7, count: 32))

        #expect(ProfileStore.cleanUpOrphanedKeyIfFirstLaunch(defaults: defaults, keyStore: keys, directory: directory))
        #expect(try keys.loadKey() == nil)
        #expect(defaults.bool(forKey: ProfileStore.installationMarkerKey))

        try keys.saveKey(Data(repeating: 8, count: 32))
        #expect(!ProfileStore.cleanUpOrphanedKeyIfFirstLaunch(defaults: defaults, keyStore: keys, directory: directory))
        #expect(try keys.loadKey() == Data(repeating: 8, count: 32))
    }

    @Test func keyWithExistingProfileIsKept() async throws {
        let suite = "ProfileStoreTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let keys = InMemoryKeyStore()
        let state = try makeState()
        try await ProfileStore(directory: directory, keyStore: keys).save(state)

        #expect(!ProfileStore.cleanUpOrphanedKeyIfFirstLaunch(defaults: defaults, keyStore: keys, directory: directory))
        #expect(try await ProfileStore(directory: directory, keyStore: keys).load() == state)
    }
}

@Suite("RecoveryCode")
struct RecoveryCodeTests {
    @Test func formatIs26Base32CharactersInGroupsOfFour() {
        let code = RecoveryCode.format(RecoveryCode.generateSecret())
        let groups = code.split(separator: "-")
        #expect(groups.map(\.count) == [4, 4, 4, 4, 4, 4, 2])
        #expect(code.replacingOccurrences(of: "-", with: "").count == RecoveryCode.characterCount)
        #expect(code.allSatisfy { $0 == "-" || "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".contains($0) })
        #expect(RecoveryCode.isWellFormed(code))
    }

    @Test func roundTripsSecret() {
        for _ in 0..<50 {
            let secret = RecoveryCode.generateSecret()
            #expect(RecoveryCode.secret(from: RecoveryCode.format(secret)) == secret)
        }
    }

    @Test func encodesRFC4648Vectors() {
        #expect(String(RecoveryCode.encode(Data("foobar".utf8))) == "MZXW6YTBOI")
        #expect(String(RecoveryCode.encode(Data("f".utf8))) == "MY")
        #expect(String(RecoveryCode.format(Data(repeating: 0, count: 16))) == "AAAA-AAAA-AAAA-AAAA-AAAA-AAAA-AA")
    }

    @Test func readsLookalikeDigitsAndRejectsNonCanonicalPadding() {
        for _ in 0..<50 {
            let secret = RecoveryCode.generateSecret()
            let typed = RecoveryCode.format(secret).replacingOccurrences(of: "O", with: "0")
                .replacingOccurrences(of: "I", with: "1").replacingOccurrences(of: "B", with: "8")
            #expect(RecoveryCode.secret(from: typed) == secret)
        }
        // Letztes Zeichen trägt nur 3 Bit; „AB“ setzt eines der beiden Füllbits.
        #expect(RecoveryCode.secret(from: "AAAA-AAAA-AAAA-AAAA-AAAA-AAAA-AB") == nil)
        #expect(!RecoveryCode.isWellFormed("AAAA-AAAA-AAAA-AAAA-AAAA-AAAA-A9"))
    }

    @Test func formatsPartialInput() {
        #expect(RecoveryCode.formatted("abcd efgh i") == "ABCD-EFGH-I")
    }
}

#if os(iOS)
/// Nur auf iOS und nur mit Keychain-Zugriff (App-gehostete Tests, Gerät). Reine SPM-Testbündel im Simulator haben
/// keine Keychain-Berechtigung (errSecMissingEntitlement); dann wird der Test übersprungen.
private func keychainAvailable() -> Bool {
    let probe: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "de.studienfinder.tests.probe",
        kSecUseDataProtectionKeychain as String: true,
    ]
    return SecItemCopyMatching(probe as CFDictionary, nil) != errSecMissingEntitlement
}

@Suite("KeychainKeyStore", .enabled(if: keychainAvailable()))
struct KeychainKeyStoreTests {
    @Test func storesDeviceOnlyNonSynchronizableKey() throws {
        let store = KeychainKeyStore(service: "de.studienfinder.tests.\(UUID().uuidString)")
        defer { try? store.deleteKey() }

        #expect(try store.loadKey() == nil)
        try store.saveKey(Data(repeating: 1, count: 32))
        try store.saveKey(Data(repeating: 2, count: 32))  // ersetzt den vorhandenen Eintrag
        #expect(try store.loadKey() == Data(repeating: 2, count: 32))

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: store.service,
            kSecAttrSynchronizable as String: kSecAttrSynchronizableAny,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        var result: CFTypeRef?
        #expect(SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess)
        let items = try #require(result as? [[String: Any]])
        #expect(items.count == 1)
        let attributes = try #require(items.first)
        #expect(attributes[kSecAttrAccessible as String] as? String
            == kSecAttrAccessibleWhenUnlockedThisDeviceOnly as String)
        #expect(attributes[kSecAttrSynchronizable as String] as? Bool != true)

        try store.deleteKey()
        try store.deleteKey()  // ohne Eintrag kein Fehler
        #expect(try store.loadKey() == nil)
    }
}
#endif
