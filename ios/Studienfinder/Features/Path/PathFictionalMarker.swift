//  PathFictionalMarker.swift
//  Studienfinder
//
//  FIKTIV-Leiste für Unterseiten und Sheets im Frage-Sheet (Suche, Laborwert, Behandlung hinzufügen), die selbst kein
//  `AppModel` bekommen: Jeder Screen eines Beispiels oder einer Testdaten-Fixture zeigt die Leiste genau einmal
//  (Bauplan 8, ExampleModeUITests in PI).

import SwiftUI

private struct PathFictionalMarker: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.exampleProfileMarker(model.showsFictionalMarker)
    }
}

extension View {
    /// `exampleProfileMarker(model.showsFictionalMarker)` mit dem Modell aus der Umgebung.
    func pathFictionalMarker() -> some View {
        modifier(PathFictionalMarker())
    }
}
