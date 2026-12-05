//  PathBarScrollView.swift
//  Studienfinder
//
//  Lokale Variante von `ActionBarScrollView` (DesignSystem) für „Mein Weg“ und den Steckbrief: Die Leiste steht
//  unter dem Scrollbereich statt über ihm (VStack statt `.safeAreaInset`). Zeilen, die hinter der Leiste lägen, sind
//  so abgeschnitten statt verdeckt: VoiceOver und UI-Tests halten sie nicht für sichtbar, und ein Tipp auf eine Zeile
//  trifft nie die Leiste. Aussehen wie das Original (Fläche card, Haarlinie oben, Innenabstand 10/16, ab AX-Größen
//  untereinander); im Querformat mit AX-Größe steht die Leiste am Ende des Inhalts.

import SwiftUI

struct PathBarScrollView<Content: View, Bar: View>: View {
    private let content: Content
    private let bar: Bar

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(@ViewBuilder content: () -> Content, @ViewBuilder bar: () -> Bar) {
        self.content = content()
        self.bar = bar()
    }

    private var barScrollsWithContent: Bool {
        verticalSizeClass == .compact && dynamicTypeSize.isAccessibilitySize
    }

    var body: some View {
        if barScrollsWithContent {
            ScrollView {
                VStack(spacing: 0) {
                    content
                    PathActionBar { bar }
                }
            }
        } else {
            VStack(spacing: 0) {
                ScrollView {
                    content
                }
                PathActionBar { bar }
            }
        }
    }
}

private struct PathActionBar<Content: View>: View {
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
    }
}
