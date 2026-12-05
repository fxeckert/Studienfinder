import StudienfinderCore
import SwiftUI

// Kleine Bausteine des Ergebnisbereichs. Status, Pflichthinweise, Farben und Abstände kommen aus dem DesignSystem
// (`StatusBadge`, `CriterionBadge`, `DisclaimerFooter`, `Theme`; zurückgenommener Text: `Theme.Colors.secondaryText`).

/// Karte auf gruppiertem Hintergrund, für die scrollbaren Detailseiten.
struct ResultsCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            content
        }
        .cardStyle()
    }
}

/// Abschnittsüberschrift (VoiceOver: Überschrift).
struct ResultsSectionHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Theme.Colors.secondaryText)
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
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.secondaryText)
            if isEnglish {
                Text(registryEnglish: value)
            } else {
                Text(value)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Beschriftung eines Navigationslinks in Karten: Symbol, Text, Pfeil; Trefferfläche mindestens 44 pt.
struct ResultsLinkLabel: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: Theme.Spacing.m) {
            Label(title, systemImage: systemImage)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityHidden(true)
        }
        .minimumTapTarget()
    }
}

/// Beschriftung einer `DisclosureGroup`: linksbündig auch über mehrere Zeilen, Trefferfläche mindestens 44 pt.
struct ResultsDisclosureLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget, alignment: .leading)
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
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension Text {
    /// Englischer Text aus dem Register; die Sprachkennung hilft VoiceOver bei der Aussprache.
    init(registryEnglish string: String) {
        var attributed = AttributedString(string)
        attributed.languageIdentifier = "en"
        self.init(attributed)
    }
}
