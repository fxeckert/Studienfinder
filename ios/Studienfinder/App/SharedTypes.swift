//  SharedTypes.swift
//  Studienfinder
//
//  Gemeinsame Werttypen der Navigation und der Feature-Pakete (Bauplan docs/ui-weg-bauplan.md, Abschnitt 4.7).
//  Eingefroren ab P0: Signaturen und Fälle werden bis zur Integration (PI) nicht geändert.

import Foundation
import StudienfinderCore

/// Tabs der Hauptoberfläche in der Reihenfolge der Tab-Leiste: Mein Weg, Entdecken, Merkliste, Info.
enum AppTab: Hashable, Sendable {
    case path
    case discover
    case saved
    case info

    // Übergang, bis RootView die vier Tabs zeigt (P0e): Die bisherigen Namen zeigen auf die neuen Tabs.
    // Danach entfernen (kein Aufrufer außerhalb der RootView).
    /// Bisheriger Tab „Ergebnisse“ → `.discover`.
    static let results = AppTab.discover
    /// Bisheriger Tab „Profil“ → `.path`.
    static let profile = AppTab.path
}

/// Navigationsziel für eine Studienseite (`TrialDetailView(model:nctId:)`), in allen vier Stacks registriert.
struct TrialRoute: Hashable, Sendable {
    let nctId: String
}

/// Die fünf Stationen des Wegs auf „Mein Weg“ (Bauplan 5).
///
/// Das Stationssymbol (`glyph`) ergänzt die Datei des Stationssymbols im Design-System als Erweiterung, weil der
/// Symboltyp dort liegt.
enum PathStation: String, CaseIterable, Identifiable, Hashable, Sendable {
    case aboutYou
    case disease
    case findings
    case therapies
    case home

    var id: String { rawValue }

    /// „Über Sie“, „Erkrankung“, „Befunde“, „Therapien“, „Wohnort“.
    var title: String {
        switch self {
        case .aboutYou: Wording.Stations.aboutYou
        case .disease: Wording.Stations.disease
        case .findings: Wording.Stations.findings
        case .therapies: Wording.Stations.therapies
        case .home: Wording.Stations.home
        }
    }
}

/// Auftrag an das Frage-Sheet (`PathQuestionSheet(model:request:)`), gesetzt über `AppModel.openPath`.
struct PathRequest: Identifiable, Hashable, Sendable {
    enum Target: Hashable, Sendable {
        /// Nächste offene Frage des Wegs (Fortsetzpunkt zuerst).
        case resume
        /// Erste offene Frage der Station, sonst ihre erste Frage.
        case station(PathStation)
        /// Genau diese Frage (Frage-ID aus dem Fragenkatalog, Bauplan 5.4).
        case question(String)
        /// Fehlende Angabe der Engine → Frage-ID über `PathQuestionMap`, sonst Detail-Editor.
        case missingLabel(String)
    }

    let id: UUID
    let target: Target
    /// true: nur diese Frage plus ihre abhängigen Folgefragen, dann schließen (Aufruf aus Studie oder Steckbrief).
    let singleQuestion: Bool

    init(id: UUID = UUID(), target: Target, singleQuestion: Bool = false) {
        self.id = id
        self.target = target
        self.singleQuestion = singleQuestion
    }
}

/// Persönliche Notiz zur Selbstauskunft eines Kriteriums. Ändert die Auswertung nicht.
enum SelfAssessmentNote: String, CaseIterable, Sendable {
    case yes
    case no
    case unknown
}

/// Eintrag der Merkliste (`AppModel.savedItems`), zuletzt gemerkt zuerst.
struct SavedTrialItem: Identifiable, Sendable {
    let nctId: String
    /// nil = nicht mehr im Datenbestand (z. B. nach einem Katalog-Update).
    let trial: TrialEntry?
    /// nil = noch nicht ausgewertet oder nicht mehr im Datenbestand.
    let match: TrialMatch?

    var id: String { nctId }
}
