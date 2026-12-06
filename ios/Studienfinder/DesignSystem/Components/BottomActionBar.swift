//  BottomActionBar.swift
//  Studienfinder
//
//  Untere Leiste mit Knöpfen (Bauplan 2.4, 11.1, 11.2): Fläche card, 1 pt border oben, Innenabstand 10/16,
//  HStack; ab AX-Größen ein VStack. `ActionBarScrollView` ist der Standard für scrollende Screens mit Leiste.
//
//  Die Leiste steht **unter** dem Inhalt (VStack), nicht über ihm (`.safeAreaInset`; übernommen aus der lokalen
//  Variante `PathBarScrollView`): Zeilen, die hinter der Leiste lägen, sind abgeschnitten statt verdeckt. VoiceOver
//  und UI-Tests halten sie nicht für sichtbar, und ein Tipp auf eine Zeile trifft nie die Leiste.
//
//  Regeln je Lage:
//  • Normal: Inhalt scrollt, Leiste fest am unteren Rand.
//  • Querformat (kompakte Höhe) mit AX-Größe: die ganze Leiste steht am Ende des Scrollinhalts.
//  • Hochkant ab AX5: Die Leiste bleibt kompakt. Knöpfe, die mit `.actionBarSecondary()` markiert sind, wandern als
//    Zeile ans Ende des Scrollinhalts; in der festen Leiste bleibt nur der Hauptknopf. Die Markierung wirkt nur an
//    direkten Kindern des `bar`-Builders (nicht in einem eigenen Stack). Ohne Markierung bleibt die Leiste wie sie ist.

import SwiftUI

extension View {
    /// Stellt die Leiste unter diesen Inhalt (VStack). Für scrollende Screens `ActionBarScrollView` nehmen.
    func bottomActionBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        let content = bar()
        return VStack(spacing: 0) {
            self
            ActionBar { content }
        }
    }

    /// Markiert eine Zweitaktion der unteren Leiste: Hochkant ab AX5 steht sie als Zeile am Ende des Scrollinhalts
    /// statt in der Leiste (`ActionBarScrollView`). Sonst ohne Wirkung. Nur an direkten Kindern des `bar`-Builders.
    func actionBarSecondary() -> some View {
        containerValue(\.actionBarPlacement, .secondary)
    }
}

/// Platz einer Aktion der unteren Leiste (`actionBarSecondary()`).
enum ActionBarPlacement: Hashable, Sendable {
    case bar
    case secondary
}

extension ContainerValues {
    @Entry var actionBarPlacement: ActionBarPlacement = .bar
}

struct ActionBarScrollView<Content: View, Bar: View>: View {
    private let content: Content
    private let bar: Bar

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(@ViewBuilder content: () -> Content, @ViewBuilder bar: () -> Bar) {
        self.content = content()
        self.bar = bar()
    }

    /// Querformat (kompakte Höhe) mit AX-Größe: Leiste ans Ende des Inhalts.
    private var barScrollsWithContent: Bool {
        verticalSizeClass == .compact && dynamicTypeSize.isAccessibilitySize
    }

    /// Hochkant ab AX5: Zweitaktionen wandern ans Ende des Inhalts.
    private var movesSecondaryActions: Bool {
        verticalSizeClass != .compact && dynamicTypeSize >= ActionBarLayoutRule.compactBarSize
    }

    var body: some View {
        if barScrollsWithContent {
            ScrollView {
                VStack(spacing: 0) {
                    content
                    ActionBar { bar }
                }
            }
        } else if movesSecondaryActions {
            Group(subviews: bar) { actions in
                let pinned = actions.filter { $0.containerValues.actionBarPlacement != .secondary }
                let moved = actions.filter { $0.containerValues.actionBarPlacement == .secondary }
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: 0) {
                            content
                            if !moved.isEmpty {
                                VStack(spacing: Theme.Spacing.s10) {
                                    ForEach(moved) { $0 }
                                }
                                .padding(.horizontal, Theme.Spacing.l)
                                .padding(.vertical, Theme.Spacing.s10)
                                .frame(maxWidth: .infinity)
                            }
                        }
                    }
                    if !pinned.isEmpty {
                        ActionBar {
                            ForEach(pinned) { $0 }
                        }
                    }
                }
            }
        } else {
            VStack(spacing: 0) {
                ScrollView {
                    content
                }
                ActionBar { bar }
            }
        }
    }
}

/// Schwelle der kompakten Leiste (testbar ohne UI).
enum ActionBarLayoutRule {
    /// Ab dieser Schriftgröße (hochkant) bleibt nur der Hauptknopf in der festen Leiste.
    static let compactBarSize: DynamicTypeSize = .accessibility5
}

/// Die Leiste selbst.
private struct ActionBar<Content: View>: View {
    private let content: Content

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Theme.Spacing.s10))
            : AnyLayout(HStackLayout(spacing: Theme.Spacing.s10))
        layout {
            content
        }
        .padding(.vertical, Theme.Spacing.s10)
        .padding(.horizontal, Theme.Spacing.l)
        .frame(maxWidth: .infinity)
        .background(Palette.card)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Palette.border)
                .frame(height: Theme.Stroke.hairline)
        }
        // Container ohne eigenes Label: Die Knöpfe bleiben einzeln erreichbar. Die ID nutzt das Barrierefreiheits-Audit
        // der ScreenshotTests, um Befunde an der Leiste zu erkennen (Bauplan 11.4).
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("actionBar")
    }
}
