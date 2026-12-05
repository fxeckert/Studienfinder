//  LaunchArguments.swift
//  Studienfinder
//
//  Launch arguments for UI tests and screenshot runs (Bauplan 4.8). Honoured only in DEBUG builds and only together
//  with -uiTesting; release builds ignore them.
//
//  -uiTesting                       Fresh, temporary storage for this launch (profile in a temporary folder with an
//                                   in-memory key, catalog cache and state in temporary folders, volatile flags), app
//                                   lock off. Nothing touches the real Keychain, the real profile or the real
//                                   UserDefaults.
//  -StudienfinderResetData          Deletes the real profile and the app-lock flag before loading.
//  -uiTestingExample <id>           Skips the onboarding with this FICTIONAL example (e.g. P1-nsclc-egfr).
//  -uiTestingOwnFixture <id>        Loads the data of this FICTIONAL example as an OWN profile (isExample = false) for
//                                   the own-profile screens; every screen keeps the FICTIONAL marker ("Testdaten").
//  -uiTestingTab <tab>              Start tab: weg | entdecken | merkliste | info (old values: results → entdecken,
//                                   profile → weg).
//  -uiTestingTrial <first|NCT…>     Opens a trial in the tab Entdecken ("first" = first possibly matching trial).
//                                   Screenshots always use a fixed NCT number (NCT06667076).
//  -uiTestingSaved <NCT,NCT,…>      Pre-fills the saved list in the given order.
//  -uiTestingQuestion <question-id> Opens the question sheet with `.question(id)` after the start (own profile only).
//  -uiTestingOnboardingPage <1|2|3> First onboarding page shown (screenshots).
//  -uiTestingAppearance <light|dark> Colour scheme at the root (screenshots).
//  -uiTestingCatalogState <state>   Simulated catalog state: expired | incomplete | degraded | disabled | failed.
//  -uiTestingGallery                Shows the illustration gallery instead of the app.
//  -uiTestingLocked                 Shows the lock screen in the shield window without enabling the app lock.
//  -uiTestingSettings               Opens the Settings sheet.
//
//  Example (screenshots): xcrun simctl launch <device> de.studienfinder.app -uiTesting -uiTestingExample P1-nsclc-egfr
//
//  New identifiers must never contain the word the store check looks for (key of the test catalog configuration).

import Foundation
import SwiftUI

enum LaunchArgument {
    static let uiTesting = "-uiTesting"
    static let resetData = "-StudienfinderResetData"
    static let example = "-uiTestingExample"
    static let ownFixture = "-uiTestingOwnFixture"
    static let tab = "-uiTestingTab"
    static let trial = "-uiTestingTrial"
    static let saved = "-uiTestingSaved"
    static let question = "-uiTestingQuestion"
    static let onboardingPageArgument = "-uiTestingOnboardingPage"
    static let appearanceArgument = "-uiTestingAppearance"
    static let catalogState = "-uiTestingCatalogState"
    static let gallery = "-uiTestingGallery"
    static let locked = "-uiTestingLocked"
    static let settings = "-uiTestingSettings"

    /// True when the app runs for a UI test or a screenshot run (temporary storage, no app lock).
    static var isUITesting: Bool { contains(uiTesting) }

    /// True when the real profile and app-lock flag should be deleted before loading.
    static var isResetRequested: Bool { contains(resetData) }

    /// True when the app only hosts the unit-test bundle `StudienfinderTests` (DEBUG): temporary storage, no `start()`.
    /// A UI-test launch (`-uiTesting`) never counts as unit-test host.
    static var isUnitTestHost: Bool {
        #if DEBUG
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil && !isUITesting
        #else
        false
        #endif
    }

    /// The scenario requested on the command line (empty in release builds and without -uiTesting).
    static var scenario: LaunchScenario { current }

    /// First onboarding page (1–3) for screenshots, read by the onboarding; nil = page 1.
    static var onboardingPage: Int? { current.onboardingPage }

    /// Colour scheme forced at the root (RootView), nil = system setting.
    static var appearance: ColorScheme? { current.appearance }

    /// True: RootView shows the illustration gallery instead of the app.
    static var showsGallery: Bool { current.showsGallery }

    /// True: the shield window shows the lock screen without enabling the app lock.
    static var showsLockScreen: Bool { current.showsLockScreen }

    /// Parsed once per launch.
    private static let current: LaunchScenario = {
        #if DEBUG
        parse(ProcessInfo.processInfo.arguments)
        #else
        LaunchScenario()
        #endif
    }()

    /// Parses launch arguments into a scenario. Without `-uiTesting` (and in release builds) the scenario is empty.
    /// Unknown values are ignored; a value starting with "-" counts as missing.
    static func parse(_ arguments: [String]) -> LaunchScenario {
        #if DEBUG
        guard arguments.contains(uiTesting) else { return LaunchScenario() }
        func value(after argument: String) -> String? {
            guard let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) else { return nil }
            let value = arguments[index + 1].trimmingCharacters(in: .whitespaces)
            return value.isEmpty || value.hasPrefix("-") ? nil : value
        }
        return LaunchScenario(
            exampleID: value(after: example),
            tab: value(after: tab).flatMap(AppTab.init(launchValue:)),
            trial: value(after: trial),
            showsSettings: arguments.contains(settings),
            savedIDs: value(after: saved).map(Self.nctList) ?? [],
            questionID: value(after: question),
            ownFixtureID: value(after: ownFixture),
            onboardingPage: value(after: onboardingPageArgument).flatMap(Int.init).flatMap { (1...3).contains($0) ? $0 : nil },
            appearance: value(after: appearanceArgument).flatMap(Self.colorScheme(launchValue:)),
            catalogState: value(after: catalogState).flatMap(CatalogTestState.init(launchValue:)),
            showsGallery: arguments.contains(gallery),
            showsLockScreen: arguments.contains(locked)
        )
        #else
        LaunchScenario()
        #endif
    }

    /// "NCT1,NCT2, NCT1" → ["NCT1", "NCT2"]: trimmed, without empty entries and duplicates, order kept.
    static func nctList(_ value: String) -> [String] {
        var seen = Set<String>()
        return value.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    static func colorScheme(launchValue: String) -> ColorScheme? {
        switch launchValue.lowercased() {
        case "light": .light
        case "dark": .dark
        default: nil
        }
    }

    private static func contains(_ argument: String) -> Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains(argument)
        #else
        false
        #endif
    }
}

/// Start state for UI tests and screenshots. `AppModel` applies the profile-related fields once after loading;
/// RootView, the shield window and the onboarding read the display fields through `LaunchArgument`.
struct LaunchScenario: Equatable, Sendable {
    /// FICTIONAL example to start with instead of the onboarding.
    var exampleID: String?
    var tab: AppTab?
    /// "first" or an NCT number.
    var trial: String?
    var showsSettings = false
    /// Saved list to pre-fill, in this order.
    var savedIDs: [String] = []
    /// Question to open after the start (`PathRequest.Target.question`).
    var questionID: String?
    /// FICTIONAL example loaded as own profile (`AppModel.isFixtureProfile`).
    var ownFixtureID: String?
    /// First onboarding page (1–3).
    var onboardingPage: Int?
    var appearance: ColorScheme?
    /// Simulated catalog state (banners, disabled/failed screen).
    var catalogState: CatalogTestState?
    var showsGallery = false
    var showsLockScreen = false
}

/// Catalog states that `-uiTestingCatalogState` simulates for screenshots and the audit of error states (12.3).
/// `AppModel` overrides the derived values read by `CatalogBanners` and `AppStatusView` with fixed texts.
enum CatalogTestState: String, CaseIterable, Sendable {
    case expired
    case incomplete
    case degraded
    case disabled
    case failed

    init?(launchValue: String) {
        self.init(rawValue: launchValue.lowercased())
    }
}

/// Temporary storage locations for `-uiTesting`, emptied on every launch (`reset()`).
enum UITestingStorage {
    static let root: URL = FileManager.default.temporaryDirectory
        .appending(path: "UITesting", directoryHint: .isDirectory)
    static var profileDirectory: URL { root.appending(path: "Profile", directoryHint: .isDirectory) }
    static var catalogCacheDirectory: URL { root.appending(path: "Catalog", directoryHint: .isDirectory) }
    /// Rollback-Schutz des Katalogs (in der echten App unter Application Support, außerhalb des Caches).
    static var catalogStateDirectory: URL { root.appending(path: "CatalogState", directoryHint: .isDirectory) }
    /// Storage of the app while it only hosts the unit tests (the tests build their own models).
    static var unitTestHostDirectory: URL {
        FileManager.default.temporaryDirectory.appending(path: "UnitTestHost", directoryHint: .isDirectory)
    }

    /// Removes everything a previous UI-test launch stored.
    static func reset() {
        try? FileManager.default.removeItem(at: root)
    }

    /// Flags (app lock) live in a separate suite that is cleared on every launch.
    static func makeDefaults() -> UserDefaults {
        let suiteName = "de.studienfinder.app.uitesting"
        let defaults = UserDefaults(suiteName: suiteName) ?? .standard
        defaults.removePersistentDomain(forName: suiteName)
        return defaults
    }
}

extension AppTab {
    /// Value of `-uiTestingTab`: weg | entdecken | merkliste | info; old values results → entdecken, profile → weg.
    init?(launchValue: String) {
        switch launchValue.lowercased() {
        case "weg", "profile": self = .path
        case "entdecken", "results": self = .discover
        case "merkliste": self = .saved
        case "info": self = .info
        default: return nil
        }
    }
}
