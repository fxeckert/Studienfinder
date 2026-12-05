import StudienfinderCore
import SwiftUI

// Kleine Bausteine der Studie und ihrer Unterseiten in der Optik „Weg“ (Bauplan 2). Status, Pflichthinweise, Farben,
// Schriften und Abstände kommen aus dem DesignSystem (`StatusChip`, `CriterionBadge`, `MandatoryNoticeBanner`,
// `Palette`, `Typo`, `Theme`).

/// Karte (Fläche card, 1 pt border, Radius 20) für Inhalte der Unterseiten.
struct ResultsCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sfCard()
    }
}

/// Abschnittsüberschrift (VoiceOver: Überschrift) mit optionaler Unterzeile.
struct ResultsSectionHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(Typo.answerTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, Theme.Spacing.s)
    }
}

/// Bezeichnung über Wert, untereinander (bleibt auch bei sehr großer Schrift lesbar).
struct ResultsFactRow: View {
    let label: String
    let value: String
    /// Wert ist englischer Registertext (Sprachkennung für VoiceOver).
    var isEnglish = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(label)
                .font(Typo.secondary)
                .foregroundStyle(Palette.inkSecondary)
            Group {
                if isEnglish {
                    Text(registryEnglish: value)
                } else {
                    Text(value)
                }
            }
            .font(Typo.body)
            .foregroundStyle(Palette.ink)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Beschriftung einer `DisclosureGroup`: linksbündig auch über mehrere Zeilen, Trefferfläche mindestens 44 pt.
struct ResultsDisclosureLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(Typo.cardTitle)
            .foregroundStyle(Palette.ink)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.tap, alignment: .leading)
            .contentShape(Rectangle())
    }
}

/// Aufzählungspunkt mit Text (Punkt für VoiceOver ausgeblendet).
struct ResultsBulletText: View {
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
            // Als Text, damit der Punkt mit der Schriftgröße wächst und auf der ersten Zeile mittig sitzt.
            Text(verbatim: "•")
                .accessibilityHidden(true)
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Kurzer Hinweissatz unter einer Überschrift (`Typo.secondary`, inkSecondary).
struct ResultsNote: View {
    let text: String

    var body: some View {
        Text(text)
            .font(Typo.secondary)
            .foregroundStyle(Palette.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
