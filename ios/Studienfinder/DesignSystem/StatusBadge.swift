//  StatusBadge.swift
//  Studienfinder
//
//  Status display: always symbol + text, with a VoiceOver label. Never show `MatchStatus.labelDE` in the UI –
//  the app uses only the three status names of the wording guide. Status is neutral (Bauplan 2.1 rule 2, 2.4):
//  no green/orange/red, symbols and colour are the same weight for all three sections.

import SwiftUI
import StudienfinderCore

// MARK: - Result sections

/// The three visible result sections (spec 5.3). Maps the five engine statuses onto the wording guide.
enum ResultSection: CaseIterable, Hashable, Sendable {
    /// `eligible` and `possiblyEligible` → „Möglicherweise passend“
    case possible
    /// `notEligible` and `diagnosisMismatch` → „Wahrscheinlich nicht passend“ (always with reason)
    case unlikely
    /// `areaMismatch` → „Anderer Krankheitsbereich“ (collapsed by default)
    case otherArea

    init(_ status: MatchStatus) {
        switch status {
        case .eligible, .possiblyEligible: self = .possible
        case .notEligible, .diagnosisMismatch: self = .unlikely
        case .areaMismatch: self = .otherArea
        }
    }

    var title: String {
        switch self {
        case .possible: Wording.Status.possible
        case .unlikely: Wording.Status.unlikely
        case .otherArea: Wording.Status.otherArea
        }
    }

    var explanation: String {
        switch self {
        case .possible: Wording.Status.possibleExplanation
        case .unlikely: Wording.Status.unlikelyExplanation
        case .otherArea: Wording.Status.otherAreaExplanation
        }
    }

    /// Neutral SF Symbol (for places that cannot draw `SectionStatusSymbol`).
    var systemImage: String {
        switch self {
        case .possible: "doc.text.magnifyingglass"
        case .unlikely: "minus.circle"
        case .otherArea: "map"
        }
    }

    /// Same neutral colour for all sections.
    var color: Color { Palette.ink }

    /// Drawn symbol of the section (`SectionStatusSymbol`, Bauplan 3.3 D8).
    var symbolKind: SectionStatusSymbol.Kind {
        switch self {
        case .possible: .lens
        case .unlikely: .minus
        case .otherArea: .map
        }
    }
}

// MARK: - Trial status badge

/// Trial-level status: symbol + text + VoiceOver label ("Status: Möglicherweise passend").
struct StatusBadge: View {
    let section: ResultSection

    init(status: MatchStatus) {
        self.section = ResultSection(status)
    }

    init(section: ResultSection) {
        self.section = section
    }

    /// Neutral like `StatusChip` (Bauplan 2.4); the API stays for existing callers.
    var body: some View {
        StatusChip(section: section)
    }
}

// MARK: - Criterion badge

/// Criterion-level result: „Kriterium erfüllt / nicht erfüllt / offen“. Show the reason next to it.
/// Glyphs from `CriteriaTileSymbol` (tick / minus / question mark on a document), neutral colours (Bauplan 2.4).
struct CriterionBadge: View {
    let met: TV

    @ScaledMetric(relativeTo: .subheadline) private var symbolSize: CGFloat = 20

    var body: some View {
        HStack(spacing: Theme.Spacing.s6) {
            CriteriaTileSymbol(Self.tileKind(for: met))
                .frame(width: symbolSize, height: symbolSize)
            Text(Self.title(for: met))
                .font(Typo.meta)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Theme.Spacing.xs)
        .padding(.leading, Theme.Spacing.s6)
        .padding(.trailing, Theme.Spacing.s10)
        .background(Capsule().fill(Palette.card))
        .overlay(Capsule().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Self.title(for: met))
    }

    static func title(for met: TV) -> String {
        switch met {
        case .true: Wording.Criterion.met
        case .false: Wording.Criterion.notMet
        case .unknown: Wording.Criterion.open
        }
    }

    /// Tile kind of a criterion result (`CriteriaTiles`, `CriteriaTileSymbol`).
    static func tileKind(for met: TV) -> CriterionTileKind {
        switch met {
        case .true: .met
        case .false: .notMet
        case .unknown: .open
        }
    }

    /// Neutral SF Symbol for places that cannot draw `CriteriaTileSymbol`.
    static func systemImage(for met: TV) -> String {
        switch met {
        case .true: "checkmark.circle"
        case .false: "minus.circle"
        case .unknown: "questionmark.circle"
        }
    }

    /// Same neutral colour for all results.
    static func color(for met: TV) -> Color {
        Palette.ink
    }
}

// MARK: - Mandatory disclaimer

/// Mandatory notices of a page (spec section 1): the full `MandatoryNoticeBanner` (eligibility only by the centre,
/// data date, "Von KI aufbereitet – maßgeblich ist der Originaltext"; tap → all notices) and below it the error hint.
/// Fallback for Info and Methodik (Bauplan 2.4); the API stays.
struct DisclaimerFooter: View {
    let dataAsOf: CalendarDate?
    var showsErrorHint: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            MandatoryNoticeBanner(dataAsOf: dataAsOf)
            if showsErrorHint {
                Label {
                    Text(Wording.errorHint)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.bubble")
                        .accessibilityHidden(true)
                }
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textCase(nil)
    }
}
