//  CriteriaTiles.swift
//  Studienfinder
//
//  Drei gleich gewichtete Kacheln „offen“ / „erfüllt“ / „nicht erfüllt“ (Bauplan 2.4, 11.2, 11.3). Alle drei
//  sehen gleich aus, keine Statusfarbe. Ab AX-Größen untereinander als Zeilen. Mit `onSelect` ist jede Kachel ein
//  Button (Hinweis „Zeigt diese Kriterien“). Darüber die Überschrift „Kriterien nach Ihren Angaben“.

import SwiftUI

struct CriteriaCounts: Equatable {
    var open: Int
    var met: Int
    var notMet: Int

    func count(_ kind: CriterionTileKind) -> Int {
        switch kind {
        case .open: open
        case .met: met
        case .notMet: notMet
        }
    }
}

enum CriterionTileKind: String, CaseIterable, Hashable {
    case open, met, notMet

    /// Kachel-Label „offen“, „erfüllt“, „nicht erfüllt“.
    var label: String {
        switch self {
        case .open: Wording.Components.tileOpen
        case .met: Wording.Components.tileMet
        case .notMet: Wording.Components.tileNotMet
        }
    }

    /// VoiceOver „6 Kriterien offen“, „1 Kriterium erfüllt“ …
    func accessibilityLabel(count: Int) -> String {
        switch self {
        case .open: Wording.Components.criteriaOpen(count)
        case .met: Wording.Components.criteriaMet(count)
        case .notMet: Wording.Components.criteriaNotMet(count)
        }
    }
}

struct CriteriaTiles: View {
    let counts: CriteriaCounts
    let onSelect: ((CriterionTileKind) -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(counts: CriteriaCounts, onSelect: ((CriterionTileKind) -> Void)? = nil) {
        self.counts = counts
        self.onSelect = onSelect
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(Wording.Components.criteriaHeader)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: Theme.Spacing.s))
                : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Spacing.s))
            layout {
                ForEach(CriterionTileKind.allCases, id: \.self) { kind in
                    tile(kind)
                }
            }
        }
    }

    @ViewBuilder private func tile(_ kind: CriterionTileKind) -> some View {
        let count = counts.count(kind)
        if let onSelect {
            Button {
                onSelect(kind)
            } label: {
                CriteriaTile(kind: kind, count: count)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(kind.accessibilityLabel(count: count))
            .accessibilityHint(Wording.Components.tileHint)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("trial.tile.\(kind.rawValue)")
        } else {
            CriteriaTile(kind: kind, count: count)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(kind.accessibilityLabel(count: count))
                .accessibilityIdentifier("trial.tile.\(kind.rawValue)")
        }
    }
}

private struct CriteriaTile: View {
    let kind: CriterionTileKind
    let count: Int

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title2) private var symbolSize: CGFloat = 24

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: Theme.Spacing.s10) {
                    symbol
                    number
                    label
                    Spacer(minLength: 0)
                }
            } else {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    HStack(spacing: Theme.Spacing.s6) {
                        symbol
                        number
                    }
                    label
                }
            }
        }
        .padding(Theme.Spacing.s10)
        .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.tile, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.bar).fill(Palette.tile))
        .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.bar))
    }

    private var symbol: some View {
        CriteriaTileSymbol(kind)
            .frame(width: min(symbolSize, 40), height: min(symbolSize, 40))
    }

    private var number: some View {
        Text("\(count)")
            .font(Typo.tileNumber)
            .foregroundStyle(Palette.ink)
    }

    private var label: some View {
        Text(kind.label)
            .font(Typo.meta)
            .foregroundStyle(Palette.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}
