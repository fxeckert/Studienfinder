//  InfoView.swift
//  Studienfinder
//
//  Tab „Info“ (Spec 5.8, Bauplan 4.10) in der Optik der Richtung „Weg“: oben das Pflicht-Banner (`DisclaimerFooter`),
//  darunter Listenzeilen zu Methodik, Über die Daten, Quellen und Lizenzen, Impressum, Datenschutz (klar markierte
//  Platzhalter), „Fehler melden“ (Mail-Vorlage ohne Profildaten) und Einstellungen; am Ende Version und Datenstand.
//  Steht im `NavigationStack` von RootView – hier kein eigener Stack.
//
//  UI-Test-IDs: `info.view`, `notice.mandatory`, `info.methodology`, `info.aboutData`, `info.licenses`, `info.imprint`,
//  `info.privacy`, `info.reportProblem`, `info.settings`; Unterseiten `methodology.view`, `aboutData.view`,
//  `licenses.view`, `imprint.view`, `privacy.view`.

import SwiftUI
import UIKit

struct InfoView: View {
    let model: AppModel
    @Environment(\.openURL) private var openURL
    @State private var mailUnavailable = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                DisclaimerFooter(dataAsOf: model.dataAsOf)

                InfoRowGroup(title: InfoWording.aboutSection) {
                    NavigationLink {
                        MethodologyView(model: model)
                    } label: {
                        ListRowLabel(title: Wording.Info.methodology, subtitle: InfoWording.methodologySubtitle,
                                     systemImage: "checklist")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("info.methodology")

                    NavigationLink {
                        AboutDataView(model: model)
                    } label: {
                        ListRowLabel(title: Wording.Info.aboutData, subtitle: InfoWording.aboutDataSubtitle,
                                     systemImage: "tray.full")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("info.aboutData")

                    NavigationLink {
                        LicensesView(model: model)
                    } label: {
                        ListRowLabel(title: Wording.Info.licenses, subtitle: InfoWording.licensesSubtitle,
                                     systemImage: "doc.plaintext")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("info.licenses")
                }

                InfoRowGroup(title: InfoWording.legalSection) {
                    NavigationLink {
                        ImprintView()
                    } label: {
                        ListRowLabel(title: Wording.Info.imprint, systemImage: "building.columns")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("info.imprint")

                    NavigationLink {
                        PrivacyPolicyView()
                    } label: {
                        ListRowLabel(title: Wording.Info.privacyPolicy, systemImage: "hand.raised")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("info.privacy")
                }

                InfoRowGroup(title: InfoWording.contactSection) {
                    Button(action: reportProblem) {
                        ListRowLabel(title: Wording.Info.reportProblem, subtitle: InfoWording.reportProblemSubtitle,
                                     systemImage: "envelope")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("info.reportProblem")

                    // Einstellungen auch hier (Bauplan 4.4): wichtig im Beispielmodus, der auf „Entdecken“ startet.
                    Button {
                        model.isSettingsPresented = true
                    } label: {
                        ListRowLabel(title: Wording.Settings.title, subtitle: InfoWording.settingsSubtitle,
                                     systemImage: "gearshape")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("info.settings")

                    Text(InfoWording.reportProblemFooter)
                        .font(Typo.footnote)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                appIdentity
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .readableContentWidth()
        }
        .background(Palette.page)
        .accessibilityIdentifier("info.view")
        .navigationTitle(Wording.Info.title)
        // Über der FIKTIV-Leiste zeichnet iOS 26 keinen großen Titel (Bauplan 4.5), deshalb dann der kleine.
        .navigationBarTitleDisplayMode(model.showsFictionalMarker ? .inline : .automatic)
        .exampleProfileMarker(model.showsFictionalMarker)
        .alert(Wording.App.alertTitle, isPresented: $mailUnavailable) {
            Button(Wording.App.ok, role: .cancel) {}
        } message: {
            Text(Wording.Info.mailUnavailable)
        }
    }

    /// Markenkopf mit Version und Datenstand (Text, keine ID).
    private var appIdentity: some View {
        VStack(spacing: Theme.Spacing.xs) {
            BrandHeader()
            Text(InfoWording.version(AppVersion.display))
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
            Text(Wording.dataAsOf(model.dataAsOf))
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, Theme.Spacing.s)
        .accessibilityElement(children: .combine)
    }

    private func reportProblem() {
        let release = model.catalog.map { "\($0.manifest.sequence)" }
        guard let url = ProblemReport.mailtoURL(
            appVersion: AppVersion.display,
            systemVersion: UIDevice.current.systemVersion,
            dataAsOf: Wording.formatted(model.dataAsOf),
            release: release
        ) else {
            mailUnavailable = true
            return
        }
        openURL(url) { accepted in
            if !accepted { mailUnavailable = true }
        }
    }
}

/// Gruppe von Listenzeilen mit Überschrift (`Typo.cardTitle`, Trait Überschrift), Abstand 8 zwischen den Zeilen.
struct InfoRowGroup<Content: View>: View {
    let title: String
    private let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(title)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// "1.0.0 (1)" from the bundle.
enum AppVersion {
    static var display: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}
