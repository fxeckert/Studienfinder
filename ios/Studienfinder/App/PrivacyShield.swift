//  PrivacyShield.swift
//  Studienfinder
//
//  Covers the app with a neutral surface whenever the scene is not active (app switcher snapshot, Control
//  Center, incoming call) and shows the lock screen while the app lock is engaged (spec section 6).
//
//  The cover lives in its own UIWindow above all others. An overlay inside the SwiftUI hierarchy would not
//  cover sheets, alerts or the share sheet – e.g. the recovery code sheet in Settings.
//
//  DEBUG, `-uiTestingLocked` (Bauplan 4.8): the shield window shows the lock screen as if the app were locked,
//  without enabling the app lock (screenshot and audit of the lock screen only). `-uiTestingAppearance` also sets the
//  colour scheme of the shield window, which does not inherit the root view's preference.

import SwiftUI
import UIKit

extension View {
    /// Installs the privacy shield and the app lock for this scene. Apply once, to the root view.
    func privacyShield(appLock: AppLock) -> some View {
        modifier(PrivacyShieldModifier(appLock: appLock))
    }
}

private struct PrivacyShieldModifier: ViewModifier {
    let appLock: AppLock
    @Environment(\.scenePhase) private var scenePhase
    @State private var shieldWindow = ShieldWindowController()

    func body(content: Content) -> some View {
        content
            // While locked, VoiceOver must not reach the content below the lock screen.
            .accessibilityHidden(appLock.isLocked || ShieldRootView.simulatesLock)
            .onChange(of: scenePhase, initial: true) { _, newPhase in
                appLock.scenePhaseChanged(to: newPhase)
                if newPhase != .active {
                    // Always, also without app lock, and already when inactive (app switcher card, Control Center):
                    // the system keyboard window lies above the shield, and its QuickType bar repeats the word being
                    // typed (e.g. a diagnosis). Costs the text focus when Control Center is opened mid-typing.
                    shieldWindow.dismissKeyboard()
                }
                updateShield()
            }
            .onChange(of: appLock.isLocked) {
                updateShield()
            }
            .alert(
                Wording.Lock.disabledNoPasscodeTitle,
                isPresented: Binding(
                    get: { appLock.notice != nil },
                    set: { if !$0 { appLock.notice = nil } }
                ),
                presenting: appLock.notice
            ) { _ in
                Button(Wording.App.ok, role: .cancel) {}
            } message: { notice in
                Text(notice)
            }
    }

    private func updateShield() {
        if appLock.isLocked || ShieldRootView.simulatesLock {
            shieldWindow.show(appLock: appLock, takeFocus: true)
        } else if scenePhase != .active {
            shieldWindow.show(appLock: appLock, takeFocus: false)
        } else {
            shieldWindow.hide()
        }
    }
}

// MARK: - Shield window

/// Owns the cover window. Shown without animation so the snapshot never catches the content.
@MainActor
final class ShieldWindowController {
    private var window: UIWindow?
    private weak var previousKeyWindow: UIWindow?

    func show(appLock: AppLock, takeFocus: Bool) {
        guard let scene = Self.activeWindowScene() else { return }
        let window = self.window ?? makeWindow(in: scene, appLock: appLock)
        self.window = window
        if window.isHidden {
            if let key = scene.keyWindow, key !== window {
                previousKeyWindow = key
            }
            window.isHidden = false
        }
        if takeFocus, !window.isKeyWindow {
            dismissKeyboard()
            window.makeKey()
        }
    }

    func hide() {
        guard let window, !window.isHidden else { return }
        let wasKey = window.isKeyWindow
        window.isHidden = true
        if wasKey {
            previousKeyWindow?.makeKey()
        }
    }

    /// Ends text editing so the keyboard (and its suggestions) is not visible above the cover.
    func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func makeWindow(in scene: UIWindowScene, appLock: AppLock) -> UIWindow {
        let window = UIWindow(windowScene: scene)
        window.windowLevel = .alert + 1
        window.backgroundColor = UIColor(Palette.page)
        if let appearance = LaunchArgument.appearance {
            window.overrideUserInterfaceStyle = UIUserInterfaceStyle(appearance)
        }
        let host = UIHostingController(rootView: ShieldRootView(appLock: appLock))
        host.view.backgroundColor = UIColor(Palette.page)
        host.view.accessibilityViewIsModal = true
        window.rootViewController = host
        window.isHidden = true
        return window
    }

    private static func activeWindowScene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive }
            ?? scenes.first { $0.activationState == .foregroundInactive }
            ?? scenes.first
    }
}

// MARK: - Views

/// Content of the shield window: lock screen while locked (or simulated), otherwise the neutral surface.
private struct ShieldRootView: View {
    let appLock: AppLock

    /// DEBUG `-uiTestingLocked`: lock screen without an engaged app lock. Release: always false.
    static var simulatesLock: Bool { LaunchArgument.showsLockScreen }

    var body: some View {
        ZStack {
            Palette.page
                .ignoresSafeArea()
            if appLock.isLocked || Self.simulatesLock {
                LockScreenView(appLock: appLock)
            } else {
                PrivacyShieldView()
            }
        }
        .fontDesign(.rounded)
        .tint(Palette.accent)
    }
}

/// Neutral surface: app logo and name only, no content.
struct PrivacyShieldView: View {
    @ScaledMetric(relativeTo: .largeTitle) private var logoSize: CGFloat = 56

    var body: some View {
        VStack(spacing: Theme.Spacing.m) {
            AppLogo()
                .frame(width: logoSize, height: logoSize)
            Text(Wording.appName)
                .font(Typo.answerTitle)
                .foregroundStyle(Palette.ink)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.page)
    }
}
