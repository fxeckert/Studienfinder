//  InfoChip.swift
//  Studienfinder
//
//  Kleiner Hinweis-Chip (Bauplan 2.4): Kapsel card, 1 pt border, Symbol accent, Text inkSecondary.
//  Mehrere Chips stehen in einem `FlowLayout` und brechen von selbst um.

import SwiftUI

struct InfoChip: View {
    let systemImage: String
    let text: String

    @ScaledMetric(relativeTo: .subheadline) private var iconSize: CGFloat = 16

    init(systemImage: String, text: String) {
        self.systemImage = systemImage
        self.text = text
    }

    var body: some View {
        HStack(spacing: Theme.Spacing.s6) {
            Image(systemName: systemImage)
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .accessibilityHidden(true)
            Text(text)
                .font(Typo.chip)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Theme.Spacing.s6)
        .padding(.horizontal, Theme.Spacing.m)
        .background(Capsule().fill(Palette.card))
        .overlay(Capsule().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
        .accessibilityElement(children: .combine)
    }
}

/// Zeilenumbrechendes Layout für Chips: Elemente nebeneinander, bei Platzmangel in die nächste Zeile.
/// Ein Element, das breiter als die Zeile ist, bekommt die volle Breite (und bricht intern um).
struct FlowLayout: Layout {
    var spacing: CGFloat = Theme.Spacing.s

    init(spacing: CGFloat = Theme.Spacing.s) {
        self.spacing = spacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for item in row.items {
                subviews[item.index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Item {
        let index: Int
        let size: CGSize
    }

    private struct Row {
        var items: [Item] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            var size = subviews[index].sizeThatFits(.unspecified)
            if size.width > maxWidth {
                size = subviews[index].sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
            }
            let needed = row.items.isEmpty ? size.width : row.width + spacing + size.width
            if !row.items.isEmpty && needed > maxWidth {
                rows.append(row)
                row = Row()
            }
            row.width = row.items.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.items.append(Item(index: index, size: size))
        }
        if !row.items.isEmpty { rows.append(row) }
        return rows
    }
}
