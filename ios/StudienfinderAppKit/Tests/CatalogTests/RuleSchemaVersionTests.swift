import Foundation
import Testing
@testable import Catalog

@Suite("Regelschema: nur unterstützte rule_schema_version")
struct RuleSchemaVersionTests {
    // MARK: - Parser

    @Test("Strenges SemVer MAJOR.MINOR.PATCH wird gelesen", arguments: [
        ("0.2.0", 0, 2, 0), ("0.2.7", 0, 2, 7), ("0.2.10", 0, 2, 10), ("1.0.0", 1, 0, 0), ("10.20.30", 10, 20, 30),
    ])
    func parsesStrictSemver(text: String, major: Int, minor: Int, patch: Int) throws {
        let version = try #require(RuleSchemaVersion(text))
        #expect(version.major == major)
        #expect(version.minor == minor)
        #expect(version.patch == patch)
        #expect(version.description == text)
    }

    @Test("Alles andere ist unlesbar", arguments: [
        "", "0", "0.2", "0.2.", ".2.0", "0..0", "0.2.0.0", "v0.2.0", " 0.2.0", "0.2.0 ", "0.2.0\n",
        "00.2.0", "0.02.0", "0.2.07", "+0.2.0", "-0.2.0", "0.-2.0", "0.+2.0", "0.2.x", "0.2.*", "0,2,0",
        "0.2.0-rc.1", "0.2.0+build.5", "\u{0660}.\u{0662}.\u{0660}", "\u{FF10}.\u{FF12}.\u{FF10}",
        "0.2.99999999999999999999", "garbage",
    ])
    func rejectsEverythingElse(text: String) {
        #expect(RuleSchemaVersion(text) == nil)
    }

    @Test("Unterstützt: Linie 0.2, jede PATCH-Version", arguments: ["0.2.0", "0.2.1", "0.2.7", "0.2.10", "0.2.999"])
    func supportedVersions(text: String) {
        #expect(RuleSchemaVersion.isSupported(text))
    }

    @Test("Nicht unterstützt: andere MINOR-/MAJOR-Version oder unlesbar", arguments: [
        "0.3.0", "0.1.9", "0.20.0", "1.0.0", "1.2.0", "garbage", "0.2", "0.2.0-rc.1", "",
    ])
    func unsupportedVersions(text: String) {
        #expect(!RuleSchemaVersion.isSupported(text))
    }

    @Test("Unterstützte Linie ist eine Konstante; das Fixture-Release liegt darin")
    func supportedLine() throws {
        #expect(RuleSchemaVersion.supported == RuleSchemaVersion.Line(major: 0, minor: 2))
        #expect(RuleSchemaVersion.supported.description == "0.2.x")
        #expect(RuleSchemaVersion.isSupported(try Fixture.manifest().ruleSchemaVersion))
        // Anheben = nur die Linie ändern.
        let next = RuleSchemaVersion.Line(major: 0, minor: 3)
        #expect(RuleSchemaVersion.isSupported("0.3.1", by: next))
        #expect(!RuleSchemaVersion.isSupported("0.2.0", by: next))
    }

    // MARK: - checkCompatibility

    @Test("checkCompatibility nimmt 0.2.x an", arguments: ["0.2.0", "0.2.7", "0.2.10"])
    func compatibleManifest(version: String) throws {
        try ReleaseAssembler.checkCompatibility(manifest(ruleSchemaVersion: version), appVersion: "1.0.0")
    }

    @Test("checkCompatibility lehnt andere Regelschemata als unsupportedFormat ab", arguments: [
        "0.3.0", "1.0.0", "garbage", "", "0.2", "0.2.0-rc.1",
    ])
    func incompatibleManifest(version: String) throws {
        let manifest = try manifest(ruleSchemaVersion: version)
        #expect(throws: CatalogError.unsupportedFormat("rule_schema_version \(version)")) {
            try ReleaseAssembler.checkCompatibility(manifest, appVersion: "1.0.0")
        }
    }

    @Test("Zu hohe min_app_version hat Vorrang (nennt die nötige Version)")
    func appTooOldTakesPrecedence() throws {
        let manifest = try manifest(ruleSchemaVersion: "0.3.0", minAppVersion: "2.0.0")
        #expect(throws: CatalogError.appTooOld(required: "2.0.0")) {
            try ReleaseAssembler.checkCompatibility(manifest, appVersion: "1.0.0")
        }
    }

    // MARK: - Laden

    @Test("Neue PATCH-Version des Regelschemas (0.2.7) wird geladen")
    func supportedPatchBumpLoads() async throws {
        let work = try TemporaryDirectory("schema-patch")
        defer { work.remove() }
        let signer = TestSigner()
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        try release.setRuleSchemaVersion("0.2.7", signer: signer)

        let store = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))
        let snapshot = try await store.loadInitial()
        #expect(snapshot.manifest.ruleSchemaVersion == "0.2.7")
        #expect(snapshot.trials.count == 25)
        #expect(snapshot.issues.isEmpty)
    }

    @Test("Start-Snapshot mit nicht unterstütztem Regelschema → unsupportedFormat", arguments: ["0.3.0", "1.0.0", "garbage"])
    func unsupportedBundleIsRejected(version: String) async throws {
        let work = try TemporaryDirectory("schema-bundle")
        defer { work.remove() }
        let signer = TestSigner()
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        try release.setRuleSchemaVersion(version, signer: signer)

        let store = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: release.directory, cacheDirectory: work.file("cache"))
        await #expect(throws: CatalogError.unsupportedFormat("rule_schema_version \(version)")) { try await store.loadInitial() }
    }

    @Test("Cache mit nicht unterstütztem Regelschema → Rückfall auf den Start-Snapshot")
    func unsupportedCacheFallsBackToBundle() async throws {
        let work = try TemporaryDirectory("schema-cache")
        defer { work.remove() }
        let signer = TestSigner()
        let cached = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "cached-release"))
        try cached.setRuleSchemaVersion("0.3.0", signer: signer)
        try cached.editManifest(signer: signer) { $0["sequence"] = 2 }
        let cacheURL = work.url.appending(path: "cache", directoryHint: .isDirectory)
        try cached.flatten(into: cacheURL)

        let store = CatalogStore(configuration: testConfiguration(signer: signer), snapshotDirectory: Fixture.releaseDirectory, cacheDirectory: cacheURL)
        let snapshot = try await store.loadInitial()
        #expect(snapshot.source == .bundled)
        #expect(snapshot.manifest.sequence == 1)
        #expect(snapshot.manifest.ruleSchemaVersion == "0.2.0")
        #expect(snapshot.trials.count == 25)
        #expect(snapshot.issues.isEmpty)
    }

    @Test("Paket mit nicht unterstütztem Regelschema wird abgelehnt, auch wenn es zum Manifest passt")
    func unsupportedPackIsRejectedEvenIfConsistent() throws {
        let work = try TemporaryDirectory("schema-pack")
        defer { work.remove() }
        let signer = TestSigner()
        let release = try ReleaseBuilder(copyingFixtureTo: work.url.appending(path: "release"))
        try release.setRuleSchemaVersion("1.0.0", signer: signer)
        let manifest = try release.manifest()

        // Direkt zusammensetzen, also ohne die Manifestprüfung in `checkCompatibility`.
        let snapshot = ReleaseAssembler.assemble(manifest, reader: ReleaseReader(roots: [release.directory]), source: .bundled)
        #expect(snapshot.trials.isEmpty)
        #expect(snapshot.issues == manifest.packs.map { pack in
            CatalogIssue(
                part: .pack(id: pack.id, trialCount: pack.trialCount),
                error: .unsupportedFormat("\(pack.id): rule_schema_version 1.0.0")
            )
        })
        #expect(!ReleaseAssembler.isUsable(snapshot))
    }

    // MARK: - Hilfen

    /// Fixture-Manifest mit geänderten Feldern (ohne Signatur; nur für `checkCompatibility`).
    private func manifest(ruleSchemaVersion: String, minAppVersion: String? = nil) throws -> Manifest {
        var object = try #require(JSONSerialization.jsonObject(with: Fixture.manifestData()) as? [String: Any])
        object["rule_schema_version"] = ruleSchemaVersion
        if let minAppVersion { object["min_app_version"] = minAppVersion }
        return try Manifest.makeDecoder().decode(Manifest.self, from: JSONSerialization.data(withJSONObject: object))
    }
}
