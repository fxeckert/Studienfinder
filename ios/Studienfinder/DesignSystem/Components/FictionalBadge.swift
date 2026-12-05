//  FictionalBadge.swift
//  Studienfinder
//
//  „FIKTIV“-Marke mit gestricheltem Rahmen und optionaler Personenzeile (Bauplan 2.4, 4.5, 11.3).
//  VoiceOver: „Fiktives Beispielprofil – keine echten Patientendaten. {Personenzeile}“.

import SwiftUI

struct FictionalBadge: View {
    let personLine: String?

    init(personLine: String? = nil) {
        self.personLine = personLine
    }

    var body: some View {
        HStack(spacing: Theme.Spacing.s) {
            Text(Wording.Example.fictionalBadge)
                .font(Typo.fictional)
                .tracking(Typo.fictionalTracking)
                .foregroundStyle(Palette.ink)
                .padding(.vertical, Theme.Spacing.xxs)
                .padding(.horizontal, Theme.Spacing.s)
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.fictional)
                        .strokeBorder(Palette.ink, style: StrokeStyle(lineWidth: Theme.Stroke.fictional, dash: [4, 3]))
                }
                .fixedSize()
            if let personLine, !personLine.isEmpty {
                Text(personLine)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Wording.Example.badgeAccessibilityLabel(personLine: personLine))
    }
}
