//  StationDoneView.swift
//  Studienfinder
//
//  Nach der letzten Frage einer Station im Fluss-Modus (Bauplan 5.3, R13): Szene, „Station {Titel} erledigt“,
//  „Ihre Angaben sind gespeichert.“, Erfolgs-Haptik (nicht mit „Bewegung reduzieren“), „Weiter zu {nächste Station}“
//  und „Zu Mein Weg“. Bei 5 von 5: „Alle Stationen erledigt“ (`station == nil`). Sonderfall Erkrankung ohne
//  Grunderkrankung: „Erkrankung noch offen“, keine Haptik. Keine Belohnung, kein Hinweis auf Ergebnisse.
//  Szene mit D16-Animation (Overlay): Das Wegstück bis zum erledigten Knoten füllt sich, danach zeichnet sich der
//  Haken; mit „Bewegung reduzieren“ steht sofort der Endzustand. Der Inhalt steht hochkant vertikal mittig; ab
//  AX-Größen und im Querformat oben ausgerichtet und scrollbar. Keine weitere Fortschrittsanzeige.
//  IDs: `stationDone.view`, `stationDone.next`, `stationDone.toPath`, `stationDone.enterDisease`.

import SwiftUI
import StudienfinderCore

struct StationDoneView: View {
    let model: AppModel
    let controller: PathFlowController
    /// nil = alle Stationen erledigt
    let station: PathStation?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var hasAppeared = false

    /// Hochkant ohne AX-Größe passt der Inhalt sicher in den sichtbaren Bereich und steht mittig.
    private var centersContent: Bool {
        verticalSizeClass != .compact && !dynamicTypeSize.isAccessibilitySize
    }

    var body: some View {
        let progress = PathFlowController.context(of: model).map { PathProgress(context: $0, isExample: false) }
        let isDiseaseOpen = station == .disease && progress.map { !($0.station(.disease)?.isDone ?? false) } == true
        let isAllDone = station == nil || progress?.completedCount == PathStation.allCases.count
        let next: PathStation? = progress.flatMap { PathNavigator.nextStation(after: station ?? .home, progress: $0) }

        ActionBarScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                if !isDiseaseOpen, !dynamicTypeSize.isAccessibilitySize {
                    StationDoneScene()
                        .overlay { StationDoneAnimation() }
                        .frame(maxWidth: .infinity)
                        .frame(maxHeight: 220)
                        .accessibilityHidden(true)
                }
                Text(title(isDiseaseOpen: isDiseaseOpen, isAllDone: isAllDone))
                    .font(Typo.display)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("stationDone.title")
                Text(isDiseaseOpen ? PathWording.Done.diseaseOpenText : PathWording.Done.text)
                    .font(Typo.body)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Theme.Spacing.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .readableContentWidth()
            .modifier(VerticallyCentered(isActive: centersContent))
        } bar: {
            VStack(spacing: Theme.Spacing.s10) {
                if isDiseaseOpen {
                    Button(PathWording.Done.enterDisease) {
                        controller.open(questionID: "disease.primary", model: model)
                    }
                    .buttonStyle(.primary)
                    .accessibilityIdentifier("stationDone.enterDisease")
                    if let next {
                        Button(PathWording.Done.continueTo(next.title)) {
                            controller.open(station: next, model: model)
                        }
                        .buttonStyle(.secondaryFullWidth)
                        .accessibilityIdentifier("stationDone.next")
                    }
                } else if !isAllDone, let next {
                    Button(PathWording.Done.continueTo(next.title)) {
                        controller.open(station: next, model: model)
                    }
                    .buttonStyle(.primary)
                    .accessibilityIdentifier("stationDone.next")
                }
                if isAllDone && !isDiseaseOpen {
                    Button(PathWording.Done.toPath) { controller.didFinish = true }
                        .buttonStyle(.primary)
                        .accessibilityIdentifier("stationDone.toPath")
                } else {
                    Button(PathWording.Done.toPath) { controller.didFinish = true }
                        .buttonStyle(.textLink)
                        .accessibilityIdentifier("stationDone.toPath")
                }
            }
        }
        .background(Palette.page)
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("stationDone.view")
        .gentleFeedback(.success, trigger: hasAppeared && !isDiseaseOpen)
        .onAppear { hasAppeared = true }
    }

    private func title(isDiseaseOpen: Bool, isAllDone: Bool) -> String {
        if isDiseaseOpen { return PathWording.Done.diseaseOpenTitle }
        if isAllDone { return PathWording.Done.allTitle }
        return PathWording.Done.title((station ?? .home).title)
    }
}

/// Höhe des sichtbaren Scrollbereichs, Inhalt mittig.
private struct VerticallyCentered: ViewModifier {
    let isActive: Bool

    func body(content: Content) -> some View {
        if isActive {
            content.containerRelativeFrame(.vertical, alignment: .center)
        } else {
            content
        }
    }
}

/// D16: Über `StationDoneScene` (viewBox 200 × 120, erledigter Knoten (60, 70) r 16) füllt sich das Wegstück bis zum
/// Knoten in Teal, danach zeichnet sich der Haken. Mit „Bewegung reduzieren“ sofort der Endzustand (wie die Szene).
private struct StationDoneAnimation: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var segment: CGFloat = 0
    @State private var check: CGFloat = 0

    private static let viewBox = CGRect(x: 0, y: 0, width: 200, height: 120)
    private static let segmentPath = "M-6 116C16 102 40 84 60 70"
    private static let checkPath = "M52 70L58 76L69.3 63.3"

    var body: some View {
        GeometryReader { proxy in
            let rect = CGRect(origin: .zero, size: proxy.size)
            let transform = ViewBoxShape.transform(viewBox: Self.viewBox, into: rect)
            let scale = transform.a
            let node = CGPoint(x: 60, y: 70).applying(transform)
            ZStack {
                ViewBoxShape(viewBox: Self.viewBox, svg: Self.segmentPath)
                    .trim(from: 0, to: reduceMotion ? 1 : segment)
                    .stroke(Palette.teal, style: StrokeStyle(lineWidth: 4 * scale, lineCap: .round))
                // Deckt den festen Haken der Szene ab, damit er sich neu zeichnen kann.
                Circle()
                    .fill(Palette.teal)
                    .frame(width: 33 * scale, height: 33 * scale)
                    .position(node)
                ViewBoxShape(viewBox: Self.viewBox, svg: Self.checkPath)
                    .trim(from: 0, to: reduceMotion ? 1 : check)
                    .stroke(Palette.onTeal, style: StrokeStyle(lineWidth: 3.2 * scale, lineCap: .round, lineJoin: .round))
            }
            .clipShape(RoundedRectangle(cornerRadius: 18 * scale))
        }
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 0.6)) { segment = 1 }
            withAnimation(.easeOut(duration: 0.35).delay(0.55)) { check = 1 }
        }
    }
}
