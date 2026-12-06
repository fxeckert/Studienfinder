//  OnboardingComponents.swift
//  Studienfinder
//
//  Gemeinsame Bausteine der drei Onboarding-Seiten (Bauplan 4.2, 11.2): Seitengerüst mit scrollendem Inhalt und den
//  Knöpfen unten, Titel, Einleitungssatz, Zurück-Zeile und Hintergrund. Nur Design-System-Komponenten und `Typo`.

import SwiftUI

/// Seitengerüst: Inhalt in einer ScrollView, die Knöpfe unten.
/// Normal stehen die Knöpfe auf der Seitenfläche (fester Aufbau wie im Mockup S1). Ab AX-Größen liegen sie in der
/// unteren Leiste (`ActionBarScrollView`, 11.2); im Querformat mit AX-Größe wandert die Leiste ans Ende des Inhalts.
/// Liegt noch Inhalt unter den Knöpfen (z. B. die dritte Auswahlkarte auf Seite 3), zeigt das Gerüst das an: Der Inhalt
/// blendet über den Knöpfen aus, eine Linie trennt die Knopffläche, und die Scroll-Anzeige blinkt beim Erscheinen auf.
struct OnboardingPageScaffold<Content: View, Buttons: View>: View {
    private let content: Content
    private let buttons: Buttons

    /// Unter den Knöpfen liegt noch nennenswert Inhalt (`hasContentBelow(_:threshold:)`).
    @State private var hasContentBelow = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var fadeHeight: CGFloat = 32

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
            .scrollIndicatorsFlash(onAppear: true)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                // Erst ab mehr als dem unteren Innenabstand plus einer Tippfläche: Ein Textlink, dessen 44-pt-Fläche
                // knapp unter die Knöpfe ragt, ist sichtbar und soll nicht ausgeblendet wirken.
                Self.hasContentBelow(geometry, threshold: Theme.Spacing.xl + Theme.MinHeight.tap)
            } action: { _, isBelow in
                hasContentBelow = isBelow
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: Theme.Spacing.xs) {
                    buttons
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.top, Theme.Spacing.s)
                .padding(.bottom, Theme.Spacing.s)
                .readableContentWidth()
                // Deckend: Der Inhalt scrollt unter den Knöpfen durch.
                .frame(maxWidth: .infinity)
                .background(Palette.page)
                .overlay(alignment: .top) { moreContentHint }
                // Fester Container wie die untere Leiste (BottomActionBar): Die Knöpfe bleiben einzeln erreichbar, und
                // der Hinweis darüber steht nicht als eigenes, beschreibungsloses Element im Barrierefreiheitsbaum
                // (Audit 01–03: „Element has no description“, „Hit area is too small“).
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("onboarding.buttons")
            }
        }
    }

    /// Hinweis auf weiteren Inhalt: Verlauf über den Knöpfen (Inhalt blendet aus) und eine Haarlinie an der Kante.
    /// Rein dekorativ, fängt keine Tipps ab; die Scroll-Anzeige und VoiceOver führen ohnehin zum Rest.
    /// Eine einzige Zeichenfläche statt Verlauf und Linie als eigene Views: Die 0,33 pt hohe Linie und der nach oben
    /// versetzte Verlauf erschienen sonst als Elemente ohne Beschreibung bzw. mit zu kleiner Tippfläche im Audit.
    private var moreContentHint: some View {
        let hairline = Theme.Stroke.hairline
        return Canvas { context, size in
            let fade = CGRect(x: 0, y: 0, width: size.width, height: max(size.height - hairline, 0))
            context.fill(
                Path(fade),
                with: .linearGradient(Gradient(colors: [Palette.page.opacity(0), Palette.page]),
                                      startPoint: CGPoint(x: 0, y: fade.minY), endPoint: CGPoint(x: 0, y: fade.maxY)))
            context.fill(Path(CGRect(x: 0, y: fade.maxY, width: size.width, height: hairline)),
                         with: .color(Palette.border))
        }
        .accessibilityHidden(true)
        .frame(height: fadeHeight + hairline)
        // Der Verlauf liegt über dem Inhalt, die Linie auf der Oberkante der Knopffläche.
        .offset(y: -fadeHeight)
        .opacity(hasContentBelow ? 1 : 0)
        .animation(Motion.standard(reduceMotion), value: hasContentBelow)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Mehr als `threshold` Inhalt liegt unterhalb des sichtbaren Bereichs. `visibleRect` umfasst auch die Fläche unter
    /// den Einschüben (Statusleiste oben, Knöpfe unten); sichtbar ist der Inhalt nur bis zur Oberkante der Knöpfe.
    static func hasContentBelow(_ geometry: ScrollGeometry, threshold: CGFloat) -> Bool {
        let visibleBottom = geometry.visibleRect.maxY - geometry.contentInsets.bottom
        return geometry.contentSize.height - visibleBottom > threshold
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
