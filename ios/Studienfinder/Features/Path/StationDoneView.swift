//  StationDoneView.swift
//  Studienfinder
//
//  Nach der letzten Frage einer Station im Fluss-Modus (Bauplan 5.3, R13): Szene, „Station {Titel} erledigt“,
//  „Ihre Angaben sind gespeichert.“, Erfolgs-Haptik (nicht mit „Bewegung reduzieren“), „Weiter zu {nächste Station}“
//  und „Zu Mein Weg“. Bei 5 von 5: „Alle Stationen erledigt“ (`station == nil`). Sonderfall Erkrankung ohne
//  Grunderkrankung: „Erkrankung noch offen“, keine Haptik. Keine Belohnung, kein Hinweis auf Ergebnisse.
//  IDs: `stationDone.view`, `stationDone.next`, `stationDone.toPath`, `stationDone.enterDisease`.

import SwiftUI
import StudienfinderCore

struct StationDoneView: View {
    let model: AppModel
    let controller: PathFlowController
    /// nil = alle Stationen erledigt
    let station: PathStation?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var hasAppeared = false

    var body: some View {
        let progress = PathFlowController.context(of: model).map { PathProgress(context: $0, isExample: false) }
        let isDiseaseOpen = station == .disease && progress.map { !($0.station(.disease)?.isDone ?? false) } == true
        let isAllDone = station == nil || progress?.completedCount == PathStation.allCases.count
        let next: PathStation? = progress.flatMap { PathNavigator.nextStation(after: station ?? .home, progress: $0) }

        ActionBarScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                if !isDiseaseOpen, !dynamicTypeSize.isAccessibilitySize {
                    StationDoneScene()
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
