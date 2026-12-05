import CryptoKit
import Foundation
import StudienfinderCore

/// Signaturgeprüftes Manifest samt Originalbytes (werden unverändert in den Cache geschrieben).
struct VerifiedManifest: Sendable {
    let manifest: Manifest
    let data: Data
    let signature: String
}

/// Eine Datei des Releases mit erwarteter Prüfsumme und – soweit das Manifest sie nennt – Größe.
struct ReleasePart: Sendable, Hashable {
    let path: String
    let sha256: String
    /// Größe laut signiertem Manifest (`bytes` bei Paketen und Ortsliste); `nil` = keine Angabe (NOTICE).
    var expectedBytes: Int?

    init(path: String, sha256: String, expectedBytes: Int? = nil) {
        self.path = path
        self.sha256 = sha256
        self.expectedBytes = expectedBytes
    }

    init(_ pack: PackRef) { self.init(path: pack.path, sha256: pack.sha256, expectedBytes: pack.bytes) }
    init(_ places: PlacesRef) { self.init(path: places.path, sha256: places.sha256, expectedBytes: places.bytes) }
    init(_ file: FileRef) { self.init(path: file.path, sha256: file.sha256) }

    /// Spielraum über der angegebenen Größe (die Prüfsumme entscheidet ohnehin über die Gültigkeit).
    static let sizeAllowance = 64 * 1024
    /// Obergrenze für Dateien ohne Größenangabe im Manifest (NOTICE).
    static let maxUnsizedBytes = 1 << 20
    /// Absolute Obergrenze, auch wenn das Manifest mehr angibt.
    static let maxPartBytes = 64 << 20

    /// Höchstzahl an Bytes, die beim Herunterladen angenommen werden; mehr wird abgebrochen, statt die App mit einer
    /// endlosen Antwort zu füllen.
    var downloadLimit: Int {
        guard let expectedBytes, expectedBytes >= 0 else { return Self.maxUnsizedBytes }
        return min(expectedBytes, Self.maxPartBytes) + Self.sizeAllowance
    }

    /// Dateiname, unter dem die Datei flach (App-Bundle, Cache) abgelegt ist.
    var fileName: String { path.split(separator: "/").last.map(String.init) ?? path }

    /// Schutz in der Tiefe (das Manifest ist signiert): keine absoluten Pfade, kein `..`, nur Hex-Prüfsummen.
    var isWellFormed: Bool {
        let components = path.split(separator: "/", omittingEmptySubsequences: false)
        let pathOK = !path.isEmpty && !path.hasPrefix("/") && !path.contains("\\")
            && components.allSatisfy { !$0.isEmpty && $0 != "." && $0 != ".." }
        let hashOK = sha256.count == 64 && sha256.allSatisfy { $0.isHexDigit && !$0.isUppercase }
        return pathOK && hashOK
    }
}

extension Manifest {
    /// Alle Dateien, die zum Release gehören (Pakete, Ortsliste, NOTICE).
    var parts: [ReleasePart] {
        packs.map(ReleasePart.init) + [ReleasePart(places), ReleasePart(noticeFile)]
    }
}

/// Liest Release-Dateien inhaltsgeprüft aus bereits geladenen Daten und mehreren Verzeichnissen.
///
/// Gesucht wird je Verzeichnis zuerst flach über den letzten Pfadteil (so liegen die Dateien im App-Bundle und im
/// Cache), dann im Release-Layout (`packs/<sha256>.json.gz`). Die erste Datei mit passendem SHA-256 gewinnt; weil
/// Pakete inhaltsadressiert sind, ist egal, aus welcher Quelle sie stammen.
struct ReleaseReader: Sendable {
    var roots: [URL]
    /// Heruntergeladene, noch nicht gespeicherte Dateien nach Dateiname.
    var preloaded: [String: Data] = [:]

    func verifiedBytes(_ part: ReleasePart) -> Result<Data, CatalogError> {
        guard part.isWellFormed else { return .failure(.corrupt("ungültiger Eintrag im Manifest: \(part.path)")) }
        var sawFile = false
        if let data = preloaded[part.fileName] {
            sawFile = true
            if Self.sha256Hex(data) == part.sha256 { return .success(data) }
        }
        for url in candidateURLs(for: part) {
            guard let data = try? Data(contentsOf: url) else { continue }
            sawFile = true
            if Self.sha256Hex(data) == part.sha256 { return .success(data) }
        }
        return .failure(sawFile ? .hashMismatch(part.path) : .corrupt("Datei fehlt: \(part.path)"))
    }

    private func candidateURLs(for part: ReleasePart) -> [URL] {
        roots.flatMap { root -> [URL] in
            let flat = root.appending(path: part.fileName, directoryHint: .notDirectory)
            guard part.fileName != part.path else { return [flat] }
            return [flat, root.appending(path: part.path, directoryHint: .notDirectory)]
        }
    }

    static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).hexString
    }
}

/// Prüft Kompatibilität und setzt aus Manifest und Dateien einen `CatalogSnapshot` zusammen.
enum ReleaseAssembler {
    /// Unterstützte `pack_format_version`.
    static let supportedPackFormatVersion = 1

    /// Liest und prüft `manifest.json` + `manifest.sig` aus einem Verzeichnis. `nil` = kein Manifest vorhanden.
    static func readManifest(in directory: URL, keys: [String: Data]) -> Result<VerifiedManifest, CatalogError>? {
        let manifestURL = directory.appending(path: "manifest.json", directoryHint: .notDirectory)
        guard let data = try? Data(contentsOf: manifestURL) else { return nil }
        let signatureURL = directory.appending(path: "manifest.sig", directoryHint: .notDirectory)
        guard let signatureData = try? Data(contentsOf: signatureURL),
              let signature = String(data: signatureData, encoding: .utf8)
        else {
            return .failure(.signatureInvalid)
        }
        return verify(manifest: data, signature: signature, keys: keys)
    }

    static func verify(manifest data: Data, signature: String, keys: [String: Data]) -> Result<VerifiedManifest, CatalogError> {
        do {
            let manifest = try ManifestVerifier.verify(manifest: data, signatureBase64: signature, keys: keys)
            return .success(VerifiedManifest(manifest: manifest, data: data, signature: signature))
        } catch {
            return .failure(error as? CatalogError ?? .corrupt("manifest.json"))
        }
    }

    /// `min_app_version` (zuerst, weil am ehesten behebbar), Paketformat und Regelschema.
    ///
    /// Ein nicht unterstütztes Regelschema heißt: Diese App ist zu alt für das Release, obwohl der Server keine höhere
    /// `min_app_version` verlangt. Gemeldet wird es als `.unsupportedFormat` (nicht `.appTooOld`, weil keine
    /// Mindestversion bekannt ist, die man nennen könnte). Beide Fehler werden gleich behandelt: Der Stand wird nicht
    /// übernommen, die App bleibt beim zuletzt akzeptierten Stand (Cache oder Bundle) und bittet um ein Update.
    static func checkCompatibility(_ manifest: Manifest, appVersion: String) throws(CatalogError) {
        guard let required = AppVersion(manifest.minAppVersion) else {
            throw .unsupportedFormat("min_app_version \(manifest.minAppVersion)")
        }
        // Unlesbare eigene Version gilt als zu alt (lieber kein Katalog als ein falsch interpretierter).
        guard let installed = AppVersion(appVersion), installed >= required else {
            throw .appTooOld(required: manifest.minAppVersion)
        }
        guard manifest.packFormatVersion == supportedPackFormatVersion else {
            throw .unsupportedFormat("pack_format_version \(manifest.packFormatVersion)")
        }
        guard RuleSchemaVersion.isSupported(manifest.ruleSchemaVersion) else {
            throw .unsupportedFormat("rule_schema_version \(manifest.ruleSchemaVersion)")
        }
    }

    /// Lädt alle Teile. Fehler einzelner Teile landen in `issues`, der Rest bleibt nutzbar.
    static func assemble(_ manifest: Manifest, reader: ReleaseReader, source: CatalogSnapshot.Source) -> CatalogSnapshot {
        var issues: [CatalogIssue] = []
        var trials: [TrialEntry] = []
        var seen = Set<String>()
        let suppressedIDs = Set(manifest.suppressedTrials.map(\.nctId))

        for pack in manifest.packs {
            switch loadPack(pack, manifest: manifest, reader: reader) {
            case .success(let packTrials):
                for trial in packTrials where !suppressedIDs.contains(trial.nctId) && seen.insert(trial.nctId).inserted {
                    trials.append(trial)
                }
                // Einzelne unlesbare Studien überspringt `TrialPack`; sie fehlen, der Rest des Pakets bleibt.
                let missing = pack.trialCount - packTrials.count
                if missing > 0 {
                    issues.append(CatalogIssue(
                        part: .pack(id: pack.id, trialCount: missing),
                        error: .corrupt("\(pack.id): \(missing) von \(pack.trialCount) Studien unlesbar")
                    ))
                }
            case .failure(let error):
                issues.append(CatalogIssue(part: .pack(id: pack.id, trialCount: pack.trialCount), error: error))
            }
        }

        var places: [Place] = []
        switch loadPlaces(manifest.places, reader: reader) {
        case .success(let loaded): places = loaded
        case .failure(let error): issues.append(CatalogIssue(part: .places, error: error))
        }

        var noticeText = ""
        switch loadNotice(manifest.noticeFile, reader: reader) {
        case .success(let text): noticeText = text
        case .failure(let error): issues.append(CatalogIssue(part: .notice, error: error))
        }

        return CatalogSnapshot(
            manifest: manifest, trials: trials, suppressed: manifest.suppressedTrials, places: places,
            noticeText: noticeText, source: source, issues: issues
        )
    }

    /// Ein Stand ist unbrauchbar, wenn keine einzige Studie gelesen werden konnte, obwohl welche fehlen.
    static func isUsable(_ snapshot: CatalogSnapshot) -> Bool {
        !snapshot.trials.isEmpty || snapshot.missingTrialCount == 0
    }

    // MARK: - Teile

    private static func loadPack(_ pack: PackRef, manifest: Manifest, reader: ReleaseReader) -> Result<[TrialEntry], CatalogError> {
        let part = ReleasePart(path: pack.path, sha256: pack.sha256)
        return reader.verifiedBytes(part).flatMap { compressed in
            Result { () throws(CatalogError) -> [TrialEntry] in
                let json = try catalogError { try Gzip.decompress(compressed) }
                let trialPack: TrialPack
                do {
                    trialPack = try StudienfinderJSON.decoder().decode(TrialPack.self, from: json)
                } catch {
                    throw .corrupt("\(pack.id): \(DecodingDiagnostics.describe(error))")
                }
                guard trialPack.formatVersion == manifest.packFormatVersion else {
                    throw .unsupportedFormat("\(pack.id): format_version \(trialPack.formatVersion.map(String.init) ?? "fehlt")")
                }
                guard let ruleSchemaVersion = trialPack.ruleSchemaVersion, ruleSchemaVersion == manifest.ruleSchemaVersion else {
                    throw .corrupt("\(pack.id): rule_schema_version \(trialPack.ruleSchemaVersion ?? "fehlt") ≠ \(manifest.ruleSchemaVersion)")
                }
                // Auch hier prüfen (nicht nur in `checkCompatibility`), damit kein Paket eines unbekannten Schemas die
                // Engine erreicht, gleich auf welchem Weg `assemble` aufgerufen wird.
                guard RuleSchemaVersion.isSupported(ruleSchemaVersion) else {
                    throw .unsupportedFormat("\(pack.id): rule_schema_version \(ruleSchemaVersion)")
                }
                return trialPack.trials
            }
        }
    }

    private static func loadPlaces(_ ref: PlacesRef, reader: ReleaseReader) -> Result<[Place], CatalogError> {
        reader.verifiedBytes(ReleasePart(path: ref.path, sha256: ref.sha256)).flatMap { compressed in
            Result { () throws(CatalogError) -> [Place] in
                let json = try catalogError { try Gzip.decompress(compressed) }
                do {
                    return try Manifest.makeDecoder().decode(PlacesEnvelope.self, from: json).places
                } catch {
                    throw .corrupt("Ortsliste: \(DecodingDiagnostics.describe(error))")
                }
            }
        }
    }

    private static func loadNotice(_ ref: FileRef, reader: ReleaseReader) -> Result<String, CatalogError> {
        reader.verifiedBytes(ReleasePart(path: ref.path, sha256: ref.sha256)).flatMap { data in
            guard let text = String(data: data, encoding: .utf8) else { return .failure(.corrupt("\(ref.path): kein UTF-8")) }
            return .success(text)
        }
    }

    private static func catalogError<T>(_ body: () throws -> T) throws(CatalogError) -> T {
        do {
            return try body()
        } catch let error as CatalogError {
            throw error
        } catch {
            throw .corrupt(String(describing: type(of: error)))
        }
    }
}

// MARK: - Dateiformat der Ortsliste

/// `{"format_version":1,"places":[…]}`.
struct PlacesEnvelope: Decodable {
    let formatVersion: Int
    let places: [Place]
}
