//  MethodologyView.swift
//  Studienfinder
//
//  „Methodik und Qualität“: wofür die App da ist, wie die Vorauswahl entsteht, was die drei Abschnitte bedeuten,
//  wie sie sortiert sind, was die Kriterien-Zustände heißen und die Qualitätszahlen der ersten Prüfung (Stufe 1,
//  docs/stufe-1-bericht.md). Optik der Richtung „Weg“: Karten auf der Seitenfläche, `Typo`.
//  Der Abschnitt „Reihenfolge“ folgt Entscheidung E1: Standard nach Entfernung (Bauplan 6.2, Modus `.distance`).
//
//  Signatur `MethodologyView(model:)` eingefroren (Bauplan 13.4): Das Pflicht-Sheet (P0) pusht diese Seite.
//  ID `methodology.view`.

import SwiftUI
import StudienfinderCore

struct MethodologyView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                InfoCard(title: InfoWording.purposeTitle) {
                    InfoParagraph(Wording.purpose)
                }

                InfoCard(title: InfoWording.stepsTitle) {
                    StepRow(number: 1, text: InfoWording.step1)
                    StepRow(number: 2, text: InfoWording.step2)
                    StepRow(number: 3, text: InfoWording.step3)
                    StepRow(number: 4, text: InfoWording.step4)
                }

                InfoCard(title: InfoWording.sectionsTitle) {
                    ForEach(ResultSection.allCases, id: \.self) { section in
                        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                            StatusBadge(section: section)
                            InfoParagraph(section.explanation)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }

                InfoCard(title: InfoWording.orderTitle) {
                    InfoParagraph(InfoWording.orderDistance)
                }
                .accessibilityIdentifier("methodology.order")

                InfoCard(title: InfoWording.criteriaTitle) {
                    CriterionExplanationRow(met: .true, text: InfoWording.criterionMet)
                    CriterionExplanationRow(met: .false, text: InfoWording.criterionNotMet)
                    CriterionExplanationRow(met: .unknown, text: InfoWording.criterionOpen)
                }

                InfoCard(title: InfoWording.qualityTitle) {
                    QualityGrid()
                    InfoParagraph(InfoWording.qualityText)
                    InfoParagraph(InfoWording.qualityAgreement)
                }

                InfoCard(title: InfoWording.cautionTitle) {
                    InfoParagraph(InfoWording.cautionText)
                }

                DisclaimerFooter(dataAsOf: model.dataAsOf)
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Palette.page)
        .accessibilityIdentifier("methodology.view")
        .navigationTitle(Wording.Info.methodology)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct StepRow: View {
    let number: Int
    let text: String

    @ScaledMetric(relativeTo: .subheadline) private var badgeSize: CGFloat = 28
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Ab AX-Größen steht die Nummer über dem Text, sonst bliebe für den Text zu wenig Breite (11.2).
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Spacing.m))
        layout {
            Text("\(number)")
                .font(Typo.badge.monospacedDigit())
                .foregroundStyle(Palette.onAccent)
                .frame(minWidth: badgeSize, minHeight: badgeSize)
                .background(Circle().fill(Palette.accent))
                .accessibilityHidden(true)
            InfoParagraph(text)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(InfoWording.stepAccessibility(number, text))
    }
}

private struct CriterionExplanationRow: View {
    let met: TV
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            CriterionBadge(met: met)
            InfoParagraph(text)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Kennzahlen als Kacheln (Fläche tile); ab AX-Größen eine Spalte.
private struct QualityGrid: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let tiles: [(value: String, label: String)] = [
        (Wording.Quality.trials, InfoWording.qualityTrials),
        (Wording.Quality.criteria, InfoWording.qualityCriteria),
        (Wording.Quality.correct, InfoWording.qualityCorrect),
        (Wording.Quality.severeErrors, InfoWording.qualitySevere),
    ]

    var body: some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: Theme.Spacing.s, alignment: .topLeading),
            count: dynamicTypeSize.isAccessibilitySize ? 1 : 2
        )
        LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Spacing.s) {
            ForEach(tiles, id: \.label) { tile in
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(tile.value)
                        .font(Typo.tileNumber.monospacedDigit())
                        .foregroundStyle(Palette.ink)
                    Text(tile.label)
                        .font(Typo.meta)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Theme.Spacing.s10)
                .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.tile, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: Theme.Radius.bar).fill(Palette.tile))
                .accessibilityElement(children: .combine)
            }
        }
    }
}
