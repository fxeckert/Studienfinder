//  MeinWegView.swift
//  Studienfinder
//
//  Tab „Mein Weg“ (Bauplan 5.1). Signatur `MeinWegView(model:)` eingefroren (13.4); RootView setzt den
//  `NavigationStack` und das Zahnrad.
//
//  Von oben nach unten: großer Titel, FIKTIV-Leiste (Beispiel oder DEBUG-Fixture), `ProgressCard`, fünf
//  `StationRow`s (→ Steckbrief), Zielknoten „Bereit fürs Arztgespräch“ (nicht im Beispiel), Textlink
//  „Alle Angaben ansehen“; unten der Hauptknopf („Weg starten“, „Weiter bei {Station}“, „Bereit fürs Arztgespräch“,
//  im Beispiel „Eigenes Profil anlegen“).
//  IDs: `path.view`, `path.station.<raw>`, `path.goal`, `path.continue`, `path.allDetails`.

import SwiftUI
import StudienfinderCore

struct MeinWegView: View {
    let model: AppModel

    @State private var isReadyPresented = false
    @State private var isAllDetailsPresented = false
    @State private var openStation: PathStation?

    var body: some View {
        let progress = model.profile.map {
            PathProgress(profile: $0, flow: model.questionFlow, placeName: model.state?.placeName,
                         isExample: model.isExampleProfile)
        }
        ActionBarScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                progressCard(progress)
                stations(progress)
                Button(PathWording.Path.allDetails) { isAllDetailsPresented = true }
                    .buttonStyle(.textLink)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .accessibilityIdentifier("path.allDetails")
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .readableContentWidth()
        } bar: {
            mainButton(progress)
        }
        .background(Palette.page)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("path.view")
        .navigationTitle(PathWording.Path.title)
        // Über der FIKTIV-Leiste zeichnet iOS 26 keinen großen Titel (4.5), deshalb dann der kleine.
        .navigationBarTitleDisplayMode(model.showsFictionalMarker ? .inline : .large)
        .navigationDestination(item: $openStation) { station in
            StationSummaryView(model: model, station: station)
        }
        .navigationDestination(isPresented: $isReadyPresented) {
            ReadyForDoctorView(model: model)
        }
        .navigationDestination(isPresented: $isAllDetailsPresented) {
            ProfileOverviewView(model: model)
        }
        .exampleProfileMarker(model.showsFictionalMarker)
    }

    // MARK: Fortschritt

    @ViewBuilder private func progressCard(_ progress: PathProgress?) -> some View {
        if model.isExampleProfile {
            ProgressCard(title: PathWording.Path.exampleTitle, text: PathWording.Path.exampleText)
        } else {
            ProgressCard(title: PathWording.Path.progressTitle(progress?.completedCount ?? 0),
                         text: PathWording.Path.progressText)
        }
    }

    // MARK: Stationen

    private func stations(_ progress: PathProgress?) -> some View {
        let current = currentStation(progress)
        return VStack(spacing: 0) {
            ForEach(PathStation.allCases) { station in
                StationRow(
                    title: station.title,
                    glyph: station.glyph,
                    state: state(of: station, progress: progress, current: current),
                    position: position(of: station)
                ) {
                    openStation = station
                }
                .accessibilityIdentifier("path.station.\(station.rawValue)")
            }
            if !model.isExampleProfile {
                StationRow(
                    title: PathWording.Path.goalTitle,
                    glyph: .goal,
                    state: .open(detail: PathWording.Path.goalDetail),
                    position: .last
                ) {
                    isReadyPresented = true
                }
                .accessibilityIdentifier("path.goal")
            }
        }
    }

    /// „Sie sind hier“: Station des Fortsetzpunkts.
    private func currentStation(_ progress: PathProgress?) -> PathStation? {
        guard let progress, !model.isExampleProfile else { return nil }
        if let id = progress.resumeQuestionID, let station = PathProgress.station(of: id) { return station }
        return progress.nextStation
    }

    private func state(of station: PathStation, progress: PathProgress?, current: PathStation?) -> StationRow.State {
        guard !model.isExampleProfile, let info = progress?.station(station) else { return .example }
        if info.isLocked { return .locked(detail: PathWording.Path.lockedDetail) }
        if info.isDone { return .done }
        if station == current { return .current(remaining: info.remaining) }
        if station == .home { return .open(detail: PathWording.Path.homeOpenDetail) }
        return .open(detail: PathWording.Path.openQuestions(info.remaining))
    }

    private func position(of station: PathStation) -> StationRow.Position {
        if station == PathStation.allCases.first { return .first }
        if station == PathStation.allCases.last, model.isExampleProfile { return .last }
        return .middle
    }

    // MARK: Hauptknopf

    @ViewBuilder private func mainButton(_ progress: PathProgress?) -> some View {
        if model.isExampleProfile {
            StartOwnProfileButton(model: model, style: .primaryBar)
        } else if let progress, progress.completedCount == PathStation.allCases.count {
            Button(PathWording.Path.goalTitle) { isReadyPresented = true }
                .buttonStyle(.primaryBar)
                .accessibilityIdentifier("path.continue")
        } else if let progress, progress.hasAnyAnswer, let station = currentStation(progress) {
            Button(PathWording.Path.continueAt(station.title)) { model.openPath(.resume) }
                .buttonStyle(.primaryBar)
                .accessibilityIdentifier("path.continue")
        } else {
            Button(PathWording.Path.start) { model.openPath(.resume) }
                .buttonStyle(.primaryBar)
                .accessibilityIdentifier("path.continue")
        }
    }
}
