import Foundation

/// Lädt und aktualisiert den signierten Studienkatalog.
///
/// Quellen:
/// - **Start-Snapshot** im App-Bundle (Dateien flach, Suche über den letzten Pfadteil von `path`). Er ist durch die
///   Code-Signatur der App geschützt und deshalb immer als Rückfall erlaubt, auch wenn er älter ist als ein früher
///   akzeptierter Stand.
/// - **Cache** (`Library/Caches/Catalog`): zuletzt akzeptiertes Manifest + Signatur, geänderte Dateien flach nach
///   Dateiname. iOS darf diesen Ordner jederzeit leeren; dann gilt wieder der Start-Snapshot.
/// - **Zustand** (`Library/Application Support/Catalog/state.json`, vom Backup ausgenommen): höchste akzeptierte
///   `sequence` (Rollback-Schutz). Bewusst nicht im Cache, damit sie ein Leeren des Caches übersteht. Enthält nur
///   eine Zahl, keine Nutzer- oder Gesundheitsdaten.
/// - **CDN** (`configuration.baseURL`), nur in `refresh()`.
///
/// Jedes Manifest wird bei jedem Laden per Signatur geprüft, jede Datei per SHA-256. Ein defektes Paket verwirft
/// nicht den Katalog: seine Studien fehlen, der Fehler steht in `CatalogSnapshot.issues`.
public actor CatalogStore {
    private let configuration: CatalogConfiguration
    private let snapshotDirectory: URL?
    private let cacheDirectory: URL
    private let stateDirectory: URL
    private let fetch: CatalogTransport.Fetch
    private let now: @Sendable () -> Date

    private var current: CatalogSnapshot?
    private var refreshTask: Task<CatalogSnapshot?, any Error>?

    /// - Parameters:
    ///   - bundle: enthält den Start-Snapshot flach in den Ressourcen.
    ///   - cacheDirectory: Standard `Library/Caches/Catalog`.
    ///   - stateDirectory: Ort des Rollback-Schutzes. Standard `Library/Application Support/Catalog`; wird nur
    ///     `cacheDirectory` angegeben (Werkzeuge, Tests), liegt der Zustand dort.
    public init(configuration: CatalogConfiguration, bundle: Bundle = .main, cacheDirectory: URL? = nil, stateDirectory: URL? = nil) {
        self.init(
            configuration: configuration, snapshotDirectory: bundle.resourceURL, cacheDirectory: cacheDirectory,
            stateDirectory: stateDirectory
        )
    }

    /// Variante mit Verzeichnis statt Bundle (Werkzeuge, Tests). Das Verzeichnis darf flach oder im
    /// Release-Layout (`packs/…`, `places/…`) aufgebaut sein; `nil` = kein Start-Snapshot.
    public init(configuration: CatalogConfiguration, snapshotDirectory: URL?, cacheDirectory: URL? = nil, stateDirectory: URL? = nil) {
        self.init(
            configuration: configuration, snapshotDirectory: snapshotDirectory, cacheDirectory: cacheDirectory,
            stateDirectory: stateDirectory, fetch: CatalogTransport.urlSession()
        )
    }

    /// - Parameter now: Uhr für die Ablaufprüfung in `refresh()` (Tests).
    init(
        configuration: CatalogConfiguration, snapshotDirectory: URL?, cacheDirectory: URL?, stateDirectory: URL? = nil,
        fetch: @escaping CatalogTransport.Fetch, now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.configuration = configuration
        self.snapshotDirectory = snapshotDirectory
        self.cacheDirectory = cacheDirectory ?? Self.defaultCacheDirectory
        self.stateDirectory = stateDirectory ?? (cacheDirectory ?? Self.defaultStateDirectory)
        self.fetch = fetch
        self.now = now
    }

    /// `Library/Caches/Catalog`.
    public static var defaultCacheDirectory: URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return caches.appending(path: "Catalog", directoryHint: .isDirectory)
    }

    /// `Library/Application Support/Catalog` – wird von iOS nicht geleert (anders als `Library/Caches`).
    public static var defaultStateDirectory: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support.appending(path: "Catalog", directoryHint: .isDirectory)
    }

    // MARK: - Öffentliche Schnittstelle

    /// Neuester gültiger Stand aus Cache oder Bundle; prüft Signatur, Format, App-Version, Regelschema, Rollback und
    /// Hashes. Ein Stand, den diese App nicht versteht (`.appTooOld`, `.unsupportedFormat`), wird übergangen.
    /// - Throws: `CatalogError`, wenn weder Cache noch Bundle einen brauchbaren Stand liefern
    ///   (Fehler des Bundle-Stands hat Vorrang, z. B. `.appTooOld`, `.signatureInvalid`).
    public func loadInitial() async throws -> CatalogSnapshot {
        let snapshot = try loadBestLocal()
        current = snapshot
        return snapshot
    }

    /// Lädt das Manifest vom CDN. Übernimmt es nur bei höherer `sequence` und lädt nur Dateien, die weder im Cache
    /// noch im Bundle liegen. Bei gleicher `sequence` werden zuvor defekte Teile nachgeladen (Reparatur).
    /// Ein Manifest, dessen `expires_at` schon vorbei ist, wird nur übernommen, wenn seine `sequence` bereits einmal
    /// akzeptiert war (z. B. erneutes Laden nach geleertem Cache) – so lassen sich alte, signierte Releases nicht
    /// nachträglich einspielen.
    ///
    /// - Returns: neuer Stand, oder `nil` = nichts Neues bzw. kein `baseURL` konfiguriert.
    /// - Throws: `.network`, `.rollback`, `.expired`, `.signatureInvalid`, `.appTooOld`, `.unsupportedFormat` (auch
    ///   nicht unterstützte `rule_schema_version`), `.corrupt` (Manifest zu groß); in allen Fällen bleibt der bisherige
    ///   Stand unverändert. Inhaltlich defekte oder zu große Einzelpakete werfen nicht, sondern stehen in `issues`.
    public func refresh() async throws -> CatalogSnapshot? {
        guard let baseURL = configuration.baseURL else { return nil }
        if let running = refreshTask {
            return try await running.value
        }
        let task = Task { try await performRefresh(baseURL: baseURL) }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    // MARK: - Lokale Stände

    private struct Candidate {
        let verified: VerifiedManifest
        let source: CatalogSnapshot.Source
    }

    private func loadBestLocal() throws(CatalogError) -> CatalogSnapshot {
        let highest = highestAcceptedSequence()
        let keys = configuration.trustedPublicKeys

        let bundled = snapshotDirectory.flatMap { ReleaseAssembler.readManifest(in: $0, keys: keys) }?
            .flatMap { verified in checked(verified, minimumSequence: nil) }
        let cached = ReleaseAssembler.readManifest(in: cacheDirectory, keys: keys)?
            .flatMap { verified in checked(verified, minimumSequence: highest) }

        // Höchste sequence zuerst; bei Gleichstand das Bundle (unveränderlich, durch die App-Signatur geschützt).
        var candidates: [Candidate] = []
        if case .success(let verified)? = cached { candidates.append(Candidate(verified: verified, source: .cached)) }
        if case .success(let verified)? = bundled { candidates.append(Candidate(verified: verified, source: .bundled)) }
        candidates.sort { lhs, rhs in
            lhs.verified.manifest.sequence != rhs.verified.manifest.sequence
                ? lhs.verified.manifest.sequence > rhs.verified.manifest.sequence
                : lhs.source == .bundled
        }

        var firstError: CatalogError?
        for candidate in candidates {
            let snapshot = ReleaseAssembler.assemble(candidate.verified.manifest, reader: reader(preferring: candidate.source), source: candidate.source)
            guard ReleaseAssembler.isUsable(snapshot) else {
                firstError = firstError ?? snapshot.issues.first?.error
                continue
            }
            let sequence = snapshot.manifest.sequence
            if sequence > highest { saveHighestAcceptedSequence(sequence) }
            if snapshot.source == .bundled, cached != nil {
                // Cache ist überholt oder ungültig: Manifest entfernen, nur noch vom Bundle-Stand genutzte Dateien behalten.
                pruneCache(keeping: snapshot.manifest, removeManifest: true)
            }
            return snapshot
        }

        if case .failure(let error)? = bundled { throw error }
        if let firstError { throw firstError }
        if case .failure(let error)? = cached { throw error }
        throw CatalogError.corrupt("kein Start-Snapshot gefunden")
    }

    /// Kompatibilität und Rollback-Schutz für ein signaturgeprüftes Manifest.
    private func checked(_ verified: VerifiedManifest, minimumSequence: Int?) -> Result<VerifiedManifest, CatalogError> {
        do throws(CatalogError) {
            try ReleaseAssembler.checkCompatibility(verified.manifest, appVersion: configuration.appVersion)
            if let minimumSequence, verified.manifest.sequence < minimumSequence {
                throw .rollback(current: minimumSequence, offered: verified.manifest.sequence)
            }
            return .success(verified)
        } catch {
            return .failure(error)
        }
    }

    private func reader(preferring source: CatalogSnapshot.Source, preloaded: [String: Data] = [:]) -> ReleaseReader {
        let roots = source == .bundled
            ? [snapshotDirectory, cacheDirectory].compactMap { $0 }
            : [cacheDirectory, snapshotDirectory].compactMap { $0 }
        return ReleaseReader(roots: roots, preloaded: preloaded)
    }

    // MARK: - Aktualisierung

    private static let maxManifestBytes = 1 << 20
    private static let maxSignatureBytes = 1 << 10

    private func performRefresh(baseURL: URL) async throws(CatalogError) -> CatalogSnapshot? {
        if current == nil { current = try? loadBestLocal() }
        let currentSequence = current?.manifest.sequence ?? 0
        let highest = highestAcceptedSequence()

        let manifestData = try await download(baseURL.appending(path: "manifest.json"), limit: Self.maxManifestBytes)
        let signatureData = try await download(baseURL.appending(path: "manifest.sig"), limit: Self.maxSignatureBytes)
        guard let signature = String(data: signatureData, encoding: .utf8) else { throw .signatureInvalid }
        let verified = try ReleaseAssembler.verify(
            manifest: manifestData, signature: signature, keys: configuration.trustedPublicKeys
        ).get()
        try ReleaseAssembler.checkCompatibility(verified.manifest, appVersion: configuration.appVersion)

        let offered = verified.manifest.sequence
        if offered < currentSequence { throw .rollback(current: currentSequence, offered: offered) }
        if offered < highest { throw .rollback(current: highest, offered: offered) }
        if offered == currentSequence { return try await repairCurrent(baseURL: baseURL) }
        // Abgelaufen und nie akzeptiert: wahrscheinlich ein wieder eingespieltes altes Release. Unlesbares
        // `expires_at` gilt als abgelaufen (wie `CatalogSnapshot.isExpired`).
        if offered > highest, Timestamp.parse(verified.manifest.expiresAt).map({ $0 <= now() }) ?? true {
            throw .expired(expiresAt: verified.manifest.expiresAt)
        }

        // Nur Dateien laden, die nicht schon geprüft in Cache oder Bundle liegen (inhaltsadressiert).
        let local = reader(preferring: .cached)
        var downloads: [String: Data] = [:]
        for part in verified.manifest.parts where part.isWellFormed {
            if case .success = local.verifiedBytes(part) { continue }
            if let data = try await downloadPart(part, baseURL: baseURL) {
                downloads[part.fileName] = data
            }
        }

        let snapshot = ReleaseAssembler.assemble(
            verified.manifest, reader: reader(preferring: .cached, preloaded: downloads), source: .downloaded
        )
        guard ReleaseAssembler.isUsable(snapshot) else {
            // Ein vollständig unbrauchbares Release ersetzt keinen funktionierenden Stand.
            throw snapshot.issues.first?.error ?? .corrupt("kein Paket lesbar")
        }
        commit(verified, files: validFiles(downloads, of: verified.manifest))
        current = snapshot
        return snapshot
    }

    /// Lädt Teile des aktuellen Stands nach, die beim Laden defekt waren oder fehlten.
    private func repairCurrent(baseURL: URL) async throws(CatalogError) -> CatalogSnapshot? {
        guard let current, !current.issues.isEmpty else { return nil }
        let manifest = current.manifest
        let failedParts: [ReleasePart] = current.issues.compactMap { issue in
            switch issue.part {
            case .pack(let id, _):
                manifest.packs.first { $0.id == id }.map(ReleasePart.init)
            case .places:
                ReleasePart(manifest.places)
            case .notice:
                ReleasePart(manifest.noticeFile)
            }
        }
        var downloads: [String: Data] = [:]
        for part in failedParts where part.isWellFormed {
            if let data = try await downloadPart(part, baseURL: baseURL) {
                downloads[part.fileName] = data
            }
        }
        let files = validFiles(downloads, of: manifest)
        guard !files.isEmpty else { return nil }

        let repaired = ReleaseAssembler.assemble(manifest, reader: reader(preferring: current.source, preloaded: files), source: current.source)
        guard repaired.issues.count < current.issues.count else { return nil }
        writeFiles(files)
        self.current = repaired
        return repaired
    }

    /// Lädt Manifest oder Signatur; die Übertragung bricht ab, sobald mehr als `limit` Bytes ankommen.
    private func download(_ url: URL, limit: Int) async throws(CatalogError) -> Data {
        do throws(CatalogTransport.Failure) {
            return try await fetch(url, limit)
        } catch .tooLarge {
            throw .corrupt("\(url.lastPathComponent) zu groß")
        } catch {
            throw .network(error.description)
        }
    }

    /// Lädt eine Datei des Releases, höchstens so groß, wie das signierte Manifest angibt (plus Spielraum).
    /// `nil` = auf dem Server nicht vorhanden (404/410) oder größer als angegeben; das Teil gilt dann als defekt und
    /// steht in `issues`. Andere Übertragungsfehler brechen die Aktualisierung ab, damit kein halber Stand entsteht.
    private func downloadPart(_ part: ReleasePart, baseURL: URL) async throws(CatalogError) -> Data? {
        do throws(CatalogTransport.Failure) {
            return try await fetch(baseURL.appending(path: part.path), part.downloadLimit)
        } catch .http(let status) where status == 404 || status == 410 {
            return nil
        } catch .tooLarge {
            return nil
        } catch {
            throw .network(error.description)
        }
    }

    /// Nur Dateien mit passender Prüfsumme kommen in den Cache.
    private func validFiles(_ downloads: [String: Data], of manifest: Manifest) -> [String: Data] {
        var expected: [String: String] = [:]
        for part in manifest.parts { expected[part.fileName] = part.sha256 }
        return downloads.filter { name, data in expected[name] == ReleaseReader.sha256Hex(data) }
    }

    // MARK: - Cache

    private var manifestURL: URL { cacheDirectory.appending(path: "manifest.json", directoryHint: .notDirectory) }
    private var signatureURL: URL { cacheDirectory.appending(path: "manifest.sig", directoryHint: .notDirectory) }
    private var stateURL: URL { stateDirectory.appending(path: "state.json", directoryHint: .notDirectory) }
    /// Frühere Ablage im (purgebaren) Cache; wird beim ersten Lesen übernommen und entfernt.
    private var legacyStateURL: URL { cacheDirectory.appending(path: "state.json", directoryHint: .notDirectory) }

    private struct CacheState: Codable {
        var highestAcceptedSequence: Int
    }

    /// Höchste je akzeptierte `sequence` (0 = noch keine). Übernimmt einen Wert aus der früheren Ablage im Cache.
    private func highestAcceptedSequence() -> Int {
        let stored = Self.readSequence(at: stateURL)
        guard legacyStateURL.standardizedFileURL != stateURL.standardizedFileURL,
              let legacy = Self.readSequence(at: legacyStateURL)
        else { return stored ?? 0 }
        let highest = max(stored ?? 0, legacy)
        if highest > (stored ?? 0) { saveHighestAcceptedSequence(highest) }
        // Alte Datei erst entfernen, wenn der Wert sicher an der neuen Stelle steht.
        if Self.readSequence(at: stateURL) == highest {
            try? FileManager.default.removeItem(at: legacyStateURL)
        }
        return highest
    }

    private static func readSequence(at url: URL) -> Int? {
        guard let data = try? Data(contentsOf: url),
              let state = try? Manifest.makeDecoder().decode(CacheState.self, from: data)
        else { return nil }
        return state.highestAcceptedSequence
    }

    private func saveHighestAcceptedSequence(_ sequence: Int) {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        guard let data = try? encoder.encode(CacheState(highestAcceptedSequence: sequence)) else { return }
        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: stateDirectory.path(percentEncoded: false)) {
            try? fileManager.createDirectory(at: stateDirectory, withIntermediateDirectories: true)
        }
        // Nicht ins Backup: auf einem neuen Gerät beginnt der Rollback-Schutz beim Start-Snapshot der App.
        // Am Ordner gesetzt, weil atomares Schreiben die Datei (und ihre Attribute) jedes Mal ersetzt.
        var directory = stateDirectory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? directory.setResourceValues(values)
        try? data.write(to: stateURL, options: .atomic)
    }

    /// Schreibt ein akzeptiertes Release in den Cache: erst die Dateien, zuletzt Signatur und Manifest.
    /// Schlägt das Schreiben fehl, bleibt der Stand für diese Sitzung im Speicher gültig (Cache ist nur Beschleunigung).
    private func commit(_ verified: VerifiedManifest, files: [String: Data]) {
        saveHighestAcceptedSequence(max(verified.manifest.sequence, highestAcceptedSequence()))
        guard writeFiles(files) else { return }
        do {
            try Data(verified.signature.utf8).write(to: signatureURL, options: .atomic)
            try verified.data.write(to: manifestURL, options: .atomic)
        } catch {
            return
        }
        pruneCache(keeping: verified.manifest, removeManifest: false)
    }

    @discardableResult
    private func writeFiles(_ files: [String: Data]) -> Bool {
        do {
            try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)
            for (name, data) in files {
                try data.write(to: cacheDirectory.appending(path: name, directoryHint: .notDirectory), options: .atomic)
            }
            return true
        } catch {
            return false
        }
    }

    /// Entfernt Cache-Dateien, die der Stand `manifest` nicht braucht.
    private func pruneCache(keeping manifest: Manifest, removeManifest: Bool) {
        var keep: Set<String> = Set(manifest.parts.map(\.fileName)).union(["state.json"])
        if !removeManifest { keep.formUnion(["manifest.json", "manifest.sig"]) }
        let fileManager = FileManager.default
        guard let contents = try? fileManager.contentsOfDirectory(at: cacheDirectory, includingPropertiesForKeys: nil) else {
            return
        }
        for url in contents where !keep.contains(url.lastPathComponent) {
            try? fileManager.removeItem(at: url)
        }
    }
}
