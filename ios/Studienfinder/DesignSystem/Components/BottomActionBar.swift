//  BottomActionBar.swift
//  Studienfinder
//
//  Untere Leiste mit Knöpfen (Bauplan 2.4, 11.1, 11.2): Fläche card, 1 pt border oben, Innenabstand 10/16,
//  HStack; ab AX-Größen ein VStack. `ActionBarScrollView` ist der Standard für scrollende Screens mit Leiste:
//  Im Querformat mit AX-Größe steht die Leiste am Ende des Scrollinhalts, damit sie nichts verdeckt.

import SwiftUI

extension View {
    /// Legt die Leiste per `.safeAreaInset(edge: .bottom)` unter den Inhalt.
    func bottomActionBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View {
        let content = bar()
        return safeAreaInset(edge: .bottom, spacing: 0) {
            ActionBar { content }
        }
    }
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

    var body: some View {
        if barScrollsWithContent {
            ScrollView {
                VStack(spacing: 0) {
                    content
                    ActionBar { bar }
                }
            }
        } else {
            ScrollView {
                content
            }
            .bottomActionBar { bar }
        }
    }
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
    }
}
