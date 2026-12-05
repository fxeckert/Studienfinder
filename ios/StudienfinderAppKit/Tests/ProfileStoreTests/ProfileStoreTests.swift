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
        updatedAt: Date(timeIntervalSince1970: 1_796_342_400.25),
        savedTrialIDs: ["NCT09999998", "NCT09999999"],
        selfAssessmentUnknown: ["NCT09999999": ["E3", "I4"]],
        questionFlow: QuestionFlowState(
            answeredQuestionIDs: ["about.birth", "about.sex", "disease.primary"],
            gateAnswers: ["findings.biomarkers": "unknown"],
            resumeQuestionID: "disease.stage"))
}

/// Klartext im heutigen Format (vor Merkliste, Notizen und Fragenfluss), von Hand geschrieben.
private func legacyPayload(extraKeys: String = "") -> String {
    #"{"profile": "# + Fixtures.fictionalProfileJSON + #", "is_example": false, "self_assessment": {"NCT09999999": {"I1": true}}, "#
        + #""place_name": "Köln", "updated_at": "2026-12-04T00:00:00.250Z""# + extraKeys + "}"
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
        #expect(Set(json.keys) == [
            "profile", "is_example", "self_assessment", "place_name", "updated_at",
            "saved_trial_ids", "self_assessment_unknown", "question_flow",
        ])
        let profile = try #require(json["profile"] as? [String: Any])
        #expect(profile["birth_date"] as? String == "1965-06-14")
        #expect(json["updated_at"] as? String == "2026-12-04T00:00:00.250Z")
        #expect(json["saved_trial_ids"] as? [String] == ["NCT09999998", "NCT09999999"])
        #expect(json["self_assessment_unknown"] as? [String: [String]] == ["NCT09999999": ["E3", "I4"]])
        let flow = try #require(json["question_flow"] as? [String: Any])
        #expect(Set(flow.keys) == ["answered_question_ids", "gate_answers", "resume_question_id"])
        #expect(flow["answered_question_ids"] as? [String] == ["about.birth", "about.sex", "disease.primary"])
        #expect(flow["gate_answers"] as? [String: String] == ["findings.biomarkers": "unknown"])
        #expect(flow["resume_question_id"] as? String == "disease.stage")
    }

    @Test func emptyNewFieldsAreStillWritten() throws {
        let profile = try StudienfinderJSON.decodeProfile(from: Data(Fixtures.fictionalProfileJSON.utf8))
        let plaintext = try StoredState(profile: profile).encodedPayload()
        let json = try #require(try JSONSerialization.jsonObject(with: plaintext) as? [String: Any])
        #expect((json["saved_trial_ids"] as? [Any])?.isEmpty == true)
        #expect((json["self_assessment_unknown"] as? [String: Any])?.isEmpty == true)
        let flow = try #require(json["question_flow"] as? [String: Any])
        #expect(Set(flow.keys) == ["answered_question_ids", "gate_answers", "resume_question_id"])
        #expect((flow["answered_question_ids"] as? [Any])?.isEmpty == true)
        #expect((flow["gate_answers"] as? [String: Any])?.isEmpty == true)
        #expect(flow["resume_question_id"] is NSNull)
        // deterministisch: zweimal kodiert, byte-gleich
        #expect(try StoredState(profile: profile, updatedAt: Date(timeIntervalSince1970: 0)).encodedPayload()
                == StoredState(profile: profile, updatedAt: Date(timeIntervalSince1970: 0)).encodedPayload())
    }

    // MARK: Zusatzfelder: tolerant und ohne Versionssprung

    /// Schreibt `json` als Klartext verschlüsselt in die Profildatei (wie ein früherer `save`).
    private func writeRawPayload(_ json: String, keys: InMemoryKeyStore) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let key = SymmetricKey(size: .bits256)
        try keys.saveKey(key.withUnsafeBytes { Data($0) })
        try ProfileContainer.seal(Data(json.utf8), key: key).write(to: profileFile)
    }

    @Test func legacyPayloadWithoutNewKeysLoads() async throws {
        let keys = InMemoryKeyStore()
        try writeRawPayload(legacyPayload(), keys: keys)

        let loaded = try #require(try await ProfileStore(directory: directory, keyStore: keys).load())
        #expect(loaded.profile == (try makeState()).profile)
        #expect(loaded.isExample == false)
        #expect(loaded.selfAssessment == ["NCT09999999": ["I1": true]])
        #expect(loaded.placeName == "Köln")
        #expect(loaded.savedTrialIDs.isEmpty)
        #expect(loaded.selfAssessmentUnknown.isEmpty)
        #expect(loaded.questionFlow == QuestionFlowState())

        // Nächstes Speichern schreibt die neuen Schlüssel, das Profil bleibt gleich.
        let store = ProfileStore(directory: directory, keyStore: keys)
        try await store.save(loaded)
        #expect(try await store.load() == loaded)
    }

    @Test(arguments: [
        #", "saved_trial_ids": "x", "self_assessment_unknown": [], "question_flow": 5"#,
        #", "saved_trial_ids": null, "self_assessment_unknown": null, "question_flow": null"#,
        #", "saved_trial_ids": [1, 2], "self_assessment_unknown": {"NCT09999999": "I1"}, "question_flow": "home.place""#,
        #", "saved_trial_ids": {"NCT09999999": true}, "self_assessment_unknown": 3, "question_flow": []"#,
    ])
    func wrongTypesInNewKeysFallBackToDefaults(extraKeys: String) async throws {
        let keys = InMemoryKeyStore()
        try writeRawPayload(legacyPayload(extraKeys: extraKeys), keys: keys)

        let loaded = try #require(try await ProfileStore(directory: directory, keyStore: keys).load())
        #expect(loaded.profile == (try makeState()).profile)
        #expect(loaded.placeName == "Köln")
        #expect(loaded.selfAssessment == ["NCT09999999": ["I1": true]])
        #expect(loaded.savedTrialIDs.isEmpty)
        #expect(loaded.selfAssessmentUnknown.isEmpty)
        #expect(loaded.questionFlow == QuestionFlowState())
    }

    @Test func wrongTypesInsideQuestionFlowKeepOtherFields() async throws {
        let keys = InMemoryKeyStore()
        try writeRawPayload(legacyPayload(extraKeys: #"""
            , "saved_trial_ids": ["NCT09999999"],
            "question_flow": {"answered_question_ids": 1, "resume_question_id": "home.place"}
            """#), keys: keys)

        let loaded = try #require(try await ProfileStore(directory: directory, keyStore: keys).load())
        #expect(loaded.profile == (try makeState()).profile)
        #expect(loaded.savedTrialIDs == ["NCT09999999"])
        #expect(loaded.questionFlow.answeredQuestionIDs.isEmpty)
        #expect(loaded.questionFlow.gateAnswers.isEmpty)
        #expect(loaded.questionFlow.resumeQuestionID == "home.place")
        #expect(loaded.questionFlow == QuestionFlowState(resumeQuestionID: "home.place"))
    }

    @Test func newFieldsAreNormalizedOnLoad() async throws {
        let keys = InMemoryKeyStore()
        try writeRawPayload(legacyPayload(extraKeys: #"""
            , "saved_trial_ids": ["NCT2", "NCT1", "NCT2", "NCT3", "NCT1"],
            "self_assessment_unknown": {"NCT1": ["I2", "E1"]},
            "question_flow": {"answered_question_ids": ["home.place", "about.sex", "home.place"],
                              "gate_answers": {"findings.biomarkers": 1}, "resume_question_id": 7, "future_key": true}
            """#), keys: keys)

        let loaded = try #require(try await ProfileStore(directory: directory, keyStore: keys).load())
        #expect(loaded.savedTrialIDs == ["NCT2", "NCT1", "NCT3"])  // erstes Vorkommen gewinnt (zuletzt gemerkt zuerst)
        #expect(loaded.selfAssessmentUnknown == ["NCT1": ["I2", "E1"]])
        #expect(loaded.questionFlow.answeredQuestionIDs == ["about.sex", "home.place"])
        #expect(loaded.questionFlow.gateAnswers.isEmpty)
        #expect(loaded.questionFlow.resumeQuestionID == nil)
    }

    @Test func newFieldsRoundTrip() async throws {
        let keys = InMemoryKeyStore()
        let state = try makeState()
        let store = ProfileStore(directory: directory, keyStore: keys)
        try await store.save(state)

        let loaded = try #require(try await ProfileStore(directory: directory, keyStore: keys).load())
        #expect(loaded == state)
        #expect(loaded.savedTrialIDs == ["NCT09999998", "NCT09999999"])
        #expect(loaded.selfAssessmentUnknown == ["NCT09999999": ["E3", "I4"]])
        #expect(loaded.questionFlow.answeredQuestionIDs == ["about.birth", "about.sex", "disease.primary"])
        #expect(loaded.questionFlow.gateAnswers == ["findings.biomarkers": "unknown"])
        #expect(loaded.questionFlow.resumeQuestionID == "disease.stage")

        let (file, code) = try await store.exportEncrypted()
        #expect(try ProfileStore.decryptExport(file, recoveryCode: code) == state)
        let target = ProfileStore(directory: otherDirectory, keyStore: InMemoryKeyStore())
        #expect(try await target.importEncrypted(file, recoveryCode: code) == state)
        #expect(try await target.load() == state)

        // geänderte Zusatzfelder werden beim nächsten Speichern übernommen
        var changed = state
        changed.savedTrialIDs.insert("NCT09999997", at: 0)
        changed.selfAssessmentUnknown = [:]
        changed.questionFlow.markAnswered("home.place")
        changed.questionFlow.resumeQuestionID = nil
        try await store.save(changed)
        #expect(try await store.load() == changed)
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

@Suite("QuestionFlowState")
struct QuestionFlowStateTests {
    @Test func markAnsweredKeepsSortedUnique() {
        var flow = QuestionFlowState()
        #expect(!flow.isAnswered("disease.primary"))
        for id in ["home.place", "about.birth", "disease.primary", "about.birth", "home.place", "about.sex"] {
            flow.markAnswered(id)
        }
        #expect(flow.answeredQuestionIDs == ["about.birth", "about.sex", "disease.primary", "home.place"])
        #expect(flow.isAnswered("disease.primary"))
        #expect(!flow.isAnswered("disease.stage"))
        flow.markAnswered("about.birth")
        #expect(flow.answeredQuestionIDs.count == 4)
        #expect(flow.gateAnswers.isEmpty)
        #expect(flow.resumeQuestionID == nil)
    }

    @Test func initNormalizesAnsweredIDs() {
        let flow = QuestionFlowState(answeredQuestionIDs: ["b", "a", "b", "c", "a"], gateAnswers: ["g": "yes"], resumeQuestionID: "c")
        #expect(flow.answeredQuestionIDs == ["a", "b", "c"])
        #expect(flow.gateAnswers == ["g": "yes"])
        #expect(flow.resumeQuestionID == "c")
        #expect(QuestionFlowState() == QuestionFlowState(answeredQuestionIDs: [], gateAnswers: [:], resumeQuestionID: nil))
    }

    @Test func decodesEachFieldOnItsOwn() throws {
        func decode(_ json: String) throws -> QuestionFlowState {
            try StudienfinderJSON.decoder().decode(QuestionFlowState.self, from: Data(json.utf8))
        }
        #expect(try decode("{}") == QuestionFlowState())
        #expect(try decode(#"{"answered_question_ids": 1, "resume_question_id": "home.place"}"#)
                == QuestionFlowState(resumeQuestionID: "home.place"))
        #expect(try decode(#"{"answered_question_ids": ["x"], "gate_answers": [], "resume_question_id": null}"#)
                == QuestionFlowState(answeredQuestionIDs: ["x"]))
        #expect(try decode(#"{"gate_answers": {"g": "no"}, "resume_question_id": ["x"]}"#)
                == QuestionFlowState(gateAnswers: ["g": "no"]))
        #expect(throws: (any Error).self) { try decode("5") }
    }

    @Test func encodesAllKeysSortedAndRoundTrips() throws {
        let empty = String(decoding: try StudienfinderJSON.encoder().encode(QuestionFlowState()), as: UTF8.self)
        #expect(empty == #"{"answered_question_ids":[],"gate_answers":{},"resume_question_id":null}"#)
        let flow = QuestionFlowState(answeredQuestionIDs: ["disease.primary", "about.sex"], gateAnswers: ["findings.biomarkers": "yes"],
                                     resumeQuestionID: "disease.stage")
        let data = try StudienfinderJSON.encoder().encode(flow)
        #expect(String(decoding: data, as: UTF8.self)
                == #"{"answered_question_ids":["about.sex","disease.primary"],"gate_answers":{"findings.biomarkers":"yes"},"resume_question_id":"disease.stage"}"#)
        #expect(try StudienfinderJSON.decoder().decode(QuestionFlowState.self, from: data) == flow)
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
