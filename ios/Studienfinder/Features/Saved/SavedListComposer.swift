//  SavedListComposer.swift
//  Studienfinder
//
//  Text von „Liste teilen oder drucken“ (Bauplan 6.7), rein und testbar. Der ganze Text steht in der Ich-Form.
//
//  Standard (ohne Opt-in): keine direkten Profilwerte – keine Diagnose, kein Alter, keine Biomarker, kein Ort, keine
//  Notizen, keine Einordnung und keine Entfernung. Er enthält die Auswahl der Studien und die offenen Fragen aus dem
//  Register; beides lässt Rückschlüsse auf die Erkrankung zu, deshalb warnt die Teilen-Seite davor.
//  Mit `includePersonal`: Einordnung mit Kurzgrund in Ich-Form (bei „Wahrscheinlich nicht passend“ und „Anderer
//  Krankheitsbereich“ nie ohne Grund), nächstes Zentrum mit Entfernung und die eigenen Notizen.
//  Ohne Auswertung (`match == nil`) entfallen Einordnung und Fragen; nicht mehr vorhandene Studien stehen als
//  „{NCT} – nicht mehr im aktuellen Datenstand“ da. Kein Text aus der Kontakt-Vorlage, keine Profilangaben.

import Foundation
import StudienfinderCore
import Catalog
import ContactComposer

enum SavedListComposer {
    /// - Parameters:
    ///   - items: Merkliste in gespeicherter Reihenfolge (zuletzt gemerkt zuerst).
    ///   - notes: eigene Notizen je NCT-Nummer (Frage und Antwort); nur mit `includePersonal` im Text.
    static func text(items: [SavedTrialItem], dataAsOf: CalendarDate?, includePersonal: Bool,
                     notes: (String) -> [(question: String, note: SelfAssessmentNote)]) -> String {
        var blocks = [SavedWording.shareHeading(dataAsOf: Wording.dataAsOf(dataAsOf)) + "\n" + SavedWording.shareIntro]
        for (index, item) in items.enumerated() {
            let number = "\(index + 1). "
            guard let trial = item.trial else {
                blocks.append(number + SavedWording.shareGone(item.nctId))
                continue
            }
            var lines: [String] = []

            let identifier = TrialDisplay.identifier(trial)
            lines.append(number + (identifier == trial.nctId ? trial.nctId : "\(identifier) – \(trial.nctId)"))
            if let original = ResultsFormat.nonEmpty(trial.title) ?? ResultsFormat.nonEmpty(trial.officialTitle) {
                lines.append("\(SavedWording.shareOriginalTitle): \(original)")
            }
            let heading = TrialDisplay.title(trial)
            if heading.isAIText {
                lines.append("\(SavedWording.shareShortTitle): \(heading.text)")
            }

            if includePersonal, let match = item.match {
                let section = ResultSection(match.status)
                if let reason = CardReason.text(match: match, perspective: .me) {
                    lines.append("\(SavedWording.shareClassification): \(section.title) – \(reason)")
                } else {
                    lines.append("\(SavedWording.shareClassification): \(section.title)")
                }
            }

            var sites = SavedWording.shareSites(recruiting: trial.sitesDe.filter(RuleCodes.isRecruiting).count)
            if includePersonal, let site = item.match?.nearestSite {
                sites += SavedWording.shareNearest(
                    facility: ResultsFormat.nonEmpty(site.facility), city: ResultsFormat.nonEmpty(site.city),
                    distance: ResultsFormat.distance(km: site.km)
                )
            }
            lines.append(sites)

            let register = ExternalLinks.registry(nctId: trial.nctId)?.absoluteString
                ?? "https://clinicaltrials.gov/study/\(trial.nctId)"
            lines.append("\(SavedWording.shareRegister): \(register)")

            if let match = item.match {
                let questions = ContactComposer.openCriterionQuestions(match)
                if !questions.isEmpty {
                    lines.append(SavedWording.shareQuestions)
                    lines += questions.map { "- \($0)" }
                }
            }

            if includePersonal {
                let itemNotes = notes(item.nctId)
                if !itemNotes.isEmpty {
                    lines.append(SavedWording.shareNotes)
                    lines += itemNotes.map { "- \(SavedWording.answer($0.note)) – \($0.question)" }
                }
            }
            blocks.append(lines.joined(separator: "\n"))
        }
        return blocks.joined(separator: "\n\n")
    }
}

/// Eigene Notizen zu den Kriterien einer gemerkten Studie (Frage und Antwort), in der Reihenfolge der ausgewerteten
/// Kriterien. Grundlage für „Fragen fürs Arztgespräch“ und den geteilten Text.
enum SavedNotes {
    @MainActor
    static func notes(model: AppModel, item: SavedTrialItem) -> [(question: String, note: SelfAssessmentNote)] {
        guard let match = item.match else { return [] }
        var seen = Set<String>()
        return match.results.compactMap { result in
            let criterion = result.criterion
            guard seen.insert(criterion.id).inserted,
                  let question = ResultsFormat.nonEmpty(criterion.patientQuestionDe),
                  let note = model.selfAssessmentNote(nctId: item.nctId, criterionId: criterion.id)
            else { return nil }
            return (question, note)
        }
    }

    /// Zahl der Fragen fürs Arztgespräch über alle gemerkten Studien im Datenstand (`openCriterionQuestions`).
    static func questionCount(_ items: [SavedTrialItem]) -> Int {
        items.reduce(0) { total, item in
            guard item.trial != nil, let match = item.match else { return total }
            return total + ContactComposer.openCriterionQuestions(match).count
        }
    }
}

/// Offene Kriterien einer Auswertung als Kurztexte, getrennt nach Einschluss und Ausschluss – für „Fragen fürs
/// Arztgespräch“, damit dort keine Wand aus gleich gebauten Fragen steht. Auswahl, Bereinigung und Reihenfolge wie
/// `ContactComposer.openCriterionQuestions`: nur Ergebnis „offen“, ohne reine Formalien (Einwilligung, Mitwirkung),
/// Zusammenfassung ohne Schlusspunkt, gleiche Zusammenfassungen einmal (auch über Ein- und Ausschluss hinweg),
/// Einschluss zuerst. Damit bleibt die Fragezahl auf Merkliste und „Bereit“ gleich; Teilen, Drucken und die
/// Kontakt-Vorlage behalten den vollen Fragewortlaut.
///
/// Lokal nachgebaut, weil ContactComposer.swift zu P0 gehört (Bauplan 13.1 Nr. 1). Gemeldet für PI: als öffentliche
/// Funktion in `ContactComposer`, auf der `openCriterionQuestions` aufbaut; dann entfällt dieser Typ.
/// `OpenCriteriaSummariesTests` prüft für alle Auswertungen der Beispielprofile, dass beide übereinstimmen.
struct OpenCriteriaSummaries: Equatable, Sendable {
    let inclusion: [String]
    let exclusion: [String]

    var isEmpty: Bool { inclusion.isEmpty && exclusion.isEmpty }
    var count: Int { inclusion.count + exclusion.count }

    init(_ match: TrialMatch) {
        let open = match.results.filter { $0.met == .unknown && $0.criterion.category != "consent_compliance" }
        var seen = Set<String>()
        func summaries(_ results: [CriterionResult]) -> [String] {
            var texts: [String] = []
            for result in results {
                var summary = result.criterion.summaryDe.trimmingCharacters(in: .whitespacesAndNewlines)
                while summary.hasSuffix(".") { summary.removeLast() }
                guard !summary.isEmpty, seen.insert(summary).inserted else { continue }
                texts.append(summary)
            }
            return texts
        }
        inclusion = summaries(open.filter { $0.criterion.type == "inclusion" })
        exclusion = summaries(open.filter { $0.criterion.type != "inclusion" })
    }
}
