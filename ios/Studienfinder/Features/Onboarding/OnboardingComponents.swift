//  OnboardingComponents.swift
//  Studienfinder
//
//  Gemeinsame Bausteine der drei Onboarding-Seiten (Bauplan 4.2, 11.2): Seitengerüst mit scrollendem Inhalt und den
//  Knöpfen unten, Titel, Einleitungssatz, Zurück-Zeile und Hintergrund. Nur Design-System-Komponenten und `Typo`.

import SwiftUI

/// Seitengerüst: Inhalt in einer ScrollView, die Knöpfe unten.
/// Normal stehen die Knöpfe auf der Seitenfläche (fester Aufbau wie im Mockup S1). Ab AX-Größen liegen sie in der
/// unteren Leiste (`ActionBarScrollView`, 11.2); im Querformat mit AX-Größe wandert die Leiste ans Ende des Inhalts.
struct OnboardingPageScaffold<Content: View, Buttons: View>: View {
    private let content: Content
    private let buttons: Buttons

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(@ViewBuilder content: () -> Content, @ViewBuilder buttons: () -> Buttons) {
        self.content = content()
        self.buttons = buttons()
    }

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            ActionBarScrollView {
                paddedContent
            } bar: {
                buttons
            }
        } else {
            ScrollView {
                paddedContent
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: Theme.Spacing.xs) {
                    buttons
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.top, Theme.Spacing.s)
                .padding(.bottom, Theme.Spacing.s)
                .readableContentWidth()
                // Deckend: Der Inhalt scrollt unter den Knöpfen durch.
                .background(Palette.page)
            }
        }
    }

    private var paddedContent: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .readableContentWidth()
    }
}

/// Seitentitel in `Typo.display`. Nach einem Seitenwechsel geht der VoiceOver-Fokus auf ihn, damit die neue Seite
/// von oben gelesen wird (der Knopf, der den Wechsel ausgelöst hat, ist dann verschwunden).
struct OnboardingTitle: View {
    let text: String
    let focusesOnAppear: Bool

    @AccessibilityFocusState private var isFocused: Bool

    init(_ text: String, focusesOnAppear: Bool) {
        self.text = text
        self.focusesOnAppear = focusesOnAppear
    }

    var body: some View {
        Text(text)
            .font(Typo.display)
            .tracking(Typo.displayTracking)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .accessibilityFocused($isFocused)
            .task {
                guard focusesOnAppear else { return }
                // Kurz warten, bis die Seite eingeblendet ist; sonst verwirft VoiceOver den Fokuswechsel.
                try? await Task.sleep(for: .milliseconds(350))
                isFocused = true
            }
    }
}

/// Einleitungssatz unter dem Titel (`Typo.body`, inkSecondary wie im Mockup S1).
struct OnboardingLead: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(Typo.body)
            .lineSpacing(Typo.bodyLineSpacing)
            .foregroundStyle(Palette.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Runder Zurück-Knopf oben links (ab Seite 2, Bauplan 4.2).
struct OnboardingBackRow: View {
    let onBack: () -> Void

    var body: some View {
        HStack {
            RoundIconButton(systemImage: "chevron.backward", accessibilityLabel: Wording.Onboarding.back, action: onBack)
                .accessibilityIdentifier("onboarding.back")
            Spacer(minLength: 0)
        }
    }
}

/// Seitenpunkte, zentriert über dem Titel.
struct OnboardingPageDots: View {
    let page: OnboardingView.Page

    var body: some View {
        PageDots(count: OnboardingView.Page.allCases.count, current: page.index)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("onboarding.pageDots")
    }
}

/// Hintergrund wie im Mockup: oben ein heller Verlauf, darunter die Seitenfläche.
struct OnboardingBackground: View {
    var body: some View {
        LinearGradient(colors: [Palette.pageGradientTop, Palette.page], startPoint: .top, endPoint: .center)
            .ignoresSafeArea()
    }
}
