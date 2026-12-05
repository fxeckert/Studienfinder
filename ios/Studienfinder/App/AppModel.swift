//  AppModel.swift
//  Studienfinder
//
//  Central app state (spec section 4). One instance, created in `StudienfinderApp`.
//
//  ┌─ CONTRACT FOR FEATURE SCREENS (Profile, Results, …) ──────────────────────────────────────────────┐
//  │ Passing the model                                                                                  │
//  │  • Entry views receive it as a parameter: `ResultsView(model:)`, `ProfileOverviewView(model:)`,     │
//  │    `TrialDetailView(model:nctId:)`. Declare `let model: AppModel` (or `@Bindable var model:        │
//  │    AppModel` if you need bindings such as `$model.selectedTab`).                                   │
//  │  • It is also in the environment: `@Environment(AppModel.self) private var model` works in every   │
//  │    subview, sheets included. `AppLock` is in the environment as well (`@Environment(AppLock.self)`).│
//  │ Navigation                                                                                         │
//  │  • RootView wraps every tab in its own `NavigationStack`. Entry views must NOT create one.         │
//  │  • Push a trial detail with `NavigationLink(value: TrialRoute(nctId: match.nctId)) { … }`.         │
//  │    RootView registers `.navigationDestination(for: TrialRoute.self)` → `TrialDetailView(model:nctId:)`│
//  │    in every tab.                                                                                   │
//  │  • "Angabe ergänzen": call `model.openProfile(focus: missingText)` (a `CriterionResult.missing`     │
//  │    string). It switches to the Profile tab and sets `model.profileFocus`; ProfileOverviewView reads │
//  │    it (e.g. in `.onChange(of: model.profileFocus, initial: true)`) and calls                       │
//  │    `model.consumeProfileFocus()` once it has navigated.                                            │
//  │  • Settings are a sheet owned by RootView (gear button in every tab's toolbar). Open it from       │
//  │    anywhere with `model.isSettingsPresented = true`.                                               │
//  │ Banners and disclaimers                                                                            │
//  │  • RootView shows catalog banners (app_status "degraded", expired data, `notices`) above           │
//  │    ResultsView (via `safeAreaInset`). ResultsView must not repeat them.                            │
//  │  • Mandatory page footer for result/detail pages: `DisclaimerFooter(dataAsOf: model.dataAsOf)`     │
//  │    (DesignSystem/StatusBadge.swift). Fixed texts live in `Wording` (DesignSystem/Wording.swift).   │
//  │  • Status display: never show `MatchStatus.labelDE`. Use `StatusBadge(status:)`,                   │
//  │    `CriterionBadge(met:)` and `ResultSection(status)` – always symbol + text.                      │
//  │ Mutations                                                                                          │
//  │  • Only through the async methods below. They save the encrypted profile and re-run the engine     │
//  │    off the main actor. Read state via `model.state`, `model.profile`, `model.matches`,             │
//  │    `model.sections`, `model.match(for:)`, `model.trial(for:)`.                                     │
//  │  • Replacing the profile (`useExample`, `startOwnProfile`, `importProfile`) discards the current   │
//  │    one: confirm with the user first.                                                               │
//  └────────────────────────────────────────────────────────────────────────────────────────────────────┘
//
//  Privacy: nothing in here writes health data or trial IDs to UserDefaults, logs, activities or
//  scene storage. The profile is persisted only through `ProfileStore` (AES-GCM, key in Keychain).

import Foundation
import Observation
import StudienfinderCore
import Catalog
import ProfileStore

// MARK: - Shared value types

/// Navigation value for a trial detail page (`TrialDetailView(model:nctId:)`).
struct TrialRoute: Hashable, Sendable {
    let nctId: String
}

/// Tabs of the main interface.
enum AppTab: Hashable, Sendable {
    case results
    case profile
    case info
}

/// A FICTIONAL example profile shipped in `Resources/ExampleProfiles`.
struct ExampleProfile: Identifiable, Sendable {
    /// Profile id, e.g. `P1-nsclc-egfr`.
    let id: String
    /// Short German title, e.g. "Lungenkrebs mit EGFR-Mutation".
    let title: String
    /// `description_de` of the profile (starts with "FIKTIV.").
    let summary: String
    /// SF Symbol for lists.
    let systemImage: String
    let profile: Profile
}

/// Result of an encrypted export: temporary file plus the recovery code that must be shown to the user.
struct ProfileExport: Identifiable, Sendable {
    let id = UUID()
    let fileURL: URL
    let data: Data
    let recoveryCode: String
}

/// State of the manual catalog refresh in Settings.
enum CatalogRefreshState: Equatable, Sendable {
    case idle
    case running
    case upToDate
    case updated
    case failed(String)
}

/// Errors raised by `AppModel` itself (package errors are passed through).
enum AppModelError: LocalizedError, Sendable {
    case saveFailed
    case fileUnreadable

    var errorDescription: String? {
        switch self {
        case .saveFailed: Wording.Errors.saveFailed
        case .fileUnreadable: Wording.Errors.importFileUnreadable
        }
    }
}

// MARK: - AppModel

@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable, Sendable {
        /// Catalog and profile are being loaded.
        case loading
        /// No profile yet: show the onboarding flow.
        case onboarding
        /// Main interface (tabs).
        case ready
        /// Emergency shutdown via `app_status.mode == "disabled"`; message from the catalog.
        case disabled(String)
        /// Catalog or profile could not be loaded.
        case failed(String)
    }

    // MARK: State (read-only from outside; mutate through the methods below)

    private(set) var phase: Phase = .loading
    /// Profile + self-assessment answers + chosen place.
    private(set) var state: StoredState?
    private(set) var catalog: CatalogSnapshot?
    /// All matches, ranked with `MatchingEngine.rank`. Suppressed trials are not part of the catalog.
    private(set) var matches: [TrialMatch] = []
    /// Reference date for the engine (today; refreshed when the app becomes active on a new day).
    private(set) var refDate: CalendarDate = .today()
    /// Place from `catalog.places` matching `state.placeName`.
    private(set) var place: Place?
    /// True while the engine is running in the background.
    private(set) var isMatching = false
    /// The three FICTIONAL example profiles (P1 lung/EGFR, P2 breast/HR+, P3 ALS).
    private(set) var examples: [ExampleProfile] = []
    /// True if the stored profile exists but could not be decrypted (offer import or "Alle Daten löschen").
    private(set) var profileUnreadable = false
    private(set) var refreshState: CatalogRefreshState = .idle

    // MARK: UI coordination (read/write)

    var selectedTab: AppTab = .results
    /// Set by `openProfile(focus:)`: the missing piece of information the Profile tab should jump to.
    var profileFocus: String?
    var isSettingsPresented = false
    /// Trial detail to open in the results tab without a tap (UI tests / screenshots); nil after going back.
    var pendingTrialRoute: TrialRoute?
    /// Non-fatal error to show as alert (RootView presents it).
    var alertMessage: String?

    let catalogConfiguration: CatalogConfiguration

    @ObservationIgnored private let catalogStore: CatalogStore
    @ObservationIgnored private let profileStore: ProfileStore
    /// False for UI tests: the real Keychain is never touched.
    @ObservationIgnored private let cleansUpOrphanedKey: Bool
    @ObservationIgnored private var launchScenario: LaunchScenario
    @ObservationIgnored private var saveChain: Task<Bool, Never>?
    @ObservationIgnored private var matchGeneration = 0
    @ObservationIgnored private let exportDirectory: URL
    private var trialIndex: [String: TrialEntry] = [:]
    private var matchIndex: [String: Int] = [:]

    init(
        catalogConfiguration: CatalogConfiguration = .development,
        catalogStore: CatalogStore? = nil,
        profileStore: ProfileStore? = nil,
        cleansUpOrphanedKey: Bool = true,
        launchScenario: LaunchScenario = LaunchScenario()
    ) {
        self.catalogConfiguration = catalogConfiguration
        self.catalogStore = catalogStore ?? CatalogStore(configuration: catalogConfiguration)
        self.profileStore = profileStore ?? ProfileStore()
        self.cleansUpOrphanedKey = cleansUpOrphanedKey
        self.launchScenario = launchScenario
        self.exportDirectory = FileManager.default.temporaryDirectory
            .appending(path: "Export", directoryHint: .isDirectory)
    }

    /// The model for this launch: regular storage, or fresh temporary storage with `-uiTesting` (DEBUG only).
    static func forCurrentLaunch() -> AppModel {
        guard LaunchArgument.isUITesting else { return AppModel() }
        UITestingStorage.reset()
        let configuration = CatalogConfiguration.development
        return AppModel(
            catalogConfiguration: configuration,
            catalogStore: CatalogStore(
                configuration: configuration, cacheDirectory: UITestingStorage.catalogCacheDirectory,
                stateDirectory: UITestingStorage.catalogStateDirectory
            ),
            profileStore: ProfileStore(directory: UITestingStorage.profileDirectory, keyStore: InMemoryKeyStore()),
            cleansUpOrphanedKey: false,
            launchScenario: LaunchArgument.scenario
        )
    }

    // MARK: Derived values

    var profile: Profile? { state?.profile }
    var isExampleProfile: Bool { state?.isExample ?? false }
    var dataAsOf: CalendarDate? { catalog?.dataAsOf }
    /// "Stand: 04.12.2026"
    var dataAsOfText: String { Wording.dataAsOf(dataAsOf) }
    var places: [Place] { catalog?.places ?? [] }
    var suppressedTrials: [SuppressedTrial] { catalog?.suppressed ?? [] }
    /// Only true when a CDN base URL is configured (not yet: start snapshot only).
    var canRefreshCatalog: Bool { catalogConfiguration.baseURL != nil }
    var isCatalogExpired: Bool { catalog?.isExpired ?? false }

    /// Message for `app_status.mode == "degraded"`, otherwise nil.
    var degradedMessage: String? {
        guard let status = catalog?.manifest.appStatus, status.isDegraded else { return nil }
        return status.messageDe.isEmpty ? Wording.App.degradedDefault : status.messageDe
    }

    /// Notices from the manifest that are still valid now.
    var activeNotices: [Notice] {
        catalog?.activeNotices() ?? []
    }

    /// Number of trials missing because a pack of the release could not be loaded (0 = catalog complete).
    var missingTrialCount: Int {
        catalog?.missingTrialCount ?? 0
    }

    /// True if parts of the release (pack, place list, NOTICE) could not be loaded.
    var isCatalogIncomplete: Bool {
        !(catalog?.isComplete ?? true)
    }

    /// Results split into the three visible sections (spec 5.3), each keeping the ranked order.
    var sections: (possible: [TrialMatch], unlikely: [TrialMatch], otherArea: [TrialMatch]) {
        var possible: [TrialMatch] = []
        var unlikely: [TrialMatch] = []
        var otherArea: [TrialMatch] = []
        for match in matches {
            switch ResultSection(match.status) {
            case .possible: possible.append(match)
            case .unlikely: unlikely.append(match)
            case .otherArea: otherArea.append(match)
            }
        }
        return (possible, unlikely, otherArea)
    }

    func match(for nctId: String) -> TrialMatch? {
        matchIndex[nctId].map { matches[$0] }
    }

    func trial(for nctId: String) -> TrialEntry? {
        trialIndex[nctId]
    }

    /// Stored self-assessment answer (Selbstauskunft) for one criterion, nil = not answered.
    func selfAssessment(nctId: String, criterionId: String) -> Bool? {
        state?.selfAssessment[nctId]?[criterionId]
    }

    // MARK: Lifecycle

    /// Loads catalog and profile and sets the phase. Safe to call again (retry).
    func start() async {
        phase = .loading
        profileUnreadable = false
        refDate = .today()
        if examples.isEmpty {
            examples = Self.loadExamples()
        }

        if cleansUpOrphanedKey {
            ProfileStore.cleanUpOrphanedKeyIfFirstLaunch(defaults: .standard, keyStore: KeychainKeyStore())
        }
        if LaunchArgument.isResetRequested {
            try? await profileStore.deleteAll()
        }

        let snapshot: CatalogSnapshot
        do {
            snapshot = try await catalogStore.loadInitial()
        } catch {
            phase = .failed(Self.describe(error))
            return
        }
        setCatalog(snapshot)

        do {
            state = try await profileStore.load()
        } catch ProfileStoreError.corrupt {
            // Only a damaged file (or a lost key) justifies offering "Alle Daten löschen".
            profileUnreadable = true
            phase = .failed(Wording.Errors.profileUnreadable)
            return
        } catch ProfileStoreError.unsupportedVersion {
            phase = .failed(Wording.Errors.profileNewerVersion)
            return
        } catch {
            // Keychain/file errors are usually temporary (e.g. device still locked): retry, never delete.
            phase = .failed(Wording.Errors.profileTemporarilyUnavailable)
            return
        }
        resolvePlace()

        if state != nil { isMatching = true }
        applyPhase()
        if state != nil { await recompute() }
        await applyLaunchScenario()

        if canRefreshCatalog {
            Task { await self.refreshCatalog() }
        }
    }

    /// Call when the scene becomes active: re-runs the engine if the calendar day changed.
    func sceneDidBecomeActive() async {
        let today = CalendarDate.today()
        guard today.iso != refDate.iso else { return }
        refDate = today
        if state != nil { await recompute() }
    }

    // MARK: Onboarding and profile replacement

    /// Spec signature. `useExample == true` uses the first example (lung cancer / EGFR).
    func completeOnboarding(useExample: Bool) async {
        await completeOnboarding(example: useExample ? examples.first : nil)
    }

    /// Finishes the onboarding with an own (empty) profile (`nil`) or a FICTIONAL example.
    func completeOnboarding(example: ExampleProfile?) async {
        let newState = example.map(makeState(for:)) ?? makeEmptyState()
        selectedTab = example == nil ? .profile : .results
        await commit(newState, rematch: true)
        applyPhase()
    }

    /// Replaces the current profile with a FICTIONAL example (confirm with the user first).
    func useExample(_ example: ExampleProfile) async {
        await commit(makeState(for: example), rematch: true)
        selectedTab = .results
    }

    /// Replaces the current profile with an empty own profile (confirm with the user first).
    func startOwnProfile() async {
        await commit(makeEmptyState(), rematch: true)
        selectedTab = .profile
    }

    // MARK: Mutations

    /// Changes the profile, saves it and re-runs the engine.
    func update(_ mutate: (inout Profile) -> Void) async {
        guard var newState = state else { return }
        mutate(&newState.profile)
        await commit(newState, rematch: true)
    }

    /// Sets the place of residence (Ortsliste). Also sets `profile.home` so the engine can compute distances.
    func setPlace(_ place: Place?) async {
        guard var newState = state else { return }
        newState.placeName = place?.name
        newState.profile.home = place.map { Home(city: $0.name, lat: $0.lat, lon: $0.lon) }
        await commit(newState, rematch: true)
    }

    /// Stores (or with `nil` removes) a self-assessment answer. Stays on the device; no re-matching.
    func setSelfAssessment(nctId: String, criterionId: String, answer: Bool?) async {
        guard var newState = state else { return }
        var answers = newState.selfAssessment[nctId] ?? [:]
        answers[criterionId] = answer
        newState.selfAssessment[nctId] = answers.isEmpty ? nil : answers
        await commit(newState, rematch: false)
    }

    /// Switches to the Profile tab and asks it to open the form for `focus` (a `CriterionResult.missing` text).
    func openProfile(focus: String? = nil) {
        profileFocus = focus
        selectedTab = .profile
    }

    /// Clears `profileFocus` after the Profile tab handled it.
    func consumeProfileFocus() {
        profileFocus = nil
    }

    // MARK: Catalog

    /// Loads a newer catalog from the CDN (only if `canRefreshCatalog`).
    func refreshCatalog() async {
        guard canRefreshCatalog, refreshState != .running else { return }
        refreshState = .running
        do {
            if let snapshot = try await catalogStore.refresh() {
                setCatalog(snapshot)
                resolvePlace()
                if phase != .loading, !profileUnreadable { applyPhase() }
                await recompute()
                refreshState = .updated
            } else {
                refreshState = .upToDate
            }
        } catch {
            refreshState = .failed(Self.describe(error))
        }
    }

    // MARK: Delete, export, import

    /// Deletes profile file and key, then returns to the onboarding.
    /// Returns false if deleting failed (the caller shows `Wording.Errors.deleteFailed`).
    @discardableResult
    func deleteAllData() async -> Bool {
        _ = await saveChain?.value
        do {
            try await profileStore.deleteAll()
        } catch {
            return false
        }
        matchGeneration += 1
        state = nil
        place = nil
        setMatches([])
        isMatching = false
        profileFocus = nil
        profileUnreadable = false
        selectedTab = .results
        removeExportFiles()
        if catalog == nil {
            await start()
        } else {
            applyPhase()
        }
        return true
    }

    /// Creates an encrypted export file in the temporary directory. Call `discardExport()` when done.
    func exportProfile() async throws -> ProfileExport {
        _ = await saveChain?.value
        let result = try await profileStore.exportEncrypted()
        removeExportFiles()
        try FileManager.default.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
        let url = exportDirectory.appending(path: "Studienfinder-Sicherung-\(refDate.iso).\(ProfileStore.exportFileExtension)")
        try result.file.write(to: url, options: [.atomic, .completeFileProtection])
        return ProfileExport(fileURL: url, data: result.file, recoveryCode: result.recoveryCode)
    }

    /// Removes temporary export files.
    func discardExport() {
        removeExportFiles()
    }

    /// Decrypts an export file with its recovery code and replaces the current profile.
    /// `ProfileStore.importEncrypted` saves the imported state itself; on error the stored profile is unchanged.
    /// The recovery code may be entered in any case, with or without spaces/hyphens.
    func importProfile(_ data: Data, recoveryCode: String) async throws {
        _ = await saveChain?.value
        let imported = try await profileStore.importEncrypted(data, recoveryCode: recoveryCode)
        state = imported
        profileUnreadable = false
        resolvePlace()
        selectedTab = .results
        applyPhase()
        await recompute()
    }

    // MARK: - Private helpers

    /// Applies `-uiTestingExample/-Tab/-Trial/-Settings` once (DEBUG builds with `-uiTesting` only).
    private func applyLaunchScenario() async {
        let scenario = launchScenario
        launchScenario = LaunchScenario()
        guard scenario != LaunchScenario() else { return }
        if state == nil, phase == .onboarding, let id = scenario.exampleID,
           let example = examples.first(where: { $0.id == id }) {
            await completeOnboarding(example: example)
        }
        guard phase == .ready else { return }
        if let tab = scenario.tab {
            selectedTab = tab
        }
        if let trial = scenario.trial {
            let nctId = trial == "first" ? (sections.possible.first ?? matches.first)?.nctId : trial
            if let nctId, match(for: nctId) != nil {
                selectedTab = .results
                pendingTrialRoute = TrialRoute(nctId: nctId)
            }
        }
        if scenario.showsSettings {
            isSettingsPresented = true
        }
    }

    private func applyPhase() {
        guard let catalog else { return }
        let status = catalog.manifest.appStatus
        if status.isDisabled {
            phase = .disabled(status.messageDe.isEmpty ? Wording.App.disabledDefault : status.messageDe)
        } else {
            phase = state == nil ? .onboarding : .ready
        }
    }

    private func setCatalog(_ snapshot: CatalogSnapshot) {
        catalog = snapshot
        trialIndex = Dictionary(snapshot.trials.map { ($0.nctId, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private func setMatches(_ newMatches: [TrialMatch]) {
        matches = newMatches
        matchIndex = Dictionary(
            newMatches.enumerated().map { ($0.element.nctId, $0.offset) },
            uniquingKeysWith: { first, _ in first }
        )
    }

    private func resolvePlace() {
        guard let name = state?.placeName else {
            place = nil
            return
        }
        place = places.first { $0.name == name }
    }

    /// Updates the in-memory state immediately, saves in order and optionally re-runs the engine.
    private func commit(_ newState: StoredState, rematch: Bool) async {
        var stamped = newState
        stamped.updatedAt = Date()
        state = stamped
        let saved = enqueueSave(stamped)
        if rematch {
            resolvePlace()
            await recompute()
        }
        if await saved.value == false {
            alertMessage = Wording.Errors.saveFailed
        }
    }

    /// Serialises saves so an older state can never overwrite a newer one.
    private func enqueueSave(_ stateToSave: StoredState) -> Task<Bool, Never> {
        let previous = saveChain
        let store = profileStore
        let task = Task<Bool, Never> {
            _ = await previous?.value
            do {
                try await store.save(stateToSave)
                return true
            } catch {
                return false
            }
        }
        saveChain = task
        return task
    }

    /// Runs the matching engine in the background; stale results (superseded by a newer run) are dropped.
    private func recompute() async {
        matchGeneration += 1
        let generation = matchGeneration
        guard let profile = state?.profile, let trials = catalog?.trials else {
            setMatches([])
            isMatching = false
            return
        }
        isMatching = true
        let refDate = self.refDate
        let ranked = await Task.detached(priority: .userInitiated) {
            let all = trials.map {
                MatchingEngine.match(profile: profile, trial: $0, refDate: refDate, downgradeUnreviewed: true)
            }
            return MatchingEngine.rank(all)
        }.value
        guard generation == matchGeneration else { return }
        setMatches(ranked)
        isMatching = false
    }

    private func makeState(for example: ExampleProfile) -> StoredState {
        let placeName = example.profile.home?.city.flatMap { city in
            places.first { $0.name.caseInsensitiveCompare(city) == .orderedSame }?.name
        }
        return StoredState(
            profile: example.profile,
            isExample: true,
            selfAssessment: [:],
            placeName: placeName,
            updatedAt: Date()
        )
    }

    private func makeEmptyState() -> StoredState {
        StoredState(profile: Self.emptyProfile(), isExample: false, selfAssessment: [:], placeName: nil, updatedAt: Date())
    }

    private func removeExportFiles() {
        try? FileManager.default.removeItem(at: exportDirectory)
    }

    // MARK: Static helpers

    /// An empty own profile (nothing confirmed as complete yet).
    static func emptyProfile() -> Profile {
        Profile(id: "eigenes-profil", fictional: false)
    }

    /// Loads the three FICTIONAL example profiles (flat in the bundle).
    static func loadExamples(bundle: Bundle = .main) -> [ExampleProfile] {
        let catalog: [(resource: String, title: String, systemImage: String)] = [
            ("P1-nsclc-egfr", "Lungenkrebs mit EGFR-Mutation", "lungs"),
            ("P2-mamma-hr-pos", "Brustkrebs, hormonrezeptorpositiv", "person.crop.circle"),
            ("P3-als", "ALS (Amyotrophe Lateralsklerose)", "brain.head.profile"),
        ]
        let decoder = StudienfinderJSON.decoder()
        return catalog.compactMap { entry in
            guard
                let url = bundle.url(forResource: entry.resource, withExtension: "json"),
                let data = try? Data(contentsOf: url),
                let profile = try? decoder.decode(Profile.self, from: data)
            else { return nil }
            return ExampleProfile(
                id: profile.id,
                title: entry.title,
                summary: profile.descriptionDe ?? Wording.Onboarding.fictionalMarker,
                systemImage: entry.systemImage,
                profile: profile
            )
        }
    }

    /// German, user-facing description of package errors.
    static func describe(_ error: any Error) -> String {
        if let catalogError = error as? CatalogError {
            switch catalogError {
            case .signatureInvalid:
                return "Der Studienkatalog konnte nicht als echt bestätigt werden (Signatur ungültig)."
            case .hashMismatch:
                return "Eine Datei des Studienkatalogs ist beschädigt."
            case .rollback:
                return "Ein älterer Stand des Studienkatalogs wurde abgelehnt."
            case .expired:
                return "Ein bereits abgelaufener Stand des Studienkatalogs wurde abgelehnt."
            case .unsupportedFormat:
                return "Dieser Studienkatalog passt nicht zu dieser App-Version. Bitte aktualisieren Sie die App."
            case .appTooOld(let required):
                return "Bitte aktualisieren Sie die App (mindestens Version \(required))."
            case .network:
                return "Der Katalog-Server ist gerade nicht erreichbar. Bitte versuchen Sie es später erneut."
            case .corrupt:
                return "Der Studienkatalog ist beschädigt."
            }
        }
        if let storeError = error as? ProfileStoreError {
            switch storeError {
            case .corrupt:
                return Wording.Errors.importCorrupt
            case .wrongRecoveryCode:
                return Wording.Errors.wrongRecoveryCode
            case .unsupportedVersion:
                return Wording.Errors.importUnsupportedVersion
            case .noProfile:
                return Wording.Errors.noProfile
            }
        }
        if let appError = error as? AppModelError, let text = appError.errorDescription {
            return text
        }
        return Wording.Errors.generic
    }
}
