//  AppModel.swift
//  Studienfinder
//
//  Central app state (spec section 4). One instance, created in `StudienfinderApp`.
//
//  ┌─ CONTRACT FOR FEATURE SCREENS (Profile, Results, …) ──────────────────────────────────────────────┐
//  │ Passing the model                                                                                  │
//  │  • Entry views receive it as a parameter: `DiscoverView(model:)`, `ProfileOverviewView(model:)`,    │
//  │    `TrialDetailView(model:nctId:)`. Declare `let model: AppModel` (or `@Bindable var model:        │
//  │    AppModel` if you need bindings such as `$model.selectedTab`).                                   │
//  │  • It is also in the environment: `@Environment(AppModel.self) private var model` works in every   │
//  │    subview, sheets included. `AppLock` is in the environment as well (`@Environment(AppLock.self)`).│
//  │ Navigation (shared types in App/SharedTypes.swift: AppTab, TrialRoute, PathRequest, …)            │
//  │  • RootView wraps every tab in its own `NavigationStack`. Entry views must NOT create one.         │
//  │  • Push a trial detail with `NavigationLink(value: TrialRoute(nctId: match.nctId)) { … }`.         │
//  │    RootView registers `.navigationDestination(for: TrialRoute.self)` → `TrialDetailView(model:nctId:)`│
//  │    in every tab.                                                                                   │
//  │  • Questions of "Mein Weg": `model.openPath(.missingLabel(missingText), singleQuestion: true)` (a   │
//  │    `CriterionResult.missing` string), `.question(id)`, `.station(s)` or `.resume`. RootView shows   │
//  │    `PathQuestionSheet` for `model.pathRequest`; ignored for example profiles.                      │
//  │  • Detail editors ("Alle Angaben", station summary): push `ProfileSectionEditor` in the stack.     │
//  │    A missing value from the results opens as question: `openPath(.missingLabel(…))`; without       │
//  │    own question the PathNavigator falls back to `.editor(ProfileSection.forMissingLabel)`.         │
//  │  • Settings are a sheet owned by RootView. Open it from anywhere with                              │
//  │    `model.isSettingsPresented = true`.                                                             │
//  │  • Every profile replacement resets the navigation (question sheet, pushed trial, settings sheet). │
//  │ Banners and disclaimers                                                                            │
//  │  • Catalog banners (app_status "degraded", expired data, `notices`): `CatalogBanners(model:)`      │
//  │    (DesignSystem/Banner.swift), shown by the result screens themselves (Entdecken, Merkliste).     │
//  │  • FICTIONAL marker: `.exampleProfileMarker(model.showsFictionalMarker)` on every screen with      │
//  │    profile or trial content (pushed screens and sheets included).                                  │
//  │  • Mandatory notice on every result and detail page: `MandatoryNoticeBanner(dataAsOf:              │
//  │    model.dataAsOf)` (DesignSystem/Components). `DisclaimerFooter` only on Info and Methodik.       │
//  │    Fixed texts live in `Wording` (DesignSystem/Wording.swift).                                     │
//  │  • Status display: never show `MatchStatus.labelDE`. Use `StatusChip(section:)`,                   │
//  │    `CriterionBadge(met:)` and `ResultSection(status)` – always symbol + text.                      │
//  │ Mutations                                                                                          │
//  │  • Only through the async methods below. They save the encrypted profile and re-run the engine     │
//  │    off the main actor. Read state via `model.state`, `model.profile`, `model.matches`,             │
//  │    `model.sections`, `model.match(for:)`, `model.trial(for:)`.                                     │
//  │  • Replacing the profile (`useExample`, `startOwnProfile`, `importProfile`) discards the current   │
//  │    one, including saved list, notes and question progress: confirm with the user first.            │
//  │  • Saved list (`toggleSaved`), notes (`setSelfAssessmentNote`) and question progress               │
//  │    (`recordAnswer`, `pauseQuestionFlow`) live encrypted in the same `StoredState` as the profile.  │
//  └────────────────────────────────────────────────────────────────────────────────────────────────────┘
//
//  Privacy: nothing in here writes health data or trial IDs to UserDefaults, logs, activities or
//  scene storage. The profile is persisted only through `ProfileStore` (AES-GCM, key in Keychain).
//  The only log entries are technical catalog errors (diagnostic log, no profile data).

import Foundation
import Observation
import os
import StudienfinderCore
import Catalog
import ProfileStore

// MARK: - Value types (navigation types: App/SharedTypes.swift)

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
    /// Short name of the fictional person, e.g. "Frau A.".
    let personName: String
    /// Short disease name for the person line, e.g. "Lungenkrebs".
    let diseaseShort: String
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
    /// True while `phase` is `.failed` because the catalog could not be loaded (start, or the test state `failed`).
    /// The stored profile is untouched then; AppStatusView says so. Never true for profile errors.
    private(set) var isCatalogFailure = false

    // MARK: UI coordination (read/write)

    var selectedTab: AppTab = .discover
    var isSettingsPresented = false
    /// Question sheet of "Mein Weg" (RootView: `.sheet(item:)`, which sets it back to nil when closing).
    /// Set through `openPath(_:singleQuestion:)`.
    var pathRequest: PathRequest?
    /// Trial to open in the tab Entdecken without a tap (UI tests / screenshots); nil after going back.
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
    /// Simulated catalog state (`-uiTestingCatalogState`, DEBUG); nil in release builds.
    @ObservationIgnored private let catalogTestState: CatalogTestState?
    /// Clock for the expiry of the catalog (`isCatalogExpired`). Always the real time in the app; module tests set it.
    @ObservationIgnored private let now: @Sendable () -> Date
    /// Diagnostic log for the technical reason of catalog errors (the UI shows plain texts only).
    private static let catalogLog = Logger(subsystem: "Studienfinder", category: "Katalog")
    private var trialIndex: [String: TrialEntry] = [:]
    private var matchIndex: [String: Int] = [:]
    /// True after `-uiTestingOwnFixture` loaded a FICTIONAL example as own profile; reset by every profile change.
    private var fixtureProfileLoaded = false

    #if DEBUG
    /// Number of encrypted save operations started (`commit`), for the module tests.
    @ObservationIgnored private(set) var testingSaveCount = 0
    /// Number of engine runs (`recompute`), for the module tests.
    @ObservationIgnored private(set) var testingMatchRunCount = 0
    #endif

    init(
        catalogConfiguration: CatalogConfiguration = .development,
        catalogStore: CatalogStore? = nil,
        profileStore: ProfileStore? = nil,
        cleansUpOrphanedKey: Bool = true,
        launchScenario: LaunchScenario = LaunchScenario(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.catalogConfiguration = catalogConfiguration
        self.catalogStore = catalogStore ?? CatalogStore(configuration: catalogConfiguration)
        self.profileStore = profileStore ?? ProfileStore()
        self.cleansUpOrphanedKey = cleansUpOrphanedKey
        self.launchScenario = launchScenario
        self.catalogTestState = launchScenario.catalogState
        self.now = now
        self.exportDirectory = FileManager.default.temporaryDirectory
            .appending(path: "Export", directoryHint: .isDirectory)
    }

    /// The model for this launch: regular storage, or fresh temporary storage with `-uiTesting` or while the app
    /// only hosts the unit tests (DEBUG only; the host does not call `start()`, the tests build their own models).
    static func forCurrentLaunch() -> AppModel {
        #if DEBUG
        if LaunchArgument.isUITesting {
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
        if LaunchArgument.isUnitTestHost {
            try? FileManager.default.removeItem(at: UITestingStorage.unitTestHostDirectory)
            return makeForTesting(directory: UITestingStorage.unitTestHostDirectory)
        }
        #endif
        return AppModel()
    }

    #if DEBUG
    /// Model for module tests: catalog cache, catalog state and profile in subfolders of `directory`, key in memory.
    /// The real Keychain and the real profile stay untouched. Call `start()` to load catalog and examples.
    /// - Parameter now: clock for the expiry of the catalog, so that no test depends on the day it runs.
    static func makeForTesting(
        directory: URL,
        launchScenario: LaunchScenario = LaunchScenario(),
        now: @escaping @Sendable () -> Date = { Date() }
    ) -> AppModel {
        let configuration = CatalogConfiguration.development
        return AppModel(
            catalogConfiguration: configuration,
            catalogStore: CatalogStore(
                configuration: configuration,
                cacheDirectory: directory.appending(path: "Catalog", directoryHint: .isDirectory),
                stateDirectory: directory.appending(path: "CatalogState", directoryHint: .isDirectory)
            ),
            profileStore: ProfileStore(
                directory: directory.appending(path: "Profile", directoryHint: .isDirectory),
                keyStore: InMemoryKeyStore()
            ),
            cleansUpOrphanedKey: false,
            launchScenario: launchScenario,
            now: now
        )
    }

    /// Waits for pending saves and reads the stored state back from the encrypted file (module tests).
    func storedStateForTesting() async throws -> StoredState? {
        _ = await saveChain?.value
        return try await profileStore.load()
    }
    #endif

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
    var isCatalogExpired: Bool {
        if catalogTestState == .expired { return true }
        return catalog?.isExpired(at: now()) ?? false
    }

    /// Message for `app_status.mode == "degraded"`, otherwise nil.
    var degradedMessage: String? {
        if catalogTestState == .degraded { return Wording.App.degradedDefault }
        guard let status = catalog?.manifest.appStatus, status.isDegraded else { return nil }
        return status.messageDe.isEmpty ? Wording.App.degradedDefault : status.messageDe
    }

    /// Notices from the manifest that are still valid now.
    var activeNotices: [Notice] {
        catalog?.activeNotices() ?? []
    }

    /// Number of trials missing because a pack of the release could not be loaded (0 = catalog complete).
    var missingTrialCount: Int {
        if catalogTestState == .incomplete { return Self.testMissingTrialCount }
        return catalog?.missingTrialCount ?? 0
    }

    /// True if parts of the release (pack, place list, NOTICE) could not be loaded.
    var isCatalogIncomplete: Bool {
        if catalogTestState == .incomplete { return true }
        return !(catalog?.isComplete ?? true)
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

    /// Note to a self-assessment question: yes/no from `selfAssessment`, "Weiß nicht" from `selfAssessmentUnknown`.
    func selfAssessmentNote(nctId: String, criterionId: String) -> SelfAssessmentNote? {
        guard let state else { return nil }
        if let answer = state.selfAssessment[nctId]?[criterionId] {
            return answer ? .yes : .no
        }
        return state.selfAssessmentUnknown[nctId]?.contains(criterionId) == true ? .unknown : nil
    }

    /// Progress of the question flow on "Mein Weg".
    var questionFlow: QuestionFlowState { state?.questionFlow ?? QuestionFlowState() }

    /// Saved list: NCT numbers, most recently saved first.
    var savedTrialIDs: [String] { state?.savedTrialIDs ?? [] }

    /// Saved list with catalog entry and match (both nil when the trial left the catalog).
    var savedItems: [SavedTrialItem] {
        savedTrialIDs.map { SavedTrialItem(nctId: $0, trial: trialIndex[$0], match: match(for: $0)) }
    }

    func isSaved(_ nctId: String) -> Bool {
        savedTrialIDs.contains(nctId)
    }

    /// The FICTIONAL example currently shown, found by profile id (survives changed example files); nil for an own profile.
    var currentExample: ExampleProfile? {
        guard let state, state.isExample else { return nil }
        return examples.first { $0.id == state.profile.id }
    }

    /// "Frau A." while an example is shown.
    var exampleShortName: String? { currentExample?.personName }

    /// "Frau A., 61, Lungenkrebs" while an example is shown (age from `birthDate` at `refDate`).
    var examplePersonLine: String? {
        guard let example = currentExample else { return nil }
        return Self.personLine(
            name: example.personName, birthDate: state?.profile.birthDate, disease: example.diseaseShort, on: refDate
        )
    }

    /// DEBUG: the own profile was loaded from a FICTIONAL example with `-uiTestingOwnFixture`. Release: always false.
    var isFixtureProfile: Bool {
        #if DEBUG
        fixtureProfileLoaded
        #else
        false
        #endif
    }

    /// Parameter for `.exampleProfileMarker(_:)` on every screen with profile or trial content.
    var showsFictionalMarker: Bool { isExampleProfile || isFixtureProfile }

    /// True if the profile has a primary disease that is not refuted. Shared predicate for the start tab,
    /// the empty state of Entdecken and the progress of "Mein Weg".
    var hasPrimaryDisease: Bool { profile.map(Self.hasPrimaryDisease) ?? false }

    nonisolated static func hasPrimaryDisease(_ profile: Profile) -> Bool {
        profile.conditions.contains { $0.primary == true && $0.verification != "refuted" }
    }

    // MARK: Lifecycle

    /// Loads catalog and profile and sets the phase. Safe to call again (retry).
    func start() async {
        phase = .loading
        profileUnreadable = false
        isCatalogFailure = false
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
            Self.catalogLog.error("Katalog beim Start nicht geladen: \(String(describing: error), privacy: .public)")
            isCatalogFailure = true
            phase = .failed(Self.describe(error, context: .start))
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
        if phase == .ready { selectedTab = startTab }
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
    /// An own profile starts on "Mein Weg" (the question flow does not start by itself), an example on "Entdecken".
    func completeOnboarding(example: ExampleProfile?) async {
        let newState = example.map(makeState(for:)) ?? makeEmptyState()
        resetNavigation()
        fixtureProfileLoaded = false
        selectedTab = example == nil ? .path : .discover
        await commit(newState, rematch: true)
        applyPhase()
    }

    /// Replaces the current profile with a FICTIONAL example (confirm with the user first).
    /// Discards saved list, notes and progress; closes open sheets (also the Settings sheet).
    func useExample(_ example: ExampleProfile) async {
        resetNavigation()
        fixtureProfileLoaded = false
        selectedTab = .discover
        await commit(makeState(for: example), rematch: true)
    }

    /// Replaces the current profile with an empty own profile (confirm with the user first).
    /// Discards saved list, notes and progress; closes open sheets (also the Settings sheet).
    func startOwnProfile() async {
        resetNavigation()
        fixtureProfileLoaded = false
        selectedTab = .path
        await commit(makeEmptyState(), rematch: true)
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
    /// Wrapper around `setSelfAssessmentNote`: true → yes, false → no, nil → no note.
    func setSelfAssessment(nctId: String, criterionId: String, answer: Bool?) async {
        await setSelfAssessmentNote(nctId: nctId, criterionId: criterionId, note: answer.map { $0 ? .yes : .no })
    }

    /// Stores a note to a self-assessment question (also for example profiles; discarded on a profile change).
    /// Only a note: it never changes the evaluation (no re-matching).
    func setSelfAssessmentNote(nctId: String, criterionId: String, note: SelfAssessmentNote?) async {
        guard var newState = state else { return }
        var answers = newState.selfAssessment[nctId] ?? [:]
        var unknown = newState.selfAssessmentUnknown[nctId] ?? []
        switch note {
        case .yes, .no:
            answers[criterionId] = note == .yes
            unknown.removeAll { $0 == criterionId }
        case .unknown:
            answers[criterionId] = nil
            if !unknown.contains(criterionId) { unknown = (unknown + [criterionId]).sorted() }
        case nil:
            answers[criterionId] = nil
            unknown.removeAll { $0 == criterionId }
        }
        newState.selfAssessment[nctId] = answers.isEmpty ? nil : answers
        newState.selfAssessmentUnknown[nctId] = unknown.isEmpty ? nil : unknown
        guard newState != state else { return }
        await commit(newState, rematch: false)
    }

    // MARK: Question flow ("Mein Weg")

    /// Opens the question sheet. Ignored for example profiles (and without profile); does not switch tabs.
    func openPath(_ target: PathRequest.Target, singleQuestion: Bool = false) {
        guard state != nil, !isExampleProfile else { return }
        pathRequest = PathRequest(target: target, singleQuestion: singleQuestion)
    }

    /// One "Weiter": profile change, answered question and resume point in ONE encrypted save.
    /// Re-runs the engine only if the profile changed. Does nothing without profile or for an example profile.
    /// - Parameters:
    ///   - gateAnswer: answer to a gate question ("yes" | "no" | "unknown"), stored in `gateAnswers`.
    ///   - invalidating: question ids removed from `answeredQuestionIDs` and `gateAnswers` before `questionID` is
    ///     marked (change of disease).
    func recordAnswer(
        questionID: String,
        gateAnswer: String? = nil,
        resumeAt nextQuestionID: String?,
        invalidating: Set<String> = [],
        mutate: ((inout Profile) -> Void)? = nil
    ) async {
        guard var newState = state, !newState.isExample else { return }
        let before = newState.profile
        mutate?(&newState.profile)
        newState.questionFlow = Self.advancedFlow(
            newState.questionFlow, questionID: questionID, gateAnswer: gateAnswer,
            resumeAt: nextQuestionID, invalidating: invalidating
        )
        await commit(newState, rematch: newState.profile != before)
    }

    /// Like `recordAnswer`, for the place of residence: sets `placeName` and `profile.home` like `setPlace`.
    /// Re-runs the engine only if the place changed.
    func recordPlaceAnswer(_ place: Place?, questionID: String, resumeAt nextQuestionID: String?) async {
        guard var newState = state, !newState.isExample else { return }
        let before = (newState.placeName, newState.profile)
        newState.placeName = place?.name
        newState.profile.home = place.map { Home(city: $0.name, lat: $0.lat, lon: $0.lon) }
        newState.questionFlow = Self.advancedFlow(
            newState.questionFlow, questionID: questionID, gateAnswer: nil, resumeAt: nextQuestionID, invalidating: []
        )
        let placeChanged = newState.placeName != before.0 || newState.profile != before.1
        await commit(newState, rematch: placeChanged)
    }

    /// "Später weiter" and swiping the sheet away: stores only the resume point (no re-matching).
    func pauseQuestionFlow(resumeAt questionID: String?) async {
        guard var newState = state, !newState.isExample else { return }
        newState.questionFlow.resumeQuestionID = questionID
        guard newState != state else { return }
        await commit(newState, rematch: false)
    }

    // MARK: Saved list

    /// Saves a trial (in front) or removes it. Allowed for example profiles too (discarded on a profile change).
    func toggleSaved(_ nctId: String) async {
        guard var newState = state else { return }
        if newState.savedTrialIDs.contains(nctId) {
            newState.savedTrialIDs.removeAll { $0 == nctId }
        } else {
            newState.savedTrialIDs.insert(nctId, at: 0)
        }
        await commit(newState, rematch: false)
    }

    /// Removes a trial from the saved list (also one that left the catalog).
    func removeSaved(_ nctId: String) async {
        guard var newState = state, newState.savedTrialIDs.contains(nctId) else { return }
        newState.savedTrialIDs.removeAll { $0 == nctId }
        await commit(newState, rematch: false)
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
            Self.catalogLog.error("Katalog-Aktualisierung abgelehnt: \(String(describing: error), privacy: .public)")
            refreshState = .failed(Self.describe(error, context: .refresh))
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
        profileUnreadable = false
        fixtureProfileLoaded = false
        resetNavigation()
        selectedTab = .path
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
        fixtureProfileLoaded = false
        // The Settings sheet stays open for the success message (closed by Settings itself).
        pathRequest = nil
        pendingTrialRoute = nil
        resolvePlace()
        selectedTab = .path
        applyPhase()
        await recompute()
    }

    // MARK: - Private helpers

    /// Applies the profile-related launch arguments once (DEBUG builds with `-uiTesting` only, Bauplan 4.8):
    /// own fixture or example, saved list, tab, trial, question and Settings. The display arguments (appearance,
    /// gallery, lock screen, onboarding page) are read from `LaunchArgument` by the views.
    private func applyLaunchScenario() async {
        let scenario = launchScenario
        launchScenario = LaunchScenario()
        guard scenario != LaunchScenario() else { return }
        let isForcedPhase = forcedTestPhase != nil
        if state == nil, phase == .onboarding || isForcedPhase {
            if let id = scenario.ownFixtureID, let example = examples.first(where: { $0.id == id }) {
                await loadOwnFixture(example)
            } else if let id = scenario.exampleID, let example = examples.first(where: { $0.id == id }) {
                await completeOnboarding(example: example)
            }
        }
        if state != nil, !scenario.savedIDs.isEmpty {
            await setSavedTrialIDs(scenario.savedIDs)
        }
        guard phase == .ready else {
            // Disabled/failed screens have no tabs; the Settings sheet hangs at the root and stays reachable.
            if isForcedPhase, scenario.showsSettings { isSettingsPresented = true }
            return
        }
        if let tab = scenario.tab {
            selectedTab = tab
        }
        if let trial = scenario.trial {
            let nctId = trial == "first" ? (sections.possible.first ?? matches.first)?.nctId : trial
            if let nctId, match(for: nctId) != nil {
                selectedTab = .discover
                pendingTrialRoute = TrialRoute(nctId: nctId)
            }
        }
        if let questionID = scenario.questionID {
            openPath(.question(questionID))
        }
        if scenario.showsSettings {
            isSettingsPresented = true
        }
    }

    /// `-uiTestingOwnFixture`: the FICTIONAL example's data as OWN profile (`isExample == false`), marked as fixture.
    private func loadOwnFixture(_ example: ExampleProfile) async {
        var fixture = makeState(for: example)
        fixture.isExample = false
        resetNavigation()
        fixtureProfileLoaded = true
        selectedTab = Self.hasPrimaryDisease(fixture.profile) ? .discover : .path
        await commit(fixture, rematch: true)
        applyPhase()
    }

    /// `-uiTestingSaved`: replaces the saved list (order as given, without duplicates).
    private func setSavedTrialIDs(_ ids: [String]) async {
        guard var newState = state else { return }
        var seen = Set<String>()
        newState.savedTrialIDs = ids.filter { seen.insert($0).inserted }
        await commit(newState, rematch: false)
    }

    /// Start tab after loading (Bauplan 4.3): example → Entdecken; own profile without primary disease → Mein Weg;
    /// otherwise Entdecken. Launch arguments override it.
    private var startTab: AppTab {
        if isExampleProfile { return .discover }
        return hasPrimaryDisease ? .discover : .path
    }

    /// Closes the question sheet, a pushed trial from a launch argument and the Settings sheet, so nothing of the
    /// previous profile stays on screen. Called on every profile change.
    private func resetNavigation() {
        pathRequest = nil
        pendingTrialRoute = nil
        isSettingsPresented = false
    }

    /// Flow state after one answer: first `invalidating`, then mark `questionID`, gate answer, resume point.
    private static func advancedFlow(
        _ flow: QuestionFlowState,
        questionID: String,
        gateAnswer: String?,
        resumeAt nextQuestionID: String?,
        invalidating: Set<String>
    ) -> QuestionFlowState {
        var flow = flow
        if !invalidating.isEmpty {
            flow.answeredQuestionIDs.removeAll { invalidating.contains($0) }
            flow.gateAnswers = flow.gateAnswers.filter { !invalidating.contains($0.key) }
        }
        flow.markAnswered(questionID)
        if let gateAnswer {
            flow.gateAnswers[questionID] = gateAnswer
        }
        flow.resumeQuestionID = nextQuestionID
        return flow
    }

    /// Phase forced by `-uiTestingCatalogState disabled|failed` (fixed texts), otherwise nil.
    private var forcedTestPhase: Phase? {
        switch catalogTestState {
        case .disabled: .disabled(Wording.App.disabledDefault)
        case .failed: .failed(Self.describe(CatalogError.corrupt("Testzustand"), context: .start))
        case .expired, .incomplete, .degraded, nil: nil
        }
    }

    private func applyPhase() {
        guard let catalog else { return }
        let status = catalog.manifest.appStatus
        if let forced = forcedTestPhase {
            if case .failed = forced { isCatalogFailure = true }
            phase = forced
        } else if status.isDisabled {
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
        #if DEBUG
        testingSaveCount += 1
        #endif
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
        #if DEBUG
        testingMatchRunCount += 1
        #endif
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
        // Fixed table: title, symbol and the person line ("Frau A., 61, Lungenkrebs") of each FICTIONAL person.
        let catalog: [(resource: String, title: String, systemImage: String, personName: String, diseaseShort: String)] = [
            ("P1-nsclc-egfr", "Lungenkrebs mit EGFR-Mutation", "lungs", "Frau A.", "Lungenkrebs"),
            ("P2-mamma-hr-pos", "Brustkrebs, hormonrezeptorpositiv", "person.crop.circle", "Frau B.", "Brustkrebs"),
            ("P3-als", "ALS (Amyotrophe Lateralsklerose)", "brain.head.profile", "Herr C.", "ALS"),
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
                personName: entry.personName,
                diseaseShort: entry.diseaseShort,
                profile: profile
            )
        }
    }

    /// "Frau A., 61, Lungenkrebs"; without a full birth date (YYYY-MM-DD) the age is left out.
    static func personLine(name: String, birthDate: String?, disease: String, on date: CalendarDate) -> String {
        var parts = [name]
        if let age = age(birthDate: birthDate, on: date) { parts.append(String(age)) }
        parts.append(disease)
        return parts.joined(separator: ", ")
    }

    /// Age in completed years at `date`; nil without a full birth date or for a birth date after `date`.
    static func age(birthDate: String?, on date: CalendarDate) -> Int? {
        guard let birthDate, let birth = CalendarDate(iso: birthDate), birth <= date else { return nil }
        var years = date.year - birth.year
        if (date.month, date.day) < (birth.month, birth.day) { years -= 1 }
        return years
    }

    /// Missing trials reported by `-uiTestingCatalogState incomplete`.
    static let testMissingTrialCount = 3

    /// Where a catalog error happened: loading at start (error page) or the refresh in Settings.
    enum CatalogErrorContext: Sendable {
        case start
        case refresh
    }

    /// German, user-facing description of package errors, without technical terms (the technical reason goes to the
    /// diagnostic log). Catalog errors depend on `context`: at start the next step (update the app; the error page
    /// adds that the profile is untouched), on refresh that the current catalog stays in use. Never suggests
    /// reinstalling: that deletes the local profile without a backup.
    static func describe(_ error: any Error, context: CatalogErrorContext = .refresh) -> String {
        if let catalogError = error as? CatalogError {
            return describe(catalogError, context: context)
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

    /// The cases stay separate (support, diagnostic log); the texts are plain.
    private static func describe(_ error: CatalogError, context: CatalogErrorContext) -> String {
        typealias Texts = Wording.CatalogErrors
        switch context {
        case .start:
            switch error {
            case .signatureInvalid: return Texts.notSafeAtStart
            case .hashMismatch: return Texts.notSafeAtStart
            case .corrupt: return Texts.notSafeAtStart
            case .rollback: return Texts.notSafeAtStart
            case .expired: return Texts.notSafeAtStart
            case .unsupportedFormat: return Texts.unsupportedAtStart
            case .appTooOld(let required): return Texts.appTooOldAtStart(required: required)
            case .network: return Texts.unreachableAtStart
            }
        case .refresh:
            switch error {
            case .signatureInvalid: return Texts.notTaken
            case .rollback: return Texts.notTaken
            case .expired: return Texts.notTaken
            case .hashMismatch: return Texts.notTaken
            case .corrupt: return Texts.notTaken
            case .unsupportedFormat: return Texts.needsNewerApp
            case .appTooOld(let required): return Texts.appTooOldOnRefresh(required: required)
            case .network: return Texts.unreachableOnRefresh
            }
        }
    }
}
