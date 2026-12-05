//  StartOwnProfileButton.swift
//  Studienfinder
//
//  „Eigenes Profil anlegen“ mit Rückfrage; schließt das fiktive Beispielprofil (Bauplan 2.4). Verschoben aus
//  Features/Profile/Views/ProfileComponents.swift; Logik, Rückfrage und ID `profile.startOwnProfile` bleiben.
//  Braucht das `AppModel` (Ausnahme von der Regel „keine Komponente liest Daten selbst“).

import SwiftUI

struct StartOwnProfileButton: View {
    enum Style { case secondary, primary, primaryBar, ctaCard }

    let model: AppModel
    let style: Style

    @State private var isConfirming = false

    init(model: AppModel, style: StartOwnProfileButton.Style = .secondary) {
        self.model = model
        self.style = style
    }

    var body: some View {
        button
            .accessibilityIdentifier("profile.startOwnProfile")
            .confirmationDialog(Wording.StartOwnProfile.confirmTitle, isPresented: $isConfirming,
                                titleVisibility: .visible) {
                Button(Wording.StartOwnProfile.title) {
                    Task { await model.startOwnProfile() }
                }
                Button(Wording.StartOwnProfile.cancel, role: .cancel) {}
            } message: {
                Text(Wording.StartOwnProfile.message)
            }
    }

    @ViewBuilder private var button: some View {
        switch style {
        case .secondary:
            Button(Wording.StartOwnProfile.title) { isConfirming = true }
                .buttonStyle(.secondaryFullWidth)
        case .primary:
            Button(Wording.StartOwnProfile.title) { isConfirming = true }
                .buttonStyle(.primary)
        case .primaryBar:
            Button(Wording.StartOwnProfile.title) { isConfirming = true }
                .buttonStyle(.primaryBar)
        case .ctaCard:
            Button {
                isConfirming = true
            } label: {
                CTACardLabel()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Wording.StartOwnProfile.title)
        }
    }
}

/// Karte mit kleiner Szene: Fläche pictoTile, Radius 18, minHeight 64, Text accent, Chevron.
private struct CTACardLabel: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        HStack(spacing: Theme.Spacing.m) {
            if !dynamicTypeSize.isAccessibilitySize {
                CTAScene()
                    .frame(width: 64, height: 52)
            }
            Text(Wording.StartOwnProfile.title)
                .font(Typo.button)
                .foregroundStyle(Palette.accent)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(Typo.button)
                .foregroundStyle(Palette.accent)
                .accessibilityHidden(true)
        }
        .padding(.top, Theme.Spacing.s6)
        .padding(.bottom, Theme.Spacing.s6)
        .padding(.leading, Theme.Spacing.s6)
        .padding(.trailing, Theme.Spacing.s14)
        .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.cta, alignment: .leading)
        .background(shape.fill(Palette.pictoTile))
        .contentShape(shape)
    }
}
