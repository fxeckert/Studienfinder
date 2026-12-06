//  AppLock.swift
//  Studienfinder
//
//  Optional app lock (Face ID / Touch ID / device passcode via LocalAuthentication). Default off.
//  The only persisted value is the flag "app lock on" in UserDefaults (spec section 6). When enabled, the app
//  starts locked and locks again whenever it goes to the background.

import Foundation
import LocalAuthentication
import Observation
import SwiftUI

@MainActor
@Observable
final class AppLock {
    static let enabledKey = "appLockEnabled"

    private(set) var isEnabled: Bool
    private(set) var isLocked: Bool
    private(set) var isAuthenticating = false
    /// Shown on the lock screen / in Settings after a failed attempt.
    var errorMessage: String?
    /// One-time explanation after the lock switched itself off (device passcode removed); shown as an alert.
    var notice: String?

    @ObservationIgnored private let defaults: UserDefaults
    /// The automatic prompt is shown once per return to the foreground, never in a loop.
    @ObservationIgnored private var hasPromptedSinceActivation = false

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if LaunchArgument.isResetRequested {
            defaults.removeObject(forKey: Self.enabledKey)
        }
        let enabled = defaults.bool(forKey: Self.enabledKey)
        self.isEnabled = enabled
        self.isLocked = enabled
    }

    /// React to scene phase changes: lock in the background, prompt once when active again.
    func scenePhaseChanged(to phase: ScenePhase) {
        switch phase {
        case .background:
            hasPromptedSinceActivation = false
            if isEnabled {
                isLocked = true
            }
        case .active:
            if isLocked, !hasPromptedSinceActivation, !isAuthenticating {
                hasPromptedSinceActivation = true
                Task { await unlock() }
            }
        case .inactive:
            break
        @unknown default:
            break
        }
    }

    /// Asks for Face ID / Touch ID / passcode and unlocks on success.
    ///
    /// If the device passcode was removed after the lock was turned on, no authentication is possible any more and
    /// the user would be locked out of their profile for good (and likely delete the app, losing the profile). Only
    /// someone who knows the passcode can remove it, so unlocking is no bypass: the lock turns itself off and the
    /// app says so.
    func unlock() async {
        guard isLocked, !isAuthenticating else { return }
        switch await authenticate(reason: Wording.Lock.reasonUnlock) {
        case .success:
            isLocked = false
            errorMessage = nil
        case .passcodeNotSet where !DeviceSecurity.current().hasPasscode:
            isEnabled = false
            isLocked = false
            errorMessage = nil
            defaults.removeObject(forKey: Self.enabledKey)
            notice = Wording.Lock.disabledNoPasscode
        case .passcodeNotSet, .failed:
            errorMessage = Wording.Lock.failed
        case .cancelled:
            break
        }
    }

    /// Turns the lock on or off. Both directions require a successful authentication.
    func setEnabled(_ enabled: Bool) async {
        guard enabled != isEnabled else { return }
        guard DeviceSecurity.current().hasPasscode else {
            errorMessage = Wording.Settings.appLockUnavailable
            return
        }
        let reason = enabled ? Wording.Lock.reasonEnable : Wording.Lock.reasonDisable
        switch await authenticate(reason: reason) {
        case .success:
            break
        case .failed, .passcodeNotSet:
            errorMessage = Wording.Lock.failed
            return
        case .cancelled:
            return
        }
        isEnabled = enabled
        isLocked = false
        errorMessage = nil
        if enabled {
            defaults.set(true, forKey: Self.enabledKey)
        } else {
            defaults.removeObject(forKey: Self.enabledKey)
        }
    }

    private enum AuthenticationResult {
        case success
        case cancelled
        /// No device passcode (also reported as missing biometry enrolment on some systems).
        case passcodeNotSet
        case failed
    }

    private func authenticate(reason: String) async -> AuthenticationResult {
        isAuthenticating = true
        defer { isAuthenticating = false }
        let context = LAContext()
        context.localizedCancelTitle = "Abbrechen"
        do {
            let success = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            return success ? .success : .failed
        } catch let error as LAError {
            switch error.code {
            case .userCancel, .appCancel, .systemCancel: return .cancelled
            case .passcodeNotSet, .biometryNotEnrolled: return .passcodeNotSet
            default: return .failed
            }
        } catch {
            return .failed
        }
    }
}

// MARK: - Device security status

/// Whether a device passcode is set and which biometry is available (for the Settings warning and labels).
struct DeviceSecurity: Equatable, Sendable {
    enum Biometry: Equatable, Sendable {
        case none
        case faceID
        case touchID
        case opticID
    }

    let hasPasscode: Bool
    let biometry: Biometry

    /// Die Methoden dieses iPhones im Dativ, für „… fragt der Studienfinder nach {methodDescription}.“
    /// (`SettingsWording.appLockFooter`): „Face ID oder Ihrem Gerätecode“, ohne Biometrie „Ihrem Gerätecode“.
    var methodDescription: String {
        switch biometry {
        case .faceID: "Face ID oder Ihrem Gerätecode"
        case .touchID: "Touch ID oder Ihrem Gerätecode"
        case .opticID: "Optic ID oder Ihrem Gerätecode"
        case .none: "Ihrem Gerätecode"
        }
    }

    @MainActor
    static func current() -> DeviceSecurity {
        let context = LAContext()
        var error: NSError?
        let canEvaluate = context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
        let biometry: Biometry = switch context.biometryType {
        case .faceID: .faceID
        case .touchID: .touchID
        case .opticID: .opticID
        case .none: .none
        @unknown default: .none
        }
        return DeviceSecurity(hasPasscode: canEvaluate, biometry: biometry)
    }
}

// MARK: - Lock screen

/// Sperrbildschirm im Fenster des Privacy-Shields über allem (PrivacyShield.swift), in der Optik der Richtung „Weg“
/// (Bauplan 4.6): App-Logo mit Schloss, Titel, ein Satz und der Primärknopf „Entsperren“ (ID `lock.unlock`).
/// Setzt `.fontDesign(.rounded)` selbst (Bauplan 2.2), weil er auch ohne die Wurzel der App erscheint.
struct LockScreenView: View {
    let appLock: AppLock

    @ScaledMetric(relativeTo: .largeTitle) private var logoSize: CGFloat = 72

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.xl) {
                LockLogo(size: min(logoSize, 120))

                VStack(spacing: Theme.Spacing.s) {
                    Text(Wording.Lock.title)
                        .font(Typo.question)
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(Wording.Lock.message)
                        .font(Typo.body)
                        .lineSpacing(Typo.bodyLineSpacing)
                        .foregroundStyle(Palette.inkSecondary)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                if let message = appLock.errorMessage {
                    Label {
                        Text(message)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(Palette.warning)
                            .accessibilityHidden(true)
                    }
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.ink)
                    .padding(Theme.Spacing.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sfCard(radius: Theme.Radius.bar, padding: 0)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("lock.error")
                }

                Button(Wording.Lock.unlock) {
                    Task { await appLock.unlock() }
                }
                .buttonStyle(.primary)
                .disabled(appLock.isAuthenticating)
                .accessibilityIdentifier("lock.unlock")
            }
            .padding(Theme.Spacing.xl)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center)
        .background(Palette.page)
        .fontDesign(.rounded)
        .tint(Palette.accent)
    }
}

/// App-Logo mit kleinem Schloss unten rechts. Dekorativ; der Titel sagt, dass die App gesperrt ist.
private struct LockLogo: View {
    let size: CGFloat

    var body: some View {
        AppLogo()
            .frame(width: size, height: size)
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "lock.fill")
                    .font(.system(size: size * 0.2, weight: .bold))
                    .foregroundStyle(Palette.accent)
                    .frame(width: size * 0.42, height: size * 0.42)
                    .background(Circle().fill(Palette.card))
                    .overlay(Circle().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
                    .offset(x: size * 0.08, y: size * 0.08)
            }
            .accessibilityHidden(true)
    }
}
