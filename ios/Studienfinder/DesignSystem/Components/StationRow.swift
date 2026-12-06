//  StationRow.swift
//  Studienfinder
//
//  Eine Station auf „Mein Weg“ (Bauplan 2.4, 11.2, 11.3). Links die Pfadspalte (88 pt, ab AX 56 pt) mit dem
//  Pfadsegment und dem Stationssymbol, rechts Titel und Statuszeile. Die aktuelle Station steht auf einer Karte mit
//  2-pt-Rahmen in sun und Schatten (nur hell). Die ganze Zeile ist ein Button; jede Zeile zeigt deshalb einen
//  Chevron (Mockup B-3; aktuelle Zeile ink, sonst inkSecondary). Chip „Sie sind hier“ und „Noch n Fragen“ stehen
//  nebeneinander, solange beide ungekürzt passen, sonst untereinander – der Chip wird nie abgeschnitten.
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
                    titleText
                    statusLine
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, Theme.Spacing.m)
                chevron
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

    /// Stationstitel. Ab AX-Größen einzeilig und bei Bedarf etwas kleiner: Die Titel sind einzelne Wörter
    /// („Erkrankung“), die in der schmalen Spalte sonst mitten im Wort umbrächen.
    @ViewBuilder private var titleText: some View {
        let text = Text(title)
            .font(Typo.button)
            .foregroundStyle(Palette.ink)
        if isAX {
            text
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        } else {
            text
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Chevron in jeder Zeile (die ganze Zeile ist tippbar); ab AX-Größen in fester, kleiner Größe mit knappem Rand,
    /// damit Titel und Statuszeile Platz behalten.
    @ViewBuilder private var chevron: some View {
        let color = isCurrent ? Palette.ink : Palette.inkSecondary
        if isAX {
            Image(systemName: "chevron.right")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(color)
                .padding(.leading, Theme.Spacing.xs)
                .padding(.trailing, Theme.Spacing.s)
                .accessibilityHidden(true)
        } else {
            Image(systemName: "chevron.right")
                .font(Typo.meta)
                .foregroundStyle(color)
                .padding(.leading, Theme.Spacing.s)
                .padding(.trailing, Theme.Spacing.l)
                .accessibilityHidden(true)
        }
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
            if isAX {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    hereChip
                    remainingText(remaining)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                // Nebeneinander nur, wenn beide in voller Länge passen; sonst untereinander.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Theme.Spacing.s) {
                        hereChip
                        remainingText(remaining)
                            .fixedSize()
                    }
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        hereChip
                        remainingText(remaining)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        case .open(let detail), .locked(let detail):
            // Ab AX-Größen ohne das kleine Symbol (der Zustand steht im Text „Offen …“), damit Wörter wie
            // „Erkrankung“ in die Zeile passen.
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s6) {
                if !isAX {
                    StationStatusIcon(.open).frame(width: 14, height: 14)
                }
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

    /// Chip „Sie sind hier“ (sun, `Typo.hereChip` onSun). Normal einzeilig in voller Breite (Kapsel); ab AX-Größen
    /// darf er umbrechen, damit er in die schmale Spalte passt, statt abgeschnitten zu werden.
    @ViewBuilder private var hereChip: some View {
        let text = Text(Wording.Components.stationHere)
            .font(Typo.hereChip)
            .foregroundStyle(Palette.onSun)
        if isAX {
            text
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Theme.Spacing.s)
                .padding(.vertical, Theme.Spacing.xxs)
                .background(RoundedRectangle(cornerRadius: Theme.Radius.fictional).fill(Palette.sun))
        } else {
            text
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, Theme.Spacing.s)
                .padding(.vertical, Theme.Spacing.xxs)
                .background(Capsule().fill(Palette.sun))
        }
    }

    private func remainingText(_ remaining: Int) -> some View {
        Text(Wording.Components.remainingQuestions(remaining))
            .font(Typo.meta)
            .foregroundStyle(Palette.inkSecondary)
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
