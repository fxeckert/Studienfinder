//  EmptyStateView.swift
//  Studienfinder
//
//  Leerzustand (Bauplan 2.4): zentriert, Illustration höchstens 160 hoch (ab AX ausgeblendet), Titel, Text und
//  optional ein Primärknopf.

import SwiftUI

struct EmptyStateView<Art: View>: View {
    let title: String
    let text: String?
    let actionTitle: String?
    let action: (() -> Void)?
    private let illustration: Art

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(title: String, text: String?, actionTitle: String? = nil, action: (() -> Void)? = nil,
         @ViewBuilder illustration: () -> Art) {
        self.title = title
        self.text = text
        self.actionTitle = actionTitle
        self.action = action
        self.illustration = illustration()
    }

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            if !dynamicTypeSize.isAccessibilitySize {
                illustration
                    .frame(maxHeight: 160)
                    .accessibilityHidden(true)
            }
            VStack(spacing: Theme.Spacing.s) {
                Text(title)
                    .font(Typo.answerTitle)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                if let text, !text.isEmpty {
                    Text(text)
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.inkSecondary)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .buttonStyle(.primary)
            }
        }
        .padding(Theme.Spacing.xl)
        .frame(maxWidth: .infinity)
    }
}
