//  StationRow.swift
//  Studienfinder
//
//  Eine Station auf „Mein Weg“ (Bauplan 2.4, 11.2, 11.3). Links die Pfadspalte (88 pt, ab AX 56 pt) mit dem
//  Pfadsegment und dem Stationssymbol, rechts Titel und Statuszeile. Die aktuelle Station steht auf einer Karte mit
//  2-pt-Rahmen in sun und Schatten (nur hell). Die ganze Zeile ist ein Button.
//  VoiceOver: Label „Station {Titel}“, Wert = Statuszeile, Hinweis „Öffnet den Steckbrief“.

import SwiftUI

struct StationRow: View {
    enum State: Equatable {
        case done
        case current(remaining: Int)
        case open(detail: String)
        case locked(detail: String)
        case example
    }

    enum Position { case first, middle, last }

    let title: String
    let glyph: StationIcon.Glyph
    let state: State
    let position: Position
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .headline) private var iconSize: CGFloat = 56

    init(title: String, glyph: StationIcon.Glyph, state: StationRow.State, position: StationRow.Position,
         action: @escaping () -> Void) {
        self.title = title
        self.glyph = glyph
        self.state = state
        self.position = position
        self.action = action
    }

    private var isCurrent: Bool {
        if case .current = state { return true }
        return false
    }

    private var isAX: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 0) {
                pathColumn
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(title)
                        .font(Typo.button)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    statusLine
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Theme.Spacing.m)
                if isCurrent {
                    Image(systemName: "chevron.right")
                        .font(Typo.meta)
                        .foregroundStyle(Palette.ink)
                        .padding(.trailing, Theme.Spacing.l)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: Theme.MinHeight.station)
            .background { currentBackground }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Wording.Components.station(title))
        .accessibilityValue(accessibilityValue)
        .accessibilityHint(Wording.Components.stationHint)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: Pfadspalte

    private var columnWidth: CGFloat { isAX ? 56 : 88 }

    private var iconState: StationIcon.State {
        switch state {
        case .done, .example: .done
        case .current: .current
        case .open, .locked: .open
        }
    }

    private var pathColumn: some View {
        ZStack {
            segment
            StationIcon(glyph, state: iconState)
                .frame(width: min(iconSize, isAX ? 48 : 72), height: min(iconSize, isAX ? 48 : 72))
        }
        .frame(width: columnWidth)
        .frame(maxHeight: .infinity)
        .accessibilityHidden(true)
    }

    /// Bis zur aktuellen Station erledigt (teal), danach offen. Die aktuelle Zeile ist oben erledigt, unten offen.
    @ViewBuilder private var segment: some View {
        switch state {
        case .done, .example:
            PathColumnSegment(position: position, isDone: true)
        case .open, .locked:
            PathColumnSegment(position: position, isDone: false)
        case .current:
            ZStack {
                PathColumnSegment(position: position, isDone: false)
                PathColumnSegment(position: position, isDone: true)
                    .mask {
                        VStack(spacing: 0) {
                            Rectangle()
                            Color.clear
                        }
                    }
            }
        }
    }

    // MARK: Statuszeile

    @ViewBuilder private var statusLine: some View {
        switch state {
        case .done:
            HStack(spacing: Theme.Spacing.s6) {
                StationStatusIcon(.done).frame(width: 14, height: 14)
                Text(Wording.Components.stationDone)
            }
            .font(Typo.meta)
            .foregroundStyle(Palette.doneText)
        case .current(let remaining):
            let layout = isAX ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.xs))
                              : AnyLayout(HStackLayout(spacing: Theme.Spacing.s))
            layout {
                Text(Wording.Components.stationHere)
                    .font(Typo.hereChip)
                    .foregroundStyle(Palette.onSun)
                    .padding(.horizontal, Theme.Spacing.s)
                    .padding(.vertical, Theme.Spacing.xxs)
                    .background(Capsule().fill(Palette.sun))
                Text(Wording.Components.remainingQuestions(remaining))
                    .font(Typo.meta)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        case .open(let detail), .locked(let detail):
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s6) {
                StationStatusIcon(.open).frame(width: 14, height: 14)
                Text(Wording.Components.stationOpen(detail))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(Typo.meta)
            .foregroundStyle(Palette.inkSecondary)
        case .example:
            Text(Wording.Components.stationExample)
                .font(Typo.fictional)
                .tracking(Typo.fictionalTracking)
                .foregroundStyle(Palette.ink)
                .padding(.horizontal, Theme.Spacing.s)
                .padding(.vertical, Theme.Spacing.xxs)
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.Radius.fictional)
                        .strokeBorder(Palette.ink, style: StrokeStyle(lineWidth: Theme.Stroke.hairline, dash: [4, 3]))
                }
        }
    }

    @ViewBuilder private var currentBackground: some View {
        if isCurrent {
            let shape = RoundedRectangle(cornerRadius: Theme.Radius.station)
            shape.fill(Palette.card)
                .overlay(shape.strokeBorder(Palette.sun, lineWidth: Theme.Stroke.answer))
                .shadow(color: colorScheme == .dark ? .clear : Palette.ink.opacity(0.08), radius: 7, x: 0, y: 4)
        }
    }

    private var accessibilityValue: String {
        switch state {
        case .done: Wording.Components.stationDone
        case .current(let remaining): Wording.Components.stationHereValue(remaining: remaining)
        case .open(let detail), .locked(let detail): Wording.Components.stationOpenValue(detail)
        case .example: Wording.Components.stationExample
        }
    }
}
