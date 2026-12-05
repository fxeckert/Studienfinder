//  PathQuestionSheet.swift
//  Studienfinder
//
//  Frage-Sheet von „Mein Weg“ (Bauplan 5.3), gezeigt von RootView für `model.pathRequest`. Signatur eingefroren
//  (13.4); P2 ersetzt den Rumpf durch den Fragenfluss.
//
//  P0-Platzhalter: eigener `NavigationStack` mit den Detail-Editoren. Wurzel ist die Profilübersicht
//  (`ProfileOverviewView`) mit „Fertig“. Für `.missingLabel` liegt der passende `ProfileSectionEditor` schon beim
//  Öffnen obenauf (Abschnitt über `ProfileSection.forMissingLabel`, weil `PathQuestionMap` noch nil liefert); „Speichern“
//  kehrt zur Übersicht zurück, von dort schließt „Fertig“ das Sheet. Wischen schließt das Sheet ebenfalls.
//  FIKTIV-Leiste auf jedem Screen des Sheets (für die DEBUG-Fixture; Beispielprofile öffnen das Sheet nicht).

import SwiftUI
import StudienfinderCore

struct PathQuestionSheet: View {
    let model: AppModel
    let request: PathRequest

    @Environment(\.dismiss) private var dismiss
    @State private var path: [ProfileSection]

    init(model: AppModel, request: PathRequest) {
        self.model = model
        self.request = request
        _path = State(initialValue: Self.initialPath(for: request, profile: model.profile))
    }

    var body: some View {
        NavigationStack(path: $path) {
            ProfileOverviewView(model: model)
                // Kleiner Titel: Über der FIKTIV-Leiste zeichnet iOS 26 keinen großen (4.5), im Sheet reicht er immer.
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(Wording.Settings.done) { dismiss() }
                    }
                }
                .navigationDestination(for: ProfileSection.self) { section in
                    ProfileSectionEditor(model: model, section: section)
                        .exampleProfileMarker(model.showsFictionalMarker)
                }
                .exampleProfileMarker(model.showsFictionalMarker)
        }
        .presentationDetents([.large])
    }

    /// `.missingLabel`: der Detail-Editor des passenden Abschnitts; sonst nur die Übersicht.
    private static func initialPath(for request: PathRequest, profile: Profile?) -> [ProfileSection] {
        guard case .missingLabel(let label) = request.target else { return [] }
        let text = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return [] }
        return [ProfileSection.forMissingLabel(text, profile: profile)]
    }
}
