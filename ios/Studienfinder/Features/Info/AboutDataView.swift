//  AboutDataView.swift
//  Studienfinder
//
//  "Über die Daten": data date, all changes compared with the registry, suppressed trials with reason
//  (they never appear in the results), sources.

import SwiftUI
import Catalog

struct AboutDataView: View {
    let model: AppModel

    var body: some View {
        List {
            Section("Datenstand") {
                LabeledContent(Wording.Settings.dataAsOfLabel, value: Wording.formatted(model.dataAsOf))
                if let catalog = model.catalog {
                    LabeledContent(Wording.Settings.releaseLabel, value: "\(catalog.manifest.sequence)")
                    LabeledContent("Studien im Katalog", value: "\(catalog.trials.count)")
                    LabeledContent("Erstellt am", value: Wording.formattedISO(catalog.manifest.generatedAt))
                    LabeledContent(Wording.Settings.validUntilLabel, value: Wording.formattedISO(catalog.manifest.expiresAt))
                }
            }

            Section {
                BulletRow(text: "Auswahl: nur Studien, die Teilnehmende suchen und mindestens ein Studienzentrum in Deutschland haben.")
                BulletRow(text: "Vereinheitlicht: Zentren, Kontakte, Altersgrenzen und Krankheitsbereiche (nach den MeSH-Begriffen des Registers).")
                BulletRow(text: "Mit KI aufbereitet: Die Ein- und Ausschlusskriterien wurden in prüfbare Regeln übersetzt, dazu entstanden deutsche Kurzfassungen. Diese Aufbereitung kann Fehler enthalten.")
                BulletRow(text: "Unverändert: Titel, Originaltext der Kriterien und Kurzbeschreibung erscheinen in der Sprache des Registers (meist Englisch).")
                BulletRow(text: "Berechnet: Die Entfernung zum nächsten Zentrum ergibt sich aus den Ortsangaben des Registers und Ihrem gewählten Wohnort.")
            } header: {
                Text("Änderungen gegenüber dem Register")
            } footer: {
                Text("ClinicalTrials.gov ist nicht verantwortlich für diese Aufbereitung. Maßgeblich sind immer der Eintrag im Register und die Prüfung durch das Studienzentrum.")
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            Section {
                if model.suppressedTrials.isEmpty {
                    Text("Derzeit ist keine Studie gesperrt.")
                        .foregroundStyle(Theme.Colors.secondaryText)
                } else {
                    ForEach(model.suppressedTrials, id: \.nctId) { trial in
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            Text(trial.nctId)
                                .font(.headline.monospaced())
                            Text(trial.reasonDe)
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                            if let url = ExternalLinks.registry(nctId: trial.nctId) {
                                Link(destination: url) {
                                    Label("Im Register öffnen", systemImage: "arrow.up.right.square")
                                }
                                .minimumTapTarget()
                            }
                        }
                        .padding(.vertical, Theme.Spacing.xs)
                    }
                }
            } header: {
                Text("Gesperrte Studien")
            } footer: {
                Text("Wird uns ein Fehler in der Aufbereitung einer Studie gemeldet, nehmen wir sie aus der Vorauswahl, bis er behoben ist. Gesperrte Studien erscheinen nicht in den Ergebnissen.")
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            if let sources = model.catalog?.manifest.sources, !sources.isEmpty {
                Section("Quellen") {
                    ForEach(sources.indices, id: \.self) { index in
                        let source = sources[index]
                        if let retrievedAt = source.retrievedAt {
                            LabeledContent(source.name, value: "abgerufen am \(Wording.formattedISO(retrievedAt))")
                        } else {
                            Text(source.name)
                        }
                    }
                }
            }
        }
        .navigationTitle(Wording.Info.aboutData)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Text row with a leading bullet symbol.
struct BulletRow: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
            Image(systemName: "circle.fill")
                .font(.system(size: 6))
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityHidden(true)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Theme.Spacing.xxs)
    }
}
