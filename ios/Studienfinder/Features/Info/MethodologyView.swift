//  MethodologyView.swift
//  Studienfinder
//
//  „Methodik und Qualität“: wofür die App da ist, wie die Vorauswahl entsteht, was die drei Abschnitte bedeuten,
//  wie sie sortiert sind, was die Kriterien-Zustände heißen und die Qualitätszahlen der ersten Prüfung (Stufe 1,
//  docs/stufe-1-bericht.md). Optik der Richtung „Weg“: `SectionCard` auf der Seitenfläche, `Typo`.
//  Der Abschnitt „Reihenfolge“ liest den aktiven Modus `DiscoverOrdering.current` (Entscheidung E1, Bauplan 6.2) und
//  zeigt denselben Text wie das (i) auf „Entdecken“; ein Wechsel des Modus ändert beide Stellen.
//
//  Pflichtangaben am Ende: Tippbar (`DisclaimerFooter`, öffnet das Pflicht-Sheet) nur, wenn der Info-Tab die Seite
//  pusht (`methodologyNoticeOpensSheet`). Aus dem Pflicht-Sheet („Wie die App vorgeht“) stehen sie ohne Knopf da,
//  sonst ließen sich Sheets ohne Ende stapeln: Banner → Methodik → Banner → … (Befund vollstaendigkeit-7).
//
//  Signatur `MethodologyView(model:)` eingefroren (Bauplan 13.4): Das Pflicht-Sheet (P0) pusht diese Seite.
//  IDs `methodology.view`, `methodology.order`, `notice.mandatory` (Knopf nur aus dem Info-Tab).

import SwiftUI
import StudienfinderCore

extension EnvironmentValues {
    /// Die Methodik darf das Pflicht-Sheet öffnen (tippbares Banner). Nur der Info-Tab setzt `true` am Ziel seiner
    /// Zeile; `MethodologyView` setzt den Wert für ihren eigenen Inhalt wieder auf `false`, damit eine Methodik in
    /// einem von hier geöffneten Pflicht-Sheet kein weiteres Sheet öffnet. Standard `false`: Im Pflicht-Sheet (P0)
    /// stehen die Pflichtangaben ohne Knopf.
    @Entry var methodologyNoticeOpensSheet = false
}

struct MethodologyView: View {
    let model: AppModel

    @Environment(\.methodologyNoticeOpensSheet) private var noticeOpensSheet

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                SectionCard(title: InfoWording.purposeTitle) {
                    InfoParagraph(Wording.purpose)
                }

                SectionCard(title: InfoWording.stepsTitle) {
                    StepRow(number: 1, text: InfoWording.step1)
                    StepRow(number: 2, text: InfoWording.step2)
                    StepRow(number: 3, text: InfoWording.step3)
                    StepRow(number: 4, text: InfoWording.step4)
                }

                SectionCard(title: InfoWording.sectionsTitle) {
                    ForEach(ResultSection.allCases, id: \.self) { section in
                        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                            StatusBadge(section: section)
                            InfoParagraph(section.explanation)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }

                SectionCard(title: InfoWording.orderTitle) {
                    InfoParagraph(DiscoverOrdering.current.info)
                }
                .accessibilityIdentifier("methodology.order")

                SectionCard(title: InfoWording.criteriaTitle) {
                    CriterionExplanationRow(met: .true, text: InfoWording.criterionMet)
                    CriterionExplanationRow(met: .false, text: InfoWording.criterionNotMet)
                    CriterionExplanationRow(met: .unknown, text: InfoWording.criterionOpen)
                }

                SectionCard(title: InfoWording.qualityTitle) {
                    QualityGrid()
                    InfoParagraph(InfoWording.qualityText)
                    InfoParagraph(InfoWording.qualityAgreement)
                }

                SectionCard(title: InfoWording.cautionTitle) {
                    InfoParagraph(InfoWording.cautionText)
                }

                if noticeOpensSheet {
                    DisclaimerFooter(dataAsOf: model.dataAsOf)
                } else {
                    MethodologyNotice(dataAsOf: model.dataAsOf)
                }
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
            // Ein von hier geöffnetes Pflicht-Sheet zeigt seine Methodik ohne Knopf.
            .environment(\.methodologyNoticeOpensSheet, false)
        }
        .background(Palette.page)
        .accessibilityIdentifier("methodology.view")
        .navigationTitle(Wording.Info.methodology)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Pflichtangaben ohne Knopf (Befund vollstaendigkeit-7): Titel und Unterzeile des Pflicht-Banners in seiner Optik
/// (sand, Radius 16, Zentrums-Symbol 28, `Typo.bannerTitle`/`Typo.footnote`), aber ohne `info.circle` und ohne Sheet;
/// darunter der Fehlerhinweis wie in `DisclaimerFooter`. Ab AX-Größen steht das Symbol über dem Text (wie im Banner).
/// Die vollständigen Hinweise liegen einen Schritt zurück (das Pflicht-Sheet selbst bzw. das Banner, das es öffnete).
/// Bis das Design-System eine nicht tippbare Variante von `MandatoryNoticeBanner` anbietet.
private struct MethodologyNotice: View {
    let dataAsOf: CalendarDate?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            banner
            Label {
                Text(Wording.errorHint)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "exclamationmark.bubble")
                    .accessibilityHidden(true)
            }
            .font(Typo.footnote)
            .foregroundStyle(Palette.inkSecondary)
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var banner: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    CenterBadge()
                    texts
                }
                .padding(.vertical, Theme.Spacing.s10)
            } else {
                HStack(spacing: Theme.Spacing.s10) {
                    CenterBadge()
                    texts
                }
                .padding(.vertical, Theme.Spacing.s6)
            }
        }
        .padding(.horizontal, Theme.Spacing.m)
        .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.primary, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.bar).fill(Palette.sand))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Wording.Notice.accessibilityLabel(dataAsOf))
        .accessibilityIdentifier("notice.mandatory")
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(Wording.Notice.title)
                .font(Typo.bannerTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(Wording.Notice.subtitle(dataAsOf))
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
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
