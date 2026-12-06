import StudienfinderCore
import SwiftUI

// Bausteine der Kriterien-Seiten (Bauplan 6.6): Zeile mit Ergebnis, Art, Zusammenfassung und Begründung, sowie der
// Kopf einer Kriteriengruppe. Die Seiten selbst stehen in Features/Trial (`CriteriaListView`, `CriterionDetailView`,
// `CenterClarifiesView`).

/// Ein Kriterium in einer Liste: Ergebnis (Symbol + Text), Ein-/Ausschluss, Zusammenfassung und die Begründung als
/// Unterzeile. Alle Texte stehen ganz da, auch ab AX-Größen (kein Abschneiden nach zwei Zeilen: Eine Begründung mit
/// Wert und Grenze wäre sonst mitten im Satz gekappt). So steht kein Befund ohne Begründung da (Spec §1). Label für
/// einen `NavigationLink` zur Kriterium-Seite.
struct CriterionRowLabel: View {
    let criterion: CriterionPresentation
    /// `false` blendet Ergebnis und Art aus (z. B. „Klärt das Studienzentrum“: alle offen).
    var showsBadge = true

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        HStack(alignment: .center, spacing: Theme.Spacing.s10) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s6) {
                if showsBadge {
                    CriterionBadge(met: criterion.met)
                }
                Text(criterion.kindTitle)
                    .font(Typo.meta)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(criterion.summary)
                    .font(Typo.body)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(criterion.listReason)
                    .font(Typo.meta)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityHidden(true)
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.listRow, alignment: .leading)
        .background(shape.fill(Palette.card))
        .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    /// „Kriterium offen. Einschlusskriterium. Alter 18 Jahre oder älter. Angabe fehlt: Geburtsdatum“
    private var accessibilityText: String {
        var parts = [criterion.kindTitle, criterion.summary, criterion.listReason]
        if showsBadge { parts.insert(CriterionBadge.title(for: criterion.met), at: 0) }
        return parts.joined(separator: ". ")
    }
}

/// Kopf einer Kriteriengruppe: Symbol, Titel und Zahl (VoiceOver: Überschrift „Nicht erfüllt: 2 Kriterien“).
struct CriterionGroupHeader: View {
    let met: TV
    let count: Int

    @ScaledMetric(relativeTo: .callout) private var symbolSize: CGFloat = 24

    var body: some View {
        let title = CriterionGroup.title(met)
        HStack(spacing: Theme.Spacing.s10) {
            CriteriaTileSymbol(CriterionBadge.tileKind(for: met))
                .frame(width: min(symbolSize, 40), height: min(symbolSize, 40))
            Text(title)
                .font(Typo.answerTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(count)")
                .font(Typo.badge)
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, Theme.Spacing.s)
                .frame(minWidth: 28, minHeight: 24)
                .background(Capsule().fill(Palette.card))
                .overlay(Capsule().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
            Spacer(minLength: 0)
        }
        .frame(minHeight: Theme.MinHeight.tap)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ResultsWording.groupAccessibilityLabel(title, count: count))
        .accessibilityAddTraits(.isHeader)
    }
}
