//  PathQuestionCatalog.swift
//  Studienfinder
//
//  Fragenkatalog von „Mein Weg“ (Bauplan 5.4): je Frage Station, Kurzlabel, Bedingung, „gilt als beantwortet“,
//  Folgefragen, Karten mit Options-IDs, Vorauswahl (R2), Schreibblock, Hinweise (R6, R8) und Antworttext für den
//  Steckbrief. Die Fragen je Station stehen in PathQuestionCatalog+<Station>.swift.
//
//  Options-IDs (5.3): Die Ausweg-Karte heißt immer `unknown`, Ja/Nein `yes`/`no`, „Keine davon“ `none`, alle
//  übrigen Karten tragen einen sprechenden Namen in lowerCamelCase. Die View setzt daraus
//  `answer.<frage-id>.<option-id>` bzw. bei Matrixzeilen `answer.<frage-id>.<zeile>.<yes|no|unknown>`.

import Foundation
import StudienfinderCore
import ProfileStore

// MARK: - Kontext

/// Alles, was Bedingungen, Vorauswahl und Schreibblöcke lesen: Profil, Flow-Zustand und Wohnort.
struct PathContext: Sendable {
    let profile: Profile
    let flow: QuestionFlowState
    let placeName: String?
    /// Entwurf der Grunderkrankung (liest Stadium, Gewebeart, Status, Orte usw. aus dem Profil)
    let diagnosis: ProfileDiagnosisDraft
    /// Grunderkrankung vorhanden und nicht widerlegt (`AppModel.hasPrimaryDisease`, 4.7)
    let hasPrimaryDisease: Bool

    init(profile: Profile, flow: QuestionFlowState, placeName: String?) {
        self.profile = profile
        self.flow = flow
        self.placeName = placeName
        diagnosis = ProfileDiagnosisDraft(profile: profile)
        hasPrimaryDisease = AppModel.hasPrimaryDisease(profile)
    }

    /// Erkrankungsart der Grunderkrankung; nil ohne (oder mit widerlegter) Grunderkrankung.
    var diseaseKind: ProfileDiseaseKind? { hasPrimaryDisease ? diagnosis.kind : nil }

    /// Solide/Blut/kein Krebs. Ohne Grunderkrankung `.nonCancer` – Fragen mit `.nonCancer` prüfen deshalb zusätzlich
    /// `diseaseKind != nil` (ProfileDiagnosisDraft liefert bei `kind == nil` ebenfalls `.nonCancer`).
    var tumorKind: ProfileTumorKind { diseaseKind == nil ? .nonCancer : diagnosis.tumorKind }

    var lungType: ProfileLungCancerType { diseaseKind == .lungCancer ? diagnosis.lungType : .unknown }

    var isSolid: Bool { tumorKind == .solidTumor }

    /// Gespeicherte Grunderkrankung (nur wenn vorhanden und nicht widerlegt).
    var primary: ProfileCondition? {
        guard hasPrimaryDisease, let index = ProfileICD.primaryIndex(in: profile) else { return nil }
        return profile.conditions[index]
    }

    /// Gespeicherter Wert in `disease_status` der Grunderkrankung (nil = keine Angabe).
    func status(_ key: String) -> Bool? { primary?.diseaseStatus?[key] }

    /// Antwort einer Weiche („yes“ | „no“ | „unknown“).
    func gate(_ id: String) -> String? { flow.gateAnswers[id] }

    func isAnswered(_ id: String) -> Bool { flow.isAnswered(id) }

    /// Geführte Biomarker der Grunderkrankung.
    var guidedMarkers: [ProfileGuidedMarker] { ProfileBiomarkerCatalog.guidedMarkers(for: diseaseKind) }

    /// Steht ein Befund zu diesem Marker im Profil (auch einer, der auf keine Karte passt)?
    func hasBiomarker(_ marker: String) -> Bool {
        let key = Terminology.normalizeMarker(marker)
        return profile.biomarkers.contains { Terminology.normalizeMarker($0.marker) == key }
    }

    /// Neuer Kontext mit geändertem Profil und Flow (Vorausberechnung der nächsten Frage).
    func with(profile: Profile? = nil, flow: QuestionFlowState? = nil, placeName: String?? = nil) -> PathContext {
        PathContext(profile: profile ?? self.profile, flow: flow ?? self.flow, placeName: placeName ?? self.placeName)
    }
}

// MARK: - Karten und Eingabe

/// Eine Antwortkarte.
struct PathChoice: Identifiable, Hashable, Sendable {
    /// Options-ID (Teil der Accessibility-ID `answer.<frage-id>.<id>`)
    let id: String
    let title: String
    var subtitle: String?
    var pictogram: AnswerPictogram.Kind?
    /// Wert hinter der Karte (Gewebeart, Stadium, Marker-Antwort, Code …)
    var value: String?
    /// Mehrfachauswahl: schließt alle anderen Karten aus („Keine davon“, „Weiß nicht“)
    var isExclusive = false
    var isEnabled = true
    /// Kompakte Karte ohne Piktogramm (Orte, Marker, Schnellauswahl)
    var isCompact = false
    /// Steht hinter „Weitere anzeigen“ bzw. „Anderer Untertyp“ oder als Chip unter einer Gruppenkarte
    var isFolded = false
    /// Chip unter dieser Gruppenkarte (Unterstufen beim Stadium)
    var group: String?
}

/// Zeile eines Matrix-Screens (`TriStateRow`).
struct PathMatrixRow: Identifiable, Hashable, Sendable {
    /// Zeilen-ID (Teil der Accessibility-ID `answer.<frage-id>.<zeile>.<yes|no|unknown>`)
    let id: String
    let title: String
    let question: ProfileCodedQuestion
}

/// Auswahl auf einem Frage-Screen, bevor „Weiter“ sie speichert. Unbenutzte Felder bleiben leer.
struct PathInput: Equatable, Sendable {
    /// Einfachauswahl: Options-ID
    var choice: String?
    /// Mehrfachauswahl: Options-IDs
    var choices: Set<String> = []
    /// Datum: `YYYY-MM-DD` (Geburtsdatum) oder `YYYY-MM` (Monat/Jahr)
    var date: String?
    var number: Double?
    /// false, solange das Zahlenfeld einen ungültigen Text enthält (R9)
    var numberIsValid = true
    var text = ""
    /// Matrix: Zeilen-ID → Antwort; fehlende Zeile = unverändert
    var matrix: [String: TriState] = [:]
    /// Code einer Erkrankung aus der Diagnosenliste („Andere Erkrankung“)
    var code: String?
    /// Über „Weitere suchen“ ergänzte Erkrankungen (Codes)
    var addedCodes: [String] = []
    /// Listen-Screen Laborwerte: bearbeiteter Entwurf
    var labs: ProfileLabsDraft?
}

/// Was „Weiter“ speichert: genau ein `recordAnswer` bzw. `recordPlaceAnswer` (R3).
struct PathWrite: Sendable {
    var gateAnswer: String?
    /// Flow-Einträge, die vor dem Markieren entfernt werden (Erkrankungswechsel)
    var invalidating: Set<String> = []
    var mutate: (@Sendable (inout Profile) -> Void)?
    /// Wohnort: `.some(nil)` = keinen Ort, `.some(name)` = Ort aus der Ortsliste; nil = Wohnort unverändert
    var placeName: String??
}

/// Darstellungsform einer Frage.
enum PathQuestionForm: Sendable {
    /// Einfachauswahl mit Karten (ggf. mit Datum, Zahl oder Freitext unter der gewählten Karte)
    case single
    /// Mehrfachauswahl mit exklusiven Ausweg-Karten
    case multiple
    /// Matrix aus `TriStateRow`s mit „Keine davon“ und „Weiß nicht“
    case matrix
    /// Listen-Screen (R1): weitere Erkrankungen, Laborwerte, Behandlungen, Wohnort
    case list
}

// MARK: - Frage

struct PathQuestion: Identifiable, Sendable {
    typealias Rule = @Sendable (PathContext) -> Bool
    typealias TextFor = @Sendable (PathContext) -> String

    let id: String
    let station: PathStation
    let shortLabel: String
    var form: PathQuestionForm = .single
    let isApplicable: Rule
    /// „Gilt als beantwortet“ ohne Flow-Eintrag
    let hasStoredValue: Rule
    /// Folgefragen für den Einzelfrage-Modus (R14)
    var dependents: [String] = []

    // Darstellung
    let title: TextFor
    let companion: TextFor
    var hint: @Sendable (PathContext) -> String? = { _ in nil }
    var choices: @Sendable (PathContext) -> [PathChoice] = { _ in [] }
    var matrixRows: [PathMatrixRow] = []

    // Antworten
    /// Vorauswahl aus dem Profil (R2); bloßes Ansehen schreibt nie.
    let preselection: @Sendable (PathContext) -> PathInput
    /// Schreibblock zur Auswahl; nil = noch keine gültige Antwort („Weiter“ gesperrt).
    let write: @Sendable (PathInput, PathContext) -> PathWrite?
    /// Hinweiskasten zur aktuellen Auswahl (Löschhinweise R8, Stadium IV …)
    var notice: @Sendable (PathInput, PathContext) -> String? = { _, _ in nil }
    /// Mischstand (R6): Kurzfassung der gespeicherten Werte, die keine Karte abbildet
    var mixedState: @Sendable (PathContext) -> String? = { _ in nil }
    /// Antworttext aus dem Profil für den Steckbrief; nil = nichts gespeichert
    let storedText: @Sendable (PathContext) -> String?
    /// Titel der Ausweg-Karte (Steckbrief nach „Weiß nicht“)
    var unknownTitle = PathWording.Answers.unknown
    /// R7: schreibt über `ProfileDiagnosisDraft.apply`
    var writesViaDiagnosisDraft = false
    /// Detail-Editor für Mischstände und „Alle Angaben“
    let editorSection: ProfileSection
    /// „Weiter“ speichert auch ohne Änderung (abgeleitete Antworten, R7)
    var forcesWrite: Rule = { _ in false }

    /// Beantwortet im Sinne des Flows: Flow-Eintrag oder gespeicherter Wert. (Für den Fortschritt gilt bei
    /// `disease.primary` zusätzlich die Ausnahme aus 5.6, siehe `PathProgress`.)
    func isAnswered(in context: PathContext) -> Bool {
        context.isAnswered(id) || hasStoredValue(context)
    }

    /// Antwort für den Steckbrief: gespeicherter Wert, nach „Weiß nicht“ der Titel der Ausweg-Karte, sonst „Noch offen“.
    func answerText(_ context: PathContext) -> String {
        if let mixed = mixedState(context) { return mixed }
        if let text = storedText(context) { return text }
        return context.isAnswered(id) ? unknownTitle : PathWording.Answers.open
    }

    /// Schreibblock mit R4: Eine unveränderte Vorauswahl schreibt nur den Flow-Zustand (kein Profil, kein Ort).
    func resolvedWrite(_ input: PathInput, _ context: PathContext) -> PathWrite? {
        guard var result = write(input, context) else { return nil }
        if input == preselection(context) && !forcesWrite(context) {
            result.mutate = nil
            result.placeName = nil
        }
        return result
    }

    /// Alle Options-IDs (Karten und Matrixzeilen) im Kontext – für Tests und Accessibility-IDs.
    func optionIDs(_ context: PathContext) -> [String] {
        choices(context).map(\.id) + matrixRows.flatMap { row in TriState.allCases.map { "\(row.id).\($0.rawValue)" } }
    }
}

// MARK: - Katalog

enum PathQuestionCatalog {
    /// Alle Fragen in Wegreihenfolge.
    static let ordered: [PathQuestion] = aboutYou + disease + findings + therapies + home

    private static let index: [String: PathQuestion] = Dictionary(uniqueKeysWithValues: ordered.map { ($0.id, $0) })

    static func question(_ id: String) -> PathQuestion? { index[id] }

    /// Anwendbare Fragen einer Station in Katalogreihenfolge.
    static func applicable(_ station: PathStation, _ context: PathContext) -> [PathQuestion] {
        ordered.filter { $0.station == station && $0.isApplicable(context) }
    }

    /// Fragen, deren Flow-Einträge ein Erkrankungswechsel löscht (5.4 `disease.primary`): `disease.lungType`,
    /// `.histology`, `.onset`, `.course`, `.hemaResponse`, `.alsAids`, alle `findings.*` außer Laborwerten und ECOG,
    /// `therapies.alsMeds`.
    static let diseaseDependentIDs: Set<String> = {
        var ids: Set<String> = [
            "disease.lungType", "disease.histology", "disease.onset", "disease.course", "disease.hemaResponse",
            "disease.alsAids", "therapies.alsMeds",
        ]
        for question in ordered where question.station == .findings
            && question.id != "findings.labs" && question.id != "findings.ecog" {
            ids.insert(question.id)
        }
        return ids
    }()

    /// Alle geführten Marker (Lunge, Brust, ALS) in Katalogreihenfolge.
    static let allGuidedMarkers: [ProfileGuidedMarker] =
        ProfileBiomarkerCatalog.guidedMarkers(for: .lungCancer)
        + ProfileBiomarkerCatalog.guidedMarkers(for: .breastCancer)
        + ProfileBiomarkerCatalog.guidedMarkers(for: .als)

    static func markerQuestionID(_ marker: String) -> String { "findings.marker.\(marker)" }
}

// MARK: - Bausteine der Fragen

/// Options-IDs, die in mehreren Fragen vorkommen.
enum PathOption {
    static let yes = "yes"
    static let no = "no"
    static let unknown = "unknown"
    static let none = "none"
    /// „Gespeichert: …“ (ein Wert, den keine andere Karte abbildet)
    static let saved = "saved"
    static let date = "date"
    static let value = "value"
    static let more = "more"

    /// snake_case → lowerCamelCase („squamous_cell_carcinoma“ → „squamousCellCarcinoma“).
    static func camel(_ key: String) -> String {
        let parts = key.split(whereSeparator: { $0 == "_" || $0 == " " || $0 == "-" }).map(String.init)
        guard let first = parts.first else { return key }
        return first.lowercased() + parts.dropFirst().map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
    }
}

extension PathQuestionCatalog {
    /// Eingabe mit gewählter Karte.
    static func pick(_ choice: String?) -> PathInput {
        var input = PathInput()
        input.choice = choice
        return input
    }

    /// Vorauswahl: gespeicherte Karte, sonst „Weiß nicht“, wenn die Frage schon beantwortet wurde (R2, R5).
    static func pick(_ choice: String?, orUnknownIn context: PathContext, _ id: String) -> PathInput {
        pick(choice ?? (context.isAnswered(id) ? PathOption.unknown : nil))
    }

    /// Ja/Nein/Weiß-nicht-Karten mit Piktogrammen.
    static func yesNoChoices(
        yes: AnswerPictogram.Kind = .yes, no: AnswerPictogram.Kind = .no,
        yesTitle: String = PathWording.Answers.yes, yesSubtitle: String? = nil,
        noTitle: String = PathWording.Answers.no, noSubtitle: String? = nil,
        unknownSubtitle: String? = nil
    ) -> [PathChoice] {
        [
            PathChoice(id: PathOption.yes, title: yesTitle, subtitle: yesSubtitle, pictogram: yes),
            PathChoice(id: PathOption.no, title: noTitle, subtitle: noSubtitle, pictogram: no),
            unknownChoice(subtitle: unknownSubtitle),
        ]
    }

    static func unknownChoice(_ title: String = PathWording.Answers.unknown, subtitle: String? = nil,
                              pictogram: AnswerPictogram.Kind = .unknown, exclusive: Bool = false) -> PathChoice {
        PathChoice(id: PathOption.unknown, title: title, subtitle: subtitle, pictogram: pictogram, isExclusive: exclusive)
    }

    static func answer(_ value: Bool?) -> String? {
        value.map { $0 ? PathOption.yes : PathOption.no }
    }

    static func profileAnswer(_ choice: String?) -> ProfileAnswer {
        switch choice {
        case PathOption.yes?: .yes
        case PathOption.no?: .no
        default: .unknown
        }
    }

    /// Titel der Karte zur Options-ID.
    static func title(of choice: String?, in choices: [PathChoice]) -> String? {
        guard let choice else { return nil }
        return choices.first { $0.id == choice }?.title
    }

    /// R8: Löschhinweis, wenn „Weiß nicht“ einen gespeicherten Wert ersetzen würde.
    static func unknownReplacesNotice(_ input: PathInput, _ context: PathContext, _ question: String,
                                      stored: (PathContext) -> String?) -> String? {
        guard input.choice == PathOption.unknown, let value = stored(context) else { return nil }
        return PathWording.Notices.willBeRemoved(value)
    }

    /// Schreibblock über den Entwurf der Grunderkrankung (R3: `var d = Draft(profile:); setzen; d.apply`).
    static func diagnosisWrite(_ change: @escaping @Sendable (inout ProfileDiagnosisDraft) -> Void) -> PathWrite {
        PathWrite(mutate: { profile in
            var draft = ProfileDiagnosisDraft(profile: profile)
            change(&draft)
            draft.apply(to: &profile)
        })
    }

    /// Ja/Nein/Weiß nicht auf einen Schlüssel von `disease_status` (über den Entwurf).
    static func statusWrite(_ key: String, _ answer: ProfileAnswer) -> PathWrite {
        diagnosisWrite { $0.setAnswer(answer, for: key) }
    }

    /// Text eines gespeicherten Status-Werts.
    static func statusText(_ value: Bool?) -> String? {
        value.map { $0 ? PathWording.Answers.yes : PathWording.Answers.no }
    }
}
