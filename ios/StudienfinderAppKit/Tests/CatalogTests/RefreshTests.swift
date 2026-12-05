import Foundation
import StudienfinderCore
import Testing
@testable import Catalog

@Suite("CatalogStore: Aktualisierung vom CDN")
struct RefreshTests {
    /// Arbeitsumgebung: Start-Snapshot = echtes Release (sequence 1), CDN = bearbeitbare Kopie, eigener Cache.
    private struct Environment {
        let work: TemporaryDirectory
        let signer = TestSigner()
        let server: ReleaseBuilder
        let cdn: FakeCDN
        let cacheURL: URL

        init() throws {
            work = try TemporaryDirectory("refresh")
            server = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "server"))
            cdn = FakeCDN(serving: server.directory)
            cacheURL = work.url.appending(path: "cache", directoryHint: .isDirectory)
        }

        /// - Parameters:
        ///   - stateDirectory: `nil` = Zustand im Cache-Ordner (wie bisher in Werkzeugen).
        ///   - now: fester Zeitpunkt vor dem Ablauf des Fixture-Releases, damit die Tests nicht mit dem Datum altern.
        func makeStore(
            snapshot: URL = Fixture.releaseDirectory, appVersion: String = "1.0.0", stateDirectory: URL? = nil,
            now: Date = Fixture.referenceDate
        ) -> CatalogStore {
            CatalogStore(
                configuration: testConfiguration(signer: signer, baseURL: FakeCDN.baseURL, appVersion: appVersion),
                snapshotDirectory: snapshot, cacheDirectory: cacheURL, stateDirectory: stateDirectory, fetch: cdn.fetch,
                now: { now }
            )
        }

        /// Release 2 auf dem CDN: neuer Titel in shard-01 (eine Studie), sonst unverändert. Liefert den neuen Paketpfad.
        @discardableResult
        func publishSequence2(edit: (inout [String: Any]) -> Void = { _ in }) throws -> String {
            let path = try server.replacePack(id: "shard-01", signer: signer) { pack in
                guard var trials = pack["trials"] as? [[String: Any]] else { return }
                trials[0]["title"] = "Geänderter Titel (Test)"
                pack["trials"] = trials
            }
            try server.editManifest(signer: signer) { manifest in
                manifest["sequence"] = 2
                edit(&manifest)
            }
            return path
        }

        func cacheContents() -> Set<String> {
            Set((try? FileManager.default.contentsOfDirectory(atPath: cacheURL.path(percentEncoded: false))) ?? [])
        }

        var cacheHasManifest: Bool { cacheContents().contains("manifest.json") }
    }

    @Test("Ohne baseURL: nil, kein Netzwerk")
    func noBaseURL() async throws {
        let cache = try TemporaryDirectory("nobase")
        defer { cache.remove() }
        let store = CatalogStore(configuration: testConfiguration(), snapshotDirectory: Fixture.releaseDirectory, cacheDirectory: cache.url)
        _ = try await store.loadInitial()
        #expect(try await store.refresh() == nil)
    }

    @Test("Neuere sequence: nur geänderte Dateien laden, im Cache ablegen, beim nächsten Start nutzen")
    func downloadsOnlyChangedFiles() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        let newPath = try env.publishSequence2()
        let store = env.makeStore()
        #expect(try await store.loadInitial().manifest.sequence == 1)

        let snapshot = try #require(try await store.refresh())
        #expect(snapshot.source == .downloaded)
        #expect(snapshot.manifest.sequence == 2)
        #expect(snapshot.trials.count == 25)
        #expect(snapshot.issues.isEmpty)
        #expect(snapshot.trials.first { $0.nctId == "NCT06119581" }?.title == "Geänderter Titel (Test)")
        #expect(env.cdn.requests == ["manifest.json", "manifest.sig", newPath])
        let newFile = try #require(newPath.split(separator: "/").last.map(String.init))
        #expect(env.cacheContents() == ["manifest.json", "manifest.sig", "state.json", newFile])

        // Gleiche sequence: nichts Neues.
        env.cdn.resetRequests()
        #expect(try await store.refresh() == nil)
        #expect(env.cdn.requests == ["manifest.json", "manifest.sig"])

        // Nächster App-Start: Stand 2 aus dem Cache (Rest inhaltsadressiert aus dem Bundle).
        let restarted = try await env.makeStore().loadInitial()
        #expect(restarted.source == .cached)
        #expect(restarted.manifest.sequence == 2)
        #expect(restarted.trials.count == 25)
        #expect(restarted.issues.isEmpty)
        #expect(restarted.trials.first { $0.nctId == "NCT06119581" }?.title == "Geänderter Titel (Test)")
    }

    @Test("Ältere sequence auf dem CDN → rollback")
    func rollbackIsRejected() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        // Start-Snapshot mit sequence 2, CDN liefert das echte Release mit sequence 1.
        let bundled = try ReleaseBuilder(copyingFixtureTo: env.work.url.appending(path: "bundle"))
        try bundled.editManifest(signer: env.signer) { $0["sequence"] = 2 }
        let store = env.makeStore(snapshot: bundled.directory)
        _ = try await store.loadInitial()

        await #expect(throws: CatalogError.rollback(current: 2, offered: 1)) { try await store.refresh() }
        #expect(env.cdn.requests == ["manifest.json", "manifest.sig"])
        #expect(!env.cacheHasManifest)
    }

    @Test("Rollback auch gegenüber dem gemerkten Höchstwert, wenn der Cache-Stand fehlt")
    func rollbackAgainstPersistedSequence() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        try env.publishSequence2()
        try FileManager.default.createDirectory(at: env.cacheURL, withIntermediateDirectories: true)
        try Data(#"{"highest_accepted_sequence":3}"#.utf8).write(to: env.cacheURL.appending(path: "state.json"))
        let store = env.makeStore()
        #expect(try await store.loadInitial().source == .bundled)  // Bundle bleibt als Rückfall erlaubt
        await #expect(throws: CatalogError.rollback(current: 3, offered: 2)) { try await store.refresh() }
    }

    @Test("Rollback-Schutz übersteht das Leeren des Caches (Zustand außerhalb von Library/Caches)")
    func rollbackMarkerSurvivesCachePurge() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        let stateURL = env.work.url.appending(path: "state", directoryHint: .isDirectory)
        // Release 2 bleibt als „altes, gültig signiertes“ Release liegen; auf dem CDN steht danach Release 3.
        try env.publishSequence2()
        let oldRelease = env.work.url.appending(path: "old-release", directoryHint: .isDirectory)
        try FileManager.default.copyItem(at: env.server.directory, to: oldRelease)
        try env.server.editManifest(signer: env.signer) { $0["sequence"] = 3 }

        let store = env.makeStore(stateDirectory: stateURL)
        _ = try await store.loadInitial()
        #expect(try await store.refresh()?.manifest.sequence == 3)
        #expect(!env.cacheContents().contains("state.json"))
        #expect(FileManager.default.fileExists(atPath: stateURL.appending(path: "state.json").path(percentEncoded: false)))
        #expect(try stateURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup == true)

        // iOS leert den Cache: Start-Snapshot (sequence 1) ist wieder der aktuelle Stand.
        try FileManager.default.removeItem(at: env.cacheURL)
        let restarted = env.makeStore(stateDirectory: stateURL)
        #expect(try await restarted.loadInitial().source == .bundled)

        // Das alte Release 2 liegt über dem Start-Snapshot, aber unter dem gemerkten Höchstwert → abgelehnt.
        env.cdn.serve(oldRelease)
        await #expect(throws: CatalogError.rollback(current: 3, offered: 2)) { try await restarted.refresh() }

        // Das zuletzt akzeptierte Release 3 darf erneut geladen werden.
        env.cdn.serve(env.server.directory)
        #expect(try await restarted.refresh()?.manifest.sequence == 3)
    }

    @Test("Gemerkter Wert aus der früheren Ablage im Cache wird übernommen")
    func legacyMarkerIsMigrated() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        let stateURL = env.work.url.appending(path: "state", directoryHint: .isDirectory)
        try env.publishSequence2()
        try FileManager.default.createDirectory(at: env.cacheURL, withIntermediateDirectories: true)
        try Data(#"{"highest_accepted_sequence":3}"#.utf8).write(to: env.cacheURL.appending(path: "state.json"))

        let store = env.makeStore(stateDirectory: stateURL)
        _ = try await store.loadInitial()
        #expect(!env.cacheContents().contains("state.json"))
        let migrated = try String(contentsOf: stateURL.appending(path: "state.json"), encoding: .utf8)
        #expect(migrated.contains("3"))
        await #expect(throws: CatalogError.rollback(current: 3, offered: 2)) { try await store.refresh() }
    }

    @Test("Abgelaufenes, nie akzeptiertes Release → expired; erneutes Laden eines akzeptierten bleibt möglich")
    func expiredManifestIsRejected() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        try env.publishSequence2 { $0["expires_at"] = "2026-11-01T00:00:00+00:00" }
        let store = env.makeStore()
        _ = try await store.loadInitial()
        await #expect(throws: CatalogError.expired(expiresAt: "2026-11-01T00:00:00+00:00")) { try await store.refresh() }
        #expect(env.cdn.requests == ["manifest.json", "manifest.sig"])
        #expect(!env.cacheHasManifest)

        // Unlesbares expires_at gilt als abgelaufen.
        try env.server.editManifest(signer: env.signer) { $0["expires_at"] = "bald" }
        await #expect(throws: CatalogError.expired(expiresAt: "bald")) { try await store.refresh() }

        // Ein früher akzeptierter Stand (gemerkte sequence) darf auch nach Ablauf erneut geladen werden.
        try env.server.editManifest(signer: env.signer) { $0["expires_at"] = "2026-11-01T00:00:00+00:00" }
        try Data(#"{"highest_accepted_sequence":2}"#.utf8).write(to: env.cacheURL.appending(path: "state.json"))
        #expect(try await store.refresh()?.manifest.sequence == 2)
    }

    @Test("Übergroßes Manifest → corrupt, nichts übernommen")
    func oversizedManifestIsRejected() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        env.cdn.override("manifest.json", with: Data(count: (1 << 20) + 1))
        let store = env.makeStore()
        _ = try await store.loadInitial()
        await #expect(throws: CatalogError.corrupt("manifest.json zu groß")) { try await store.refresh() }
        #expect(env.cdn.limits["manifest.json"] == 1 << 20)
        #expect(!env.cacheHasManifest)
    }

    @Test("Pakete werden höchstens in der signierten Größe geladen; größere gelten als defekt")
    func oversizedPackIsTreatedAsDefective() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        let newPath = try env.publishSequence2()
        let bytes = try #require(try env.server.manifest().packs.first { $0.path == newPath }?.bytes)
        let store = env.makeStore()
        _ = try await store.loadInitial()

        env.cdn.override(newPath, with: Data(count: bytes + ReleasePart.sizeAllowance + 1))
        let snapshot = try #require(try await store.refresh())
        #expect(env.cdn.limits[newPath] == bytes + ReleasePart.sizeAllowance)
        #expect(snapshot.trials.count == 24)
        #expect(snapshot.issues == [CatalogIssue(part: .pack(id: "shard-01", trialCount: 1), error: .corrupt("Datei fehlt: \(newPath)"))])
    }

    @Test("Manipuliertes Manifest auf dem CDN → signatureInvalid, bisheriger Stand bleibt")
    func tamperedRemoteManifest() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        try env.publishSequence2()
        let text = try String(contentsOf: env.server.manifestURL, encoding: .utf8)
        try text.replacingOccurrences(of: "\"normal\"", with: "\"degraded\"").write(to: env.server.manifestURL, atomically: true, encoding: .utf8)

        let store = env.makeStore()
        _ = try await store.loadInitial()
        await #expect(throws: CatalogError.signatureInvalid) { try await store.refresh() }
        #expect(!env.cacheHasManifest)
        #expect(try await store.loadInitial().manifest.sequence == 1)
    }

    @Test("Neues Release verlangt neuere App → appTooOld")
    func remoteRequiresNewerApp() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        try env.publishSequence2 { $0["min_app_version"] = "3.0.0" }
        let store = env.makeStore()
        _ = try await store.loadInitial()
        await #expect(throws: CatalogError.appTooOld(required: "3.0.0")) { try await store.refresh() }
        #expect(!env.cacheHasManifest)
    }

    @Test("Neues Release mit nicht unterstütztem Regelschema → unsupportedFormat, Start-Snapshot bleibt", arguments: [
        "0.3.0", "1.0.0", "garbage",
    ])
    func remoteUnsupportedRuleSchema(version: String) async throws {
        let env = try Environment()
        defer { env.work.remove() }
        // min_app_version bleibt 1.0.0: Nur der Katalog selbst kann das Release ablehnen.
        try env.server.setRuleSchemaVersion(version, signer: env.signer)
        try env.server.editManifest(signer: env.signer) { $0["sequence"] = 2 }
        let store = env.makeStore()
        #expect(try await store.loadInitial().manifest.sequence == 1)

        await #expect(throws: CatalogError.unsupportedFormat("rule_schema_version \(version)")) { try await store.refresh() }
        #expect(env.cdn.requests == ["manifest.json", "manifest.sig"])
        #expect(!env.cacheHasManifest)
        #expect(try highestAcceptedSequence(in: env.cacheURL) == 1)

        // Im Speicher gilt weiter Stand 1: dasselbe Release erneut angeboten = nichts Neues (kein Rollback).
        env.cdn.serve(Fixture.releaseDirectory)
        #expect(try await store.refresh() == nil)
        #expect(try await env.makeStore().loadInitial().manifest.sequence == 1)
    }

    @Test("Nicht unterstütztes Regelschema nach akzeptiertem Download: Cache-Stand bleibt; korrigiertes Release (0.2.7) wird angenommen")
    func remoteUnsupportedRuleSchemaKeepsCachedState() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        try env.publishSequence2()
        let release2 = env.work.url.appending(path: "release-2", directoryHint: .isDirectory)
        try FileManager.default.copyItem(at: env.server.directory, to: release2)
        let store = env.makeStore()
        _ = try await store.loadInitial()
        #expect(try await store.refresh()?.manifest.sequence == 2)
        let cachedBefore = env.cacheContents()

        // Release 3 verlangt keine neuere App, nutzt aber ein neueres Regelschema.
        try env.server.setRuleSchemaVersion("0.3.0", signer: env.signer)
        try env.server.editManifest(signer: env.signer) { $0["sequence"] = 3 }
        env.cdn.resetRequests()
        await #expect(throws: CatalogError.unsupportedFormat("rule_schema_version 0.3.0")) { try await store.refresh() }
        #expect(env.cdn.requests == ["manifest.json", "manifest.sig"])
        #expect(env.cacheContents() == cachedBefore)
        #expect(try highestAcceptedSequence(in: env.cacheURL) == 2)

        // Im Speicher gilt weiter Stand 2.
        env.cdn.serve(release2)
        #expect(try await store.refresh() == nil)

        // Neustart: Stand 2 aus dem Cache.
        let restarted = try await env.makeStore().loadInitial()
        #expect(restarted.source == .cached)
        #expect(restarted.manifest.sequence == 2)
        #expect(restarted.manifest.ruleSchemaVersion == "0.2.0")
        #expect(restarted.trials.count == 25)
        #expect(restarted.trials.first { $0.nctId == "NCT06119581" }?.title == "Geänderter Titel (Test)")

        // Server korrigiert: Release 4 mit unterstützter PATCH-Version wird angenommen.
        try env.server.setRuleSchemaVersion("0.2.7", signer: env.signer)
        try env.server.editManifest(signer: env.signer) { $0["sequence"] = 4 }
        env.cdn.serve(env.server.directory)
        let fixed = try #require(try await store.refresh())
        #expect(fixed.manifest.sequence == 4)
        #expect(fixed.manifest.ruleSchemaVersion == "0.2.7")
        #expect(fixed.trials.count == 25)
        #expect(fixed.issues.isEmpty)
    }

    /// Gemerkte höchste `sequence` (Zustand im Cache-Ordner, wie in `Environment.makeStore()` ohne `stateDirectory`).
    private func highestAcceptedSequence(in directory: URL) throws -> Int? {
        let data = try Data(contentsOf: directory.appending(path: "state.json"))
        return (try JSONSerialization.jsonObject(with: data) as? [String: Any])?["highest_accepted_sequence"] as? Int
    }

    @Test("Defektes Paket vom CDN: Stand wird übernommen, Paket fehlt; nächste Aktualisierung repariert")
    func defectivePackIsIsolatedAndRepaired() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        let newPath = try env.publishSequence2()
        env.cdn.override(newPath, with: Data("defekt".utf8))
        let store = env.makeStore()
        _ = try await store.loadInitial()

        let partial = try #require(try await store.refresh())
        #expect(partial.manifest.sequence == 2)
        #expect(partial.trials.count == 24)
        #expect(partial.issues == [CatalogIssue(part: .pack(id: "shard-01", trialCount: 1), error: .hashMismatch(newPath))])
        #expect(env.cacheHasManifest)

        // Neustart: Stand 2 aus dem Cache, Paket fehlt weiterhin.
        let restarted = try await env.makeStore().loadInitial()
        #expect(restarted.source == .cached)
        #expect(restarted.trials.count == 24)
        #expect(restarted.issues == [CatalogIssue(part: .pack(id: "shard-01", trialCount: 1), error: .corrupt("Datei fehlt: \(newPath)"))])

        // CDN repariert: gleiche sequence, fehlendes Paket wird nachgeladen.
        env.cdn.override(newPath, with: nil)
        env.cdn.resetRequests()
        let repaired = try #require(try await store.refresh())
        #expect(repaired.trials.count == 25)
        #expect(repaired.issues.isEmpty)
        #expect(env.cdn.requests == ["manifest.json", "manifest.sig", newPath])
        #expect(try await env.makeStore().loadInitial().issues.isEmpty)
    }

    @Test("Paket auf dem CDN nicht vorhanden (404): wie defektes Paket")
    func missingPackOnServer() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        let newPath = try env.publishSequence2()
        env.cdn.fail(newPath, with: .http(404))
        let store = env.makeStore()
        _ = try await store.loadInitial()
        let snapshot = try #require(try await store.refresh())
        #expect(snapshot.trials.count == 24)
        #expect(snapshot.issues == [CatalogIssue(part: .pack(id: "shard-01", trialCount: 1), error: .corrupt("Datei fehlt: \(newPath)"))])
    }

    @Test("Übertragungsfehler → network, nichts wird übernommen")
    func transportFailureKeepsState() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        let newPath = try env.publishSequence2()
        let store = env.makeStore()
        _ = try await store.loadInitial()

        env.cdn.fail(newPath, with: .transport("offline"))
        await #expect(throws: CatalogError.network("offline")) { try await store.refresh() }
        #expect(!env.cacheHasManifest)
        #expect(try await env.makeStore().loadInitial().manifest.sequence == 1)

        env.cdn.fail("manifest.json", with: .http(503))
        await #expect(throws: CatalogError.network("HTTP 503")) { try await store.refresh() }

        // Verbindung wieder da: Aktualisierung gelingt.
        env.cdn.fail("manifest.json", with: nil)
        env.cdn.fail(newPath, with: nil)
        #expect(try await store.refresh()?.manifest.sequence == 2)
    }

    @Test("Komplett defektes Release ersetzt keinen funktionierenden Stand")
    func fullyBrokenReleaseIsRejected() async throws {
        let env = try Environment()
        defer { env.work.remove() }
        // Alle Pakete verweisen auf nicht vorhandene Hashes.
        try env.server.editManifest(signer: env.signer) { manifest in
            manifest["sequence"] = 2
            guard var packs = manifest["packs"] as? [[String: Any]] else { return }
            for index in packs.indices {
                let fake = String(repeating: String(index % 10), count: 64)
                packs[index]["sha256"] = fake
                packs[index]["path"] = "packs/\(fake).json.gz"
            }
            manifest["packs"] = packs
        }
        let store = env.makeStore()
        _ = try await store.loadInitial()
        await #expect(throws: CatalogError.self) { try await store.refresh() }
        #expect(!env.cacheHasManifest)
    }
}
