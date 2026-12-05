//  MethodologyView.swift
//  Studienfinder
//
//  How the pre-selection is made, what the statuses mean and the quality numbers of the first evaluation
//  (Stufe 1, docs/stufe-1-bericht.md).

import SwiftUI
import StudienfinderCore

struct MethodologyView: View {
    let model: AppModel

    var body: some View {
        List {
            Section("So entsteht die Vorauswahl") {
                StepRow(number: 1, text: "Wir übernehmen rekrutierende Studien mit mindestens einem Studienzentrum in Deutschland aus dem öffentlichen Register ClinicalTrials.gov.")
                StepRow(number: 2, text: "Ein KI-Sprachmodell übersetzt die Ein- und Ausschlusskriterien in prüfbare Regeln und schreibt deutsche Kurzfassungen. Der englische Originaltext bleibt erhalten und ist maßgeblich.")
                StepRow(number: 3, text: "Auf Ihrem iPhone vergleicht ein fest eingebautes Regelwerk diese Regeln mit Ihren Angaben – ohne KI und ohne dass Ihre Angaben das Gerät verlassen.")
                StepRow(number: 4, text: "Fehlt eine Angabe oder lässt sich ein Kriterium nicht automatisch prüfen, bleibt es „offen“. Offene Punkte klärt das Studienzentrum.")
            }

            Section {
                ForEach(ResultSection.allCases, id: \.self) { section in
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        StatusBadge(section: section)
                        Text(section.explanation)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, Theme.Spacing.xs)
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Die drei Abschnitte der Ergebnisse")
            } footer: {
                Text("Die Reihenfolge innerhalb eines Abschnitts richtet sich danach, ob die Grunderkrankung nach Ihren Angaben zutrifft, wie viele Kriterien erfüllt sind und wie weit das nächste Zentrum entfernt ist. Sie ist keine Bewertung der Studien.")
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            Section("Kriterien") {
                CriterionExplanationRow(met: .true, text: "Nach Ihren Angaben erfüllt. Die Begründung steht beim Kriterium.")
                CriterionExplanationRow(met: .false, text: "Nach Ihren Angaben nicht erfüllt. Die Begründung steht beim Kriterium; prüfen Sie den Originaltext.")
                CriterionExplanationRow(met: .unknown, text: "Eine Angabe fehlt, das Kriterium ist nicht automatisch prüfbar oder die Regel ist noch nicht ärztlich geprüft.")
            }

            Section {
                QualityGrid()
                    .padding(.vertical, Theme.Spacing.xs)
                Text("Alle \(Wording.Quality.criteria) Kriterien aus \(Wording.Quality.trials) Studien wurden nach einer festen Bewertungsanleitung geprüft. \(Wording.Quality.correct) waren korrekt aufbereitet. \(Wording.Quality.severeErrors) hatten einen schweren Fehler, also ein falsches sicheres Ergebnis „erfüllt“ oder „nicht erfüllt“; jeder dieser Befunde wurde von zwei unabhängigen Gegenprüfungen bestätigt.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Eine zweite, unabhängige Bewertung von 8 Studien stimmte in \(Wording.Quality.agreement) der Urteile überein (Cohens κ = \(Wording.Quality.kappa)). Die Prüfungen erfolgten durch KI-Prüfer; eine ärztliche Prüfung einer neuen Stichprobe ist vor dem Start vorgesehen.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Qualität der Aufbereitung (erste Prüfung)")
            }

            Section {
                Text("Solange die Regeln nicht ärztlich geprüft sind, zählt ein „nicht erfüllt“ bei Kriterien zur Grunderkrankung und zu Vortherapien nur als „offen“. Passt die Grunderkrankung nach Ihren Angaben nicht, erscheint die Studie unter „\(Wording.Status.unlikely)“ – sichtbar und mit Grund, damit Sie einen möglichen Aufbereitungsfehler selbst erkennen können.")
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                Text("Vorsichtsregel")
            }

            Section {
                DisclaimerFooter(dataAsOf: model.dataAsOf)
                    .padding(.vertical, Theme.Spacing.xs)
            }
        }
        .navigationTitle(Wording.Info.methodology)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct StepRow: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Text("\(number).")
                .font(.headline.monospacedDigit())
                .foregroundStyle(.tint)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Theme.Spacing.xxs)
        .accessibilityElement(children: .combine)
    }
}

private struct CriterionExplanationRow: View {
    let met: TV
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            CriterionBadge(met: met)
            Text(text)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}

/// Key numbers as tiles; wraps into a single column at large text sizes.
private struct QualityGrid: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let tiles: [(value: String, label: String)] = [
        (Wording.Quality.trials, "Studien"),
        (Wording.Quality.criteria, "Kriterien"),
        (Wording.Quality.correct, "korrekt"),
        (Wording.Quality.severeErrors, "schwere Fehler"),
    ]

    var body: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: Theme.Spacing.m, alignment: .topLeading),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
        LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(tiles, id: \.label) { tile in
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(tile.value)
                        .font(.title2.weight(.semibold).monospacedDigit())
                    Text(tile.label)
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
