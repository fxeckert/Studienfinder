//  ListRowLabel.swift
//  Studienfinder
//
//  Label für Listenzeilen in `Button`/`NavigationLink` (Bauplan 2.4, 11.3): Symbol 40, Titel, optionale Unterzeile,
//  optionale Zahl, Chevron; Karte mit 1 pt border, Radius 18, minHeight 56. `isDone == true` zeigt den Haken und
//  meldet „erledigt“. VoiceOver-Label „{Titel}, {countLabel}“ bzw. „{Titel}, {n}“; eine Unterzeile folgt nach einem
//  Punkt, damit sie nicht verloren geht.

import SwiftUI

struct ListRowLabel: View {
    let title: String
    let subtitle: String?
    let count: Int?
    let countLabel: String?
    let symbol: RowSymbol.Kind?
    let systemImage: String?
    let isDone: Bool?

    @ScaledMetric(relativeTo: .callout) private var iconSize: CGFloat = 40

    init(title: String, subtitle: String? = nil, count: Int? = nil, countLabel: String? = nil,
         symbol: RowSymbol.Kind? = nil, systemImage: String? = nil, isDone: Bool? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.count = count
        self.countLabel = countLabel
        self.symbol = symbol
        self.systemImage = systemImage
        self.isDone = isDone
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        HStack(spacing: Theme.Spacing.s10) {
            icon
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if isDone == true {
                StationStatusIcon(.done)
                    .frame(width: 14, height: 14)
            }
            if let count {
                Text("\(count)")
                    .font(Typo.badge)
                    .foregroundStyle(Palette.ink)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.inkSecondary)
        }
        .padding(.leading, Theme.Spacing.s)
        .padding(.trailing, Theme.Spacing.s14)
        .padding(.vertical, Theme.Spacing.s6)
        .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.listRow, alignment: .leading)
        .background(shape.fill(Palette.card))
        .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityValue(isDone == true ? Wording.Components.rowDone : "")
    }

    @ViewBuilder private var icon: some View {
        if let symbol {
            RowSymbol(symbol)
                .frame(width: min(iconSize, 56), height: min(iconSize, 56))
        } else if let systemImage {
            ZStack {
                Circle().fill(Palette.card)
                Circle().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline)
                Image(systemName: systemImage)
                    .font(.system(size: min(iconSize, 56) * 0.45, weight: .semibold))
                    .foregroundStyle(Palette.Illustration.stroke)
            }
            .frame(width: min(iconSize, 56), height: min(iconSize, 56))
            .accessibilityHidden(true)
        }
    }

    private var accessibilityText: String {
        var text = title
        if let countLabel, !countLabel.isEmpty {
            text += ", \(countLabel)"
        } else if let count {
            text += ", \(count)"
        }
        if let subtitle, !subtitle.isEmpty {
            text += ". \(subtitle)"
        }
        return text
    }
}
