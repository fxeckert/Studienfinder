//  ReadyChecklist.swift
//  Studienfinder
//
//  Zeilen von „Bereit fürs Arztgespräch“ (Bauplan 6.8), rein und testbar. Alles wird abgeleitet, nichts zusätzlich
//  gespeichert. Einen Haken (`isDone`) bekommt **nur** die Weg-Zeile, weil sie für Eingaben steht; belohnt wird das
//  Ausfüllen, nie ein Ergebnis (Leitplanken Z. 10–11). Die Merkliste hat nie einen Haken (ob man eine Studie findet und
//  merkt, ist ein Ergebnis); „Fragen“ und „Teilen“ sind reine Links ohne Haken, weil ein Haken dort Beobachten und
//  Speichern bräuchte (Bindungsmechanismus).

import Foundation

struct ReadyChecklist: Equatable {
    enum Kind: String, Equatable {
        case path, saved, questions, share
    }

    struct Row: Identifiable, Equatable {
        let kind: Kind
        let title: String
        let subtitle: String?
        let count: Int?
        let countLabel: String?
        /// `true` nur für die Weg-Zeile mit allen Stationen; `false` für die Weg-Zeile davor; sonst `nil`.
        let isDone: Bool?

        var id: Kind { kind }
    }

    let rows: [Row]

    /// - Parameters:
    ///   - completedStations: erledigte Stationen von „Mein Weg“ (`PathProgress.completedCount`).
    ///   - savedCount: Einträge der Merkliste (auch nicht mehr vorhandene Studien).
    ///   - questionCount: Fragen fürs Arztgespräch über alle gemerkten Studien im Datenstand.
    ///   - isExample: fiktives Beispielprofil (kein Fortschritt, kein Teilen).
    init(completedStations: Int, totalStations: Int = PathStation.allCases.count, savedCount: Int,
         questionCount: Int, isExample: Bool) {
        var rows: [Row] = []
        if isExample {
            rows.append(Row(kind: .path, title: ReadyWording.pathExample, subtitle: ReadyWording.pathExampleDetail,
                            count: nil, countLabel: nil, isDone: nil))
        } else {
            let completed = min(max(completedStations, 0), totalStations)
            rows.append(Row(kind: .path, title: ReadyWording.path(completed: completed, total: totalStations),
                            subtitle: nil, count: nil, countLabel: nil, isDone: completed == totalStations))
        }
        rows.append(Row(kind: .saved, title: ReadyWording.saved,
                        subtitle: savedCount == 0 ? ReadyWording.savedEmpty : nil,
                        count: savedCount, countLabel: ReadyWording.savedCount(savedCount), isDone: nil))
        if savedCount > 0 {
            rows.append(Row(kind: .questions, title: ReadyWording.questions, subtitle: nil,
                            count: questionCount, countLabel: ReadyWording.questionCount(questionCount), isDone: nil))
            if !isExample {
                rows.append(Row(kind: .share, title: ReadyWording.share, subtitle: nil,
                                count: nil, countLabel: nil, isDone: nil))
            }
        }
        self.rows = rows
    }

    func row(_ kind: Kind) -> Row? {
        rows.first { $0.kind == kind }
    }
}
