import Foundation
import StudienfinderCore
import Testing
@testable import Catalog

@Suite("CatalogStore: Laden aus Bundle und Cache")
struct CatalogStoreTests {
    @Test("Gültiges Release lädt 25 Studien, Ortsliste und NOTICE")
    func loadsSignedRelease() async throws {
        let cache = try TemporaryDirectory("cache")
        defer { cache.remove() }
        let store = CatalogStore(configuration: testConfiguration(), snapshotDirectory: Fixture.releaseDirectory, cacheDirectory: cache.url)

        let snapshot = try await store.loadInitial()
        #expect(snapshot.trials.count == 25)
        #expect(Set(snapshot.trials.map(\.nctId)).count == 25)
        #expect(snapshot.source == .bundled)
        #expect(snapshot.issues.isEmpty)
        #expect(snapshot.isComplete)
        #expect(snapshot.missingTrialCount == 0)
        #expect(snapshot.places.count == 78)
        #expect(snapshot.places.contains { $0.name == "Aachen" && $0.zips == ["52074"] })
        #expect(snapshot.noticeText.hasPrefix("Studienfinder – Quellen, Lizenzen und Verarbeitung"))
        #expect(snapshot.suppressed.isEmpty)
        #expect(snapshot.dataAsOf?.iso == "2026-12-04")
        #expect(snapshot.manifest.sequence == 1)
        #expect(!snapshot.isExpired(at: Fixture.referenceDate))
        #expect(snapshot.isExpired(at: try #require(Timestamp.parse("2026-12-19T00:00:00Z"))))
        // Rollback-Schutz: akzeptierte sequence ist gemerkt.
        #expect(cache.contents().contains("state.json"))
    }

    @Test("Flaches App-Bundle: Suche über den letzten Pfadteil")
    func loadsFlatBundle() async throws {
        let work = try TemporaryDirectory("flat")
        defer { work.remove() }
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        let flat = work.url.appending(path: "Bundle", directoryHint: .isDirectory)
        try release.flatten(into: flat)
        #expect(!FileManager.default.fileExists(atPath: flat.appending(path: "packs").path(percentEncoded: false)))
        let bundle = try #require(Bundle(url: flat))

        let store = CatalogStore(configuration: testConfiguration(), bundle: bundle, cacheDirectory: work.url.appending(path: "Cache"))
        let snapshot = try await store.loadInitial()
        #expect(snapshot.trials.count == 25)
        #expect(snapshot.issues.isEmpty)
    }

    @Test("Manipuliertes Manifest → signatureInvalid")
    func tamperedManifest() async throws {
        let work = try TemporaryDirectory("tampered")
        defer { work.remove() }
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        let original = try String(contentsOf: release.manifestURL, encoding: .utf8)
        try original.replacingOccurrences(of: "\"trial_count\": 25", with: "\"trial_count\": 26")
            .write(to: release.manifestURL, atomically: true, encoding: .utf8)

        let store = CatalogStore(configuration: testConfiguration(), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))
        await #expect(throws: CatalogError.signatureInvalid) { try await store.loadInitial() }
    }

    @Test("Fremder Schlüssel (key_id nicht vertrauenswürdig) → signatureInvalid")
    func unknownKey() async throws {
        let cache = try TemporaryDirectory("cache")
        defer { cache.remove() }
        let other = TestSigner()
        let configuration = CatalogConfiguration(baseURL: nil, trustedPublicKeys: [other.keyID: other.publicKeyRaw], appVersion: "1.0.0")
        let store = CatalogStore(configuration: configuration, snapshotDirectory: Fixture.releaseDirectory, cacheDirectory: cache.url)
        await #expect(throws: CatalogError.signatureInvalid) { try await store.loadInitial() }
    }

    @Test("Fehlende Signaturdatei → signatureInvalid")
    func missingSignature() async throws {
        let work = try TemporaryDirectory("nosig")
        defer { work.remove() }
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        try FileManager.default.removeItem(at: release.signatureURL)
        let store = CatalogStore(configuration: testConfiguration(), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))
        await #expect(throws: CatalogError.signatureInvalid) { try await store.loadInitial() }
    }

    @Test("Manipuliertes Paket: nur dessen Studien fehlen, Fehler wird gemeldet")
    func tamperedPackIsIsolated() async throws {
        let work = try TemporaryDirectory("pack")
        defer { work.remove() }
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        let path = try release.packPath("shard-12")
        var bytes = try [UInt8](Data(contentsOf: release.directory.appending(path: path)))
        bytes[bytes.count / 2] ^= 0xFF
        try Data(bytes).write(to: release.directory.appending(path: path))

        let store = CatalogStore(configuration: testConfiguration(), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))
        let snapshot = try await store.loadInitial()
        #expect(snapshot.trials.count == 21)
        #expect(snapshot.issues == [CatalogIssue(part: .pack(id: "shard-12", trialCount: 4), error: .hashMismatch(path))])
        #expect(snapshot.missingTrialCount == 4)
        #expect(!snapshot.isComplete)
        #expect(snapshot.places.count == 78)
    }

    @Test("Fehlendes Paket, Ortsliste und NOTICE defekt: Rest bleibt nutzbar")
    func missingPartsAreIsolated() async throws {
        let work = try TemporaryDirectory("missing")
        defer { work.remove() }
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        let manifest = try release.manifest()
        let packPath = try release.packPath("shard-00")
        try FileManager.default.removeItem(at: release.directory.appending(path: packPath))
        try Data("kaputt".utf8).write(to: release.directory.appending(path: manifest.places.path))
        try "Geänderter Text".write(to: release.directory.appending(path: "NOTICE.txt"), atomically: true, encoding: .utf8)

        let store = CatalogStore(configuration: testConfiguration(), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))
        let snapshot = try await store.loadInitial()
        #expect(snapshot.trials.count == 22)
        #expect(snapshot.places.isEmpty)
        #expect(snapshot.noticeText.isEmpty)
        #expect(snapshot.issues == [
            CatalogIssue(part: .pack(id: "shard-00", trialCount: 3), error: .corrupt("Datei fehlt: \(packPath)")),
            CatalogIssue(part: .places, error: .hashMismatch(manifest.places.path)),
            CatalogIssue(part: .notice, error: .hashMismatch("NOTICE.txt")),
        ])
    }

    @Test("Einzelne unlesbare Studie: nur sie fehlt, der Rest des Pakets bleibt")
    func unreadableTrialIsIsolated() async throws {
        let work = try TemporaryDirectory("trial")
        defer { work.remove() }
        let signer = TestSigner()
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        try release.replacePack(id: "shard-14", signer: signer) { pack in
            guard var trials = pack["trials"] as? [[String: Any]] else { return }
            trials[0]["nct_id"] = nil
            pack["trials"] = trials
        }
        let store = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))

        let snapshot = try await store.loadInitial()
        #expect(snapshot.trials.count == 24)
        #expect(snapshot.issues == [
            CatalogIssue(part: .pack(id: "shard-14", trialCount: 1), error: .corrupt("shard-14: 1 von 2 Studien unlesbar")),
        ])
        #expect(snapshot.missingTrialCount == 1)
    }

    @Test("Zusätzliche Felder (display_texts, future_field) in allen Paketen: 25 Studien, keine Issues")
    func additiveFieldsAreAccepted() async throws {
        let work = try TemporaryDirectory("additive")
        defer { work.remove() }
        let signer = TestSigner()
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        for packID in try release.manifest().packs.map(\.id) {
            try release.replacePack(id: packID, signer: signer) { pack in
                guard var trials = pack["trials"] as? [[String: Any]] else { return }
                for index in trials.indices {
                    let nct = trials[index]["nct_id"] as? String ?? ""
                    switch nct {
                    case "NCT06119581":
                        trials[index]["display_texts"] = "kein Objekt"  // falscher Typ: Feld fällt weg, Studie bleibt
                    case "NCT06767514":
                        trials[index]["display_texts"] = NSNull()
                    default:
                        trials[index]["display_texts"] = [
                            "short_title_de": "Kurztitel \(nct)",
                            "one_liner_de": "Untersucht etwas bei einer Erkrankung.",
                            "origin": "ai_generated", "review_status": "unreviewed",
                            "generator": ["model": "claude-opus-5-5", "prompt_version": "texts-v1",
                                          "generated_at": "2026-12-05T10:00:00+00:00"],
                            "future_field": ["x": 1],
                        ] as [String: Any]
                    }
                    trials[index]["future_field"] = ["version": 2, "note": "unbekannt"] as [String: Any]
                }
                pack["trials"] = trials
                pack["future_field"] = true
            }
        }
        let store = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))

        let snapshot = try await store.loadInitial()
        #expect(snapshot.trials.count == 25)
        #expect(snapshot.issues.isEmpty)
        #expect(snapshot.isComplete)
        #expect(snapshot.missingTrialCount == 0)
        for trial in snapshot.trials {
            switch trial.nctId {
            case "NCT06119581", "NCT06767514":
                #expect(trial.displayTexts == nil, "\(trial.nctId)")
            default:
                #expect(trial.displayTexts?.shortTitleDe == "Kurztitel \(trial.nctId)", "\(trial.nctId)")
                #expect(trial.displayTexts?.origin == "ai_generated", "\(trial.nctId)")
                #expect(trial.displayTexts?.generator?.promptVersion == "texts-v1", "\(trial.nctId)")
            }
            #expect(trial.rules.decodingIssues.isEmpty, "\(trial.nctId)")
        }
    }

    @Test("Kein einziges Paket lesbar → Fehler statt leerem Katalog")
    func allPacksBroken() async throws {
        let work = try TemporaryDirectory("allbroken")
        defer { work.remove() }
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        try FileManager.default.removeItem(at: release.directory.appending(path: "packs"))
        let store = CatalogStore(configuration: testConfiguration(), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))
        await #expect(throws: CatalogError.self) { try await store.loadInitial() }
    }

    @Test("min_app_version zu hoch → appTooOld")
    func appTooOld() async throws {
        let work = try TemporaryDirectory("version")
        defer { work.remove() }
        let signer = TestSigner()
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        try release.editManifest(signer: signer) { $0["min_app_version"] = "1.2.0" }

        let old = CatalogStore(configuration: testConfiguration(signer: signer, appVersion: "1.1.9"), snapshotDirectory: release.directory, cacheDirectory: work.file("cache1"))
        await #expect(throws: CatalogError.appTooOld(required: "1.2.0")) { try await old.loadInitial() }

        let current = CatalogStore(configuration: testConfiguration(signer: signer, appVersion: "1.2"), snapshotDirectory: release.directory, cacheDirectory: work.file("cache2"))
        #expect(try await current.loadInitial().trials.count == 25)
    }

    @Test("Unbekanntes Paketformat → unsupportedFormat")
    func unsupportedPackFormat() async throws {
        let work = try TemporaryDirectory("packformat")
        defer { work.remove() }
        let signer = TestSigner()
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        try release.editManifest(signer: signer) { $0["pack_format_version"] = 2 }
        let store = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))
        await #expect(throws: CatalogError.unsupportedFormat("pack_format_version 2")) { try await store.loadInitial() }
    }

    @Test("Abgelaufener Datenstand wird geladen und markiert")
    func expiredFlag() async throws {
        let work = try TemporaryDirectory("expired")
        defer { work.remove() }
        let signer = TestSigner()
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        try release.editManifest(signer: signer) { $0["expires_at"] = "2026-11-01T00:00:00+00:00" }
        let store = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))

        let snapshot = try await store.loadInitial()
        #expect(snapshot.trials.count == 25)
        #expect(snapshot.isExpired)
        #expect(snapshot.isExpired(at: Fixture.referenceDate))
        #expect(snapshot.expiresAt == Timestamp.parse("2026-11-01T00:00:00Z"))
    }

    @Test("Gesperrte Studien fehlen in trials, stehen in suppressed; app_status und Hinweise kommen durch")
    func suppressedTrialsStatusAndNotices() async throws {
        let work = try TemporaryDirectory("suppressed")
        defer { work.remove() }
        let signer = TestSigner()
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        try release.editManifest(signer: signer) { manifest in
            manifest["suppressed_trials"] = [["nct_id": "NCT06119581", "reason_de": "Regel fehlerhaft gemeldet"]]
            manifest["app_status"] = ["mode": "disabled", "message_de": "Wartung"]
            manifest["notices"] = [
                ["id": "alt", "severity": "info", "title_de": "Alt", "body_de": "abgelaufen", "valid_until": "2026-12-01"],
                ["id": "heute", "severity": "warning", "title_de": "Heute", "body_de": "gilt heute", "valid_until": "2026-12-05"],
                ["id": "immer", "severity": "info", "title_de": "Immer", "body_de": "unbefristet"],
            ]
        }
        let store = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))

        let snapshot = try await store.loadInitial()
        #expect(snapshot.trials.count == 24)
        #expect(!snapshot.trials.contains { $0.nctId == "NCT06119581" })
        #expect(snapshot.suppressed == [SuppressedTrial(nctId: "NCT06119581", reasonDe: "Regel fehlerhaft gemeldet")])
        #expect(snapshot.issues.isEmpty)
        #expect(snapshot.manifest.appStatus.isDisabled)
        #expect(snapshot.manifest.appStatus.messageDe == "Wartung")
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "Europe/Berlin"))
        let active = snapshot.manifest.notices.filter { $0.isActive(at: Fixture.referenceDate, calendar: calendar) }
        #expect(active.map(\.id) == ["heute", "immer"])
    }

    @Test("Cache mit älterer sequence als akzeptiert → Rollback, Rückfall auf Bundle")
    func cachedRollbackIsRejected() async throws {
        let work = try TemporaryDirectory("rollback")
        defer { work.remove() }
        let signer = TestSigner()
        let cacheURL = work.url.appending(path: "cache", directoryHint: .isDirectory)
        // Cache enthält einen gültig signierten Stand 3, gemerkt ist aber bereits 5.
        let cached = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "cached-release"))
        try cached.editManifest(signer: signer) { $0["sequence"] = 3 }
        try cached.flatten(into: cacheURL)
        try Data(#"{"highest_accepted_sequence":5}"#.utf8).write(to: cacheURL.appending(path: "state.json"))

        let store = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: Fixture.releaseDirectory, cacheDirectory: cacheURL)
        let snapshot = try await store.loadInitial()
        #expect(snapshot.source == .bundled)
        #expect(snapshot.manifest.sequence == 1)
        // Ungültiger Cache-Stand wurde entfernt.
        #expect(!FileManager.default.fileExists(atPath: cacheURL.appending(path: "manifest.json").path(percentEncoded: false)))

        // Ohne gemerkten höheren Wert wird derselbe Cache-Stand genutzt.
        let otherCacheURL = work.url.appending(path: "cache2", directoryHint: .isDirectory)
        try cached.flatten(into: otherCacheURL)
        let fresh = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: Fixture.releaseDirectory, cacheDirectory: otherCacheURL)
        let fromCache = try await fresh.loadInitial()
        #expect(fromCache.source == .cached)
        #expect(fromCache.manifest.sequence == 3)
        #expect(fromCache.trials.count == 25)
    }

    @Test("Neuerer Start-Snapshot (App-Update) verdrängt älteren Cache")
    func newerBundleWins() async throws {
        let work = try TemporaryDirectory("bundlewins")
        defer { work.remove() }
        let signer = TestSigner()
        let bundled = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "bundle"))
        try bundled.editManifest(signer: signer) { $0["sequence"] = 7 }
        let cacheURL = work.url.appending(path: "cache", directoryHint: .isDirectory)
        let cached = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "cached"))
        try cached.editManifest(signer: signer) { $0["sequence"] = 4 }
        try cached.flatten(into: cacheURL)

        let store = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: bundled.directory, cacheDirectory: cacheURL)
        let snapshot = try await store.loadInitial()
        #expect(snapshot.source == .bundled)
        #expect(snapshot.manifest.sequence == 7)
        #expect(!FileManager.default.fileExists(atPath: cacheURL.appending(path: "manifest.json").path(percentEncoded: false)))
        let state = try String(contentsOf: cacheURL.appending(path: "state.json"), encoding: .utf8)
        #expect(state.contains("7"))
    }

    @Test("Kein Start-Snapshot und kein Cache → Fehler")
    func nothingToLoad() async throws {
        let work = try TemporaryDirectory("empty")
        defer { work.remove() }
        let store = CatalogStore(configuration: testConfiguration(), snapshotDirectory: nil, cacheDirectory: work.url)
        await #expect(throws: CatalogError.self) { try await store.loadInitial() }
    }
}
