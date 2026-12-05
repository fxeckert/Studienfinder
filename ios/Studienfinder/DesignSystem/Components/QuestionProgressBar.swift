//  QuestionProgressBar.swift
//  Studienfinder
//
//  Fortschritt innerhalb der aktuellen Station (Bauplan 2.4, A5): Knoten je Frage, darunter das Label,
//  z. B. „Station Befunde · Frage 2 von 4“. `current` ist 0-basiert. Bis 8 Fragen Knoten (erledigt teal mit Haken,
//  aktuell sun mit Ring, offen gestrichelt), darüber eine durchgehende Spur mit nur dem aktuellen Knoten.
//  Die Grafik ist dekorativ; VoiceOver liest ein Element mit dem Label (Bauplan 11.1).

import SwiftUI

struct QuestionProgressBar: View {
    let total: Int
    let current: Int
    let label: String

    init(total: Int, current: Int, label: String) {
        self.total = total
        self.current = current
        self.label = label
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s6) {
            Canvas { context, size in
                draw(in: &context, size: size)
            }
            .frame(height: 30)
            .frame(maxWidth: .infinity)
            .accessibilityHidden(true)

            Text(label)
                .font(Typo.meta)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label.replacingOccurrences(of: " · ", with: ", "))
    }

    /// x-Position des Knotens `index`: 15 + i·(w − 30)/(n − 1); bei einer einzigen Frage mittig.
    static func nodeX(index: Int, total: Int, width: CGFloat) -> CGFloat {
        guard total > 1 else { return width / 2 }
        return 15 + CGFloat(index) * (width - 30) / CGFloat(total - 1)
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        guard total > 0 else { return }
        let y = size.height / 2
        let index = min(max(current, 0), total - 1)
        let first = Self.nodeX(index: 0, total: total, width: size.width)
        let last = Self.nodeX(index: total - 1, total: total, width: size.width)
        let here: CGFloat = total > 8
            ? first + (last - first) * CGFloat(index) / CGFloat(max(total - 1, 1))
            : Self.nodeX(index: index, total: total, width: size.width)

        var track = Path()
        track.move(to: CGPoint(x: first, y: y))
        track.addLine(to: CGPoint(x: last, y: y))
        context.stroke(track, with: .color(Palette.track),
                       style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: total > 8 ? [] : [4, 6]))

        if here > first {
            var done = Path()
            done.move(to: CGPoint(x: first, y: y))
            done.addLine(to: CGPoint(x: here, y: y))
            context.stroke(done, with: .color(Palette.teal), style: StrokeStyle(lineWidth: 4, lineCap: .round))
        }

        if total <= 8 {
            for i in 0..<total where i != index {
                let x = Self.nodeX(index: i, total: total, width: size.width)
                if i < index {
                    context.circle(x, y, 11, Palette.teal)
                    context.stroke(
                        svg: "M\(x - 4.5) \(y)L\(x - 1.5) \(y + 3)L\(x + 4.5) \(y - 3.5)",
                        Palette.onTeal, width: 2.2
                    )
                } else {
                    context.circle(x, y, 10, Palette.card)
                    context.ring(x, y, 10, Palette.ring, width: 2, dash: [4, 4])
                }
            }
        }
        context.circle(here, y, 13, Palette.sun)
        context.ring(here, y, 13, Palette.ink, width: 2)
        context.circle(here, y, 4, Palette.Illustration.inkOnLight)
    }
}
