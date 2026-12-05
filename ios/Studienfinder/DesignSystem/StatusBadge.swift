//  StatusBadge.swift
//  Studienfinder
//
//  Status display: always symbol + text, with a VoiceOver label. Never show `MatchStatus.labelDE` in the UI –
//  the app uses only the three status names of the wording guide.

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

    var systemImage: String {
        switch self {
        case .possible: "checkmark.circle"
        case .unlikely: "xmark.circle"
        case .otherArea: "arrow.triangle.branch"
        }
    }

    var color: Color {
        switch self {
        case .possible: Theme.Colors.possible
        case .unlikely: Theme.Colors.unlikely
        case .otherArea: Theme.Colors.otherArea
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

    var body: some View {
        BadgeLabel(text: section.title, systemImage: section.systemImage, color: section.color)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Status: \(section.title)")
    }
}

// MARK: - Criterion badge

/// Criterion-level result: „Kriterium erfüllt / nicht erfüllt / offen“. Show the reason next to it.
struct CriterionBadge: View {
    let met: TV

    var body: some View {
        BadgeLabel(text: Self.title(for: met), systemImage: Self.systemImage(for: met), color: Self.color(for: met))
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

    static func systemImage(for met: TV) -> String {
        switch met {
        case .true: "checkmark.circle.fill"
        case .false: "xmark.circle.fill"
        case .unknown: "questionmark.circle.fill"
        }
    }

    static func color(for met: TV) -> Color {
        switch met {
        case .true: Theme.Colors.possible
        case .false: Theme.Colors.unlikely
        case .unknown: Theme.Colors.open
        }
    }
}

/// Shared visual of both badges. Wraps at large Dynamic Type sizes instead of truncating.
private struct BadgeLabel: View {
    let text: String
    let systemImage: String
    let color: Color

    var body: some View {
        Label {
            Text(text)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(color)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, Theme.Spacing.s + 2)
        .padding(.vertical, Theme.Spacing.xs)
        .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(color.opacity(0.35), lineWidth: 1)
        }
    }
}

// MARK: - Mandatory disclaimer

/// The three mandatory notices of every result and detail page (spec section 1):
/// data date, "Von KI aufbereitet – maßgeblich ist der Originaltext", "Die Eignung prüft nur das Studienzentrum".
struct DisclaimerFooter: View {
    let dataAsOf: CalendarDate?
    var showsErrorHint: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            row(Wording.dataAsOf(dataAsOf), systemImage: "calendar")
            row(Wording.aiProcessed, systemImage: "doc.text.magnifyingglass")
            row(Wording.eligibilityOnlyByCenter, systemImage: "building.2")
            if showsErrorHint {
                row(Wording.errorHint, systemImage: "exclamationmark.bubble")
            }
        }
        .font(.footnote)
        .foregroundStyle(Theme.Colors.secondaryText)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func row(_ text: String, systemImage: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
        }
    }
}
