//  LaunchArguments.swift
//  Studienfinder
//
//  Launch arguments for UI tests and screenshot runs. Honoured only in DEBUG builds; release builds ignore them.
//
//  -uiTesting                     Fresh, temporary storage for this launch (profile in a temporary folder with an
//                                 in-memory key, catalog cache and state in temporary folders, volatile flags), app
//                                 lock off.
//                                 Nothing touches the real Keychain, the real profile or the real UserDefaults.
//  -StudienfinderResetData        Deletes the real profile and the app-lock flag before loading.
//  -uiTestingExample <id>         Skips the onboarding with this FICTIONAL example (e.g. P1-nsclc-egfr).
//  -uiTestingTab <tab>            Starts on a tab: results | profile | info.
//  -uiTestingTrial <first|NCT…>   Opens a trial detail in the results tab ("first" = first result).
//  -uiTestingSettings             Opens the Settings sheet.
//
//  Example (screenshots): xcrun simctl launch <device> de.studienfinder.app -uiTesting -uiTestingExample P1-nsclc-egfr

import Foundation

enum LaunchArgument {
    static let uiTesting = "-uiTesting"
    static let resetData = "-StudienfinderResetData"
    static let example = "-uiTestingExample"
    static let tab = "-uiTestingTab"
    static let trial = "-uiTestingTrial"
    static let settings = "-uiTestingSettings"

    /// True when the app runs for a UI test or a screenshot run (temporary storage, no app lock).
    static var isUITesting: Bool { contains(uiTesting) }

    /// True when the real profile and app-lock flag should be deleted before loading.
    static var isResetRequested: Bool { contains(resetData) }

    /// The scenario requested on the command line (empty in release builds).
    static var scenario: LaunchScenario {
        guard isUITesting else { return LaunchScenario() }
        return LaunchScenario(
            exampleID: value(after: example),
            tab: value(after: tab).flatMap(AppTab.init(launchValue:)),
            trial: value(after: trial),
            showsSettings: contains(settings)
        )
    }

    private static func contains(_ argument: String) -> Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains(argument)
        #else
        false
        #endif
    }

    private static func value(after argument: String) -> String? {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: argument), arguments.indices.contains(index + 1) else { return nil }
        let value = arguments[index + 1]
        return value.hasPrefix("-") ? nil : value
        #else
        nil
        #endif
    }
}

/// Start state for UI tests and screenshots, applied by `AppModel.start()` after loading.
struct LaunchScenario: Equatable, Sendable {
    /// FICTIONAL example to start with instead of the onboarding.
    var exampleID: String?
    var tab: AppTab?
    /// "first" or an NCT number.
    var trial: String?
    var showsSettings = false
}

/// Temporary storage locations for `-uiTesting`, emptied on every launch (`reset()`).
enum UITestingStorage {
    static let root: URL = FileManager.default.temporaryDirectory
        .appending(path: "UITesting", directoryHint: .isDirectory)
    static var profileDirectory: URL { root.appending(path: "Profile", directoryHint: .isDirectory) }
    static var catalogCacheDirectory: URL { root.appending(path: "Catalog", directoryHint: .isDirectory) }
    /// Rollback-Schutz des Katalogs (in der echten App unter Application Support, außerhalb des Caches).
    static var catalogStateDirectory: URL { root.appending(path: "CatalogState", directoryHint: .isDirectory) }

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
    init?(launchValue: String) {
        switch launchValue.lowercased() {
        case "results": self = .results
        case "profile": self = .profile
        case "info": self = .info
        default: return nil
        }
    }
}
