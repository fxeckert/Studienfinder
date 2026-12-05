//  StudienfinderApp.swift
//  Studienfinder
//
//  Entry point. Creates the single `AppModel` and `AppLock`, injects both into the environment and installs
//  the privacy shield. Third-party keyboards are blocked (spec section 6).
//
//  Unit tests (`StudienfinderTests`) run inside this app as host. In that case (DEBUG only) the model uses temporary
//  storage with an in-memory key and `start()` is skipped; the tests build their own models (`AppModel.makeForTesting`).

import SwiftUI
import UIKit

@main
struct StudienfinderApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.forCurrentLaunch()
    @State private var appLock = LaunchArgument.isUITesting || LaunchArgument.isUnitTestHost
        ? AppLock(defaults: UITestingStorage.makeDefaults())
        : AppLock()

    var body: some Scene {
        WindowGroup {
            RootView(model: model)
                .environment(model)
                .environment(appLock)
                .privacyShield(appLock: appLock)
                .task {
                    guard !LaunchArgument.isUnitTestHost else { return }
                    await model.start()
                }
        }
    }
}

/// UIKit hooks that SwiftUI does not offer.
final class AppDelegate: NSObject, UIApplicationDelegate {
    /// Runs before the first scene and therefore before the tab bar is built (appearance of the tab bar, Bauplan 4.3).
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        TabBarStyle.apply()
        return true
    }

    /// Blocks third-party keyboards: they could transmit what is typed into the health profile.
    func application(
        _ application: UIApplication,
        shouldAllowExtensionPointIdentifier extensionPointIdentifier: UIApplication.ExtensionPointIdentifier
    ) -> Bool {
        extensionPointIdentifier != .keyboard
    }

    /// No UIKit state restoration: nothing about the profile or viewed trials is written to restoration archives.
    func application(_ application: UIApplication, shouldSaveSecureApplicationState coder: NSCoder) -> Bool {
        false
    }

    func application(_ application: UIApplication, shouldRestoreSecureApplicationState coder: NSCoder) -> Bool {
        false
    }
}
