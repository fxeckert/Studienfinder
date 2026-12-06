//  ListRowLabel.swift
//  Studienfinder
//
//  Label für Listenzeilen in `Button`/`NavigationLink` (Bauplan 2.4, 11.3): Symbol 40, Titel, optionale Unterzeile,
//  optionale Zahl, Chevron; Karte mit 1 pt border, Radius 18, minHeight 56. `isDone == true` zeigt den Haken und
//  meldet „erledigt“. VoiceOver-Label „{Titel}, {countLabel}“ bzw. „{Titel}, {n}“; eine Unterzeile folgt nach einem
//  Punkt, damit sie nicht verloren geht.
//
//  Varianten:
//  • `isLocked: true` – gesperrte Zeile (übernommen aus `Features/Saved/LockedRowLabel`): Fläche `disabledFill`,
//    Text und Symbol `disabledLabel` (7,18:1 hell, 6,20:1 dunkel), ohne Rahmen, Schloss statt Chevron. Die Unterzeile
//    sagt, warum. Der Aufrufer legt das Label in einen deaktivierten Knopf (`Button {} label: { … }.disabled(true)`),
//    dann meldet das System „abgeblendet“.
//  • `showsChevron: false` – nicht tippbare Zeile ohne Chevron (z. B. Antworten im Steckbrief eines Beispiels).
//  Ab AX-Größen (Bauplan 11.2) steht das Symbol mit Zahl und Chevron in einer eigenen Zeile über dem Text, damit
//  Titel und Unterzeile die volle Breite bekommen und nicht mitten im Wort umbrechen („im-portieren“).

import SwiftUI

struct ListRowLabel: View {
    let title: String
    let subtitle: String?
    let count: Int?
    let countLabel: String?
    let symbol: RowSymbol.Kind?
    let systemImage: String?
    let isDone: Bool?
    let isLocked: Bool
    let showsChevron: Bool

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .callout) private var iconSize: CGFloat = 40

    init(title: String, subtitle: String? = nil, count: Int? = nil, countLabel: String? = nil,
         symbol: RowSymbol.Kind? = nil, systemImage: String? = nil, isDone: Bool? = nil,
         isLocked: Bool = false, showsChevron: Bool = true) {
        self.title = title
        self.subtitle = subtitle
        self.count = count
        self.countLabel = countLabel
        self.symbol = symbol
        self.systemImage = systemImage
        self.isDone = isDone
        self.isLocked = isLocked
        self.showsChevron = showsChevron
    }

    private var hasIcon: Bool { symbol != nil || systemImage != nil }
    private var textColor: Color { isLocked ? Palette.disabledLabel : Palette.ink }
    private var secondaryColor: Color { isLocked ? Palette.disabledLabel : Palette.inkSecondary }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        content
            .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.listRow, alignment: .leading)
            .background(shape.fill(isLocked ? Palette.disabledFill : Palette.card))
            .overlay {
                if !isLocked {
                    shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline)
                }
            }
            .contentShape(shape)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityValue(isDone == true ? Wording.Components.rowDone : "")
    }

    @ViewBuilder private var content: some View {
        if dynamicTypeSize.isAccessibilitySize {
            Group {
                if hasIcon {
                    // Symbol oben links, Zahl und Chevron oben rechts; der Text darunter über die volle Breite.
                    VStack(alignment: .leading, spacing: Theme.Spacing.s6) {
                        HStack(spacing: Theme.Spacing.s10) {
                            icon
                            Spacer(minLength: 0)
                            trailing
                        }
                        texts
                    }
                } else {
                    HStack(spacing: Theme.Spacing.s10) {
                        texts
                        trailing
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.s14)
            .padding(.vertical, Theme.Spacing.s10)
        } else {
            HStack(spacing: Theme.Spacing.s10) {
                icon
                texts
                trailing
            }
            .padding(.leading, Theme.Spacing.s)
            .padding(.trailing, Theme.Spacing.s14)
            .padding(.vertical, Theme.Spacing.s6)
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(Typo.cardTitle)
                .foregroundStyle(textColor)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(Typo.secondary)
                    .foregroundStyle(secondaryColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var trailing: some View {
        if isDone == true {
            StationStatusIcon(.done)
                .frame(width: 14, height: 14)
        }
        if let count {
            Text("\(count)")
                .font(Typo.badge)
                .foregroundStyle(textColor)
        }
        if isLocked {
            Image(systemName: "lock.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.disabledLabel)
                .accessibilityHidden(true)
        } else if showsChevron {
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.inkSecondary)
        }
    }

    @ViewBuilder private var icon: some View {
        if let symbol {
            RowSymbol(symbol)
                .frame(width: min(iconSize, 56), height: min(iconSize, 56))
                .opacity(isLocked ? 0.6 : 1)
        } else if let systemImage {
            ZStack {
                Circle().fill(Palette.card)
                Circle().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline)
                Image(systemName: systemImage)
                    .font(.system(size: min(iconSize, 56) * 0.45, weight: .semibold))
                    .foregroundStyle(isLocked ? Palette.disabledLabel : Palette.Illustration.stroke)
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
