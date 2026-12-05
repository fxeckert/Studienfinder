//  InfoView.swift
//  Studienfinder
//
//  Info tab (spec 5.8): methodology and quality numbers, about the data (changes compared with the registry,
//  suppressed trials), sources and licences (NOTICE from the catalog), imprint and privacy policy
//  (clearly marked placeholders), "Fehler melden" (mail template without profile data).
//  Embedded in RootView's NavigationStack – no own stack here.

import SwiftUI
import UIKit

struct InfoView: View {
    let model: AppModel
    @Environment(\.openURL) private var openURL
    @State private var mailUnavailable = false

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("Zweckbestimmung")
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text(Wording.purpose)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, Theme.Spacing.xs)
                .accessibilityElement(children: .combine)
            } footer: {
                DisclaimerFooter(dataAsOf: model.dataAsOf)
                    .padding(.top, Theme.Spacing.s)
            }

            Section("Über den Studienfinder") {
                NavigationLink {
                    MethodologyView(model: model)
                } label: {
                    Label(Wording.Info.methodology, systemImage: "function")
                }
                .accessibilityIdentifier("info.methodology")

                NavigationLink {
                    AboutDataView(model: model)
                } label: {
                    Label(Wording.Info.aboutData, systemImage: "tray.full")
                }
                .accessibilityIdentifier("info.aboutData")

                NavigationLink {
                    LicensesView(model: model)
                } label: {
                    Label(Wording.Info.licenses, systemImage: "doc.plaintext")
                }
                .accessibilityIdentifier("info.licenses")
            }

            Section("Rechtliches") {
                NavigationLink {
                    ImprintView()
                } label: {
                    Label(Wording.Info.imprint, systemImage: "building.columns")
                }
                NavigationLink {
                    PrivacyPolicyView()
                } label: {
                    Label(Wording.Info.privacyPolicy, systemImage: "hand.raised")
                }
            }

            Section {
                Button {
                    reportProblem()
                } label: {
                    Label(Wording.Info.reportProblem, systemImage: "envelope")
                        .minimumTapTarget()
                }
                .accessibilityIdentifier("info.reportProblem")

                Button {
                    model.isSettingsPresented = true
                } label: {
                    Label(Wording.Settings.title, systemImage: "gearshape")
                        .minimumTapTarget()
                }
            } header: {
                Text("Kontakt und Einstellungen")
            } footer: {
                Text("\(Wording.Info.reportProblemFooter) Empfängeradresse: \(Wording.Info.supportEmailPlaceholder) (\(Wording.Info.placeholderMarker)).")
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            Section {
                LabeledContent("Version", value: AppVersion.display)
                LabeledContent(Wording.Settings.dataAsOfLabel, value: Wording.formatted(model.dataAsOf))
            }
        }
        .navigationTitle(Wording.Info.title)
        .alert(Wording.App.alertTitle, isPresented: $mailUnavailable) {
            Button(Wording.App.ok, role: .cancel) {}
        } message: {
            Text(Wording.Info.mailUnavailable)
        }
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

/// "1.0.0 (1)" from the bundle.
enum AppVersion {
    static var display: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}
