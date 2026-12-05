//  ReadyChecklistTests.swift
//  StudienfinderTests
//
//  Checkliste „Bereit fürs Arztgespräch“ (Bauplan 6.8, 10 Z. 10–11, 12.1): Haken nur für die Weg-Zeile und nur bei
//  5 Stationen; die Merkliste-Zeile hat nie einen Haken; Fragen- und Teilen-Zeile nur mit gemerkten Studien, Teilen
//  nicht im Beispiel.

import Foundation
import Testing
@testable import Studienfinder

@Suite("ReadyChecklist")
struct ReadyChecklistTests {
    @Test("Weg-Zeile: Haken nur bei 5 von 5 Stationen")
    func pathRowDoneOnlyWhenComplete() throws {
        for completed in 0...5 {
            let checklist = ReadyChecklist(completedStations: completed, savedCount: 0, questionCount: 0, isExample: false)
            let path = try #require(checklist.row(.path))
            #expect(path.isDone == (completed == 5))
            #expect(path.title == "Mein Weg: \(completed) von 5 Stationen")
        }
        let clamped = ReadyChecklist(completedStations: 7, savedCount: 0, questionCount: 0, isExample: false)
        #expect(clamped.row(.path)?.title == "Mein Weg: 5 von 5 Stationen")
    }

    @Test("Merkliste-Zeile: nie ein Haken, Zahl mit Einheit, leer „Noch nichts gemerkt“")
    func savedRowNeverDone() throws {
        for saved in [0, 1, 3] {
            for isExample in [false, true] {
                for completed in [0, 5] {
                    let checklist = ReadyChecklist(
                        completedStations: completed, savedCount: saved, questionCount: 4, isExample: isExample
                    )
                    let row = try #require(checklist.row(.saved))
                    #expect(row.isDone == nil)
                    #expect(row.count == saved)
                    // Außer der Weg-Zeile trägt keine Zeile einen Haken.
                    #expect(checklist.rows.filter { $0.kind != .path }.allSatisfy { $0.isDone == nil })
                }
            }
        }
        #expect(ReadyChecklist(completedStations: 0, savedCount: 0, questionCount: 0, isExample: false)
            .row(.saved)?.subtitle == "Noch nichts gemerkt")
        #expect(ReadyChecklist(completedStations: 0, savedCount: 1, questionCount: 0, isExample: false)
            .row(.saved)?.countLabel == "1 Studie")
        let three = ReadyChecklist(completedStations: 0, savedCount: 3, questionCount: 0, isExample: false)
        #expect(three.row(.saved)?.countLabel == "3 Studien")
        #expect(three.row(.saved)?.subtitle == nil)
    }

    @Test("Fragen- und Teilen-Zeile nur bei gemerkten Studien; Teilen nicht im Beispiel")
    func linksOnlyWithSavedTrials() {
        let empty = ReadyChecklist(completedStations: 3, savedCount: 0, questionCount: 0, isExample: false)
        #expect(empty.rows.map(\.kind) == [.path, .saved])

        let own = ReadyChecklist(completedStations: 3, savedCount: 2, questionCount: 5, isExample: false)
        #expect(own.rows.map(\.kind) == [.path, .saved, .questions, .share])
        #expect(own.row(.questions)?.count == 5)
        #expect(own.row(.questions)?.countLabel == "5 Fragen")
        #expect(own.row(.questions)?.isDone == nil)
        #expect(own.row(.share)?.isDone == nil)

        let single = ReadyChecklist(completedStations: 3, savedCount: 1, questionCount: 1, isExample: false)
        #expect(single.row(.questions)?.countLabel == "1 Frage")

        let example = ReadyChecklist(completedStations: 0, savedCount: 2, questionCount: 5, isExample: true)
        #expect(example.rows.map(\.kind) == [.path, .saved, .questions])
    }

    @Test("Beispielprofil: Weg-Zeile ohne Fortschrittszahl und ohne Haken")
    func examplePathRow() throws {
        let path = try #require(ReadyChecklist(completedStations: 5, savedCount: 0, questionCount: 0, isExample: true)
            .row(.path))
        #expect(path.isDone == nil)
        #expect(!path.title.contains("von 5"))
    }
}
