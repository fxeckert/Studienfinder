//  PathUITests.swift
//  StudienfinderUITests
//
//  „Mein Weg“ und Fragenfluss (Bauplan 5.1–5.3, 12.2), gemeinsame Hilfen in UITestSupport.swift:
//  (1) Eigenes Profil: Weg starten → „Möchte ich nicht angeben“ → „Weiblich“ → „Später weiter“ → „Weiter bei Über Sie“
//      → Fortsetzen landet bei `about.pregnancy`; Wischen schließt das Sheet und setzt an derselben Frage fort.
//  (2) `-uiTestingQuestion findings.metastatic` mit Fixture P1: „Ja“ ist vorausgewählt.
//  (3) Jede angezeigte Frage des Wegs hat die Karte `answer.<id>.unknown` (Schleife über alle Stationen).
//  (4) Steckbrief → Einzelfrage ohne Fortschrittsleiste → schließt nach „Fertig“; „Abbrechen“ schließt ebenfalls.
//  (5) Beispiel: unten steht `profile.startOwnProfile`, Fragen öffnen kein Sheet.
//  (6) Behandlung hinzufügen: „Wann?“ überspringen oder ohne Ende weitergehen fragt „Läuft die Behandlung noch?“.
//  Nur die fiktiven Beispielprofile P1–P3; jeder Start läuft mit `-uiTesting` (temporärer Speicher).

import XCTest

@MainActor
final class PathUITests: XCTestCase {
    private let fixtureID = "P1-nsclc-egfr"

    /// Eigenes Profil: Fluss, „Später weiter“, Wiedereinstieg und Wischen zum Schließen (R12).
    func testOwnProfileFlowPauseAndResume() throws {
        continueAfterFailure = false
        let app = launch()
        completeOnboarding(in: app, exampleID: nil)

        let path = element("path.view", in: app).firstMatch
        XCTAssertTrue(path.waitForExistence(timeout: UITestTimeout.launch), "„Mein Weg“ erscheint nicht")
        let start = app.buttons["path.continue"]
        XCTAssertTrue(start.waitForExistence(timeout: UITestTimeout.ui), "„Weg starten“ fehlt")
        XCTAssertEqual(start.label, "Weg starten")
        start.tap()

        XCTAssertTrue(element("question.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui),
                      "Frage-Sheet öffnet nicht")
        tapAnswer("answer.about.birth.unknown", in: app)
        XCTAssertTrue(app.buttons["answer.about.birth.unknown"].isSelected)
        attachScreenshot(named: "Frage Geburtsdatum")
        tapNext(in: app)

        tapAnswer("answer.about.sex.female", in: app)
        tapNext(in: app)
        XCTAssertTrue(app.buttons["answer.about.pregnancy.no"].waitForExistence(timeout: UITestTimeout.ui),
                      "Nach „Weiblich“ folgt nicht die Frage zur Schwangerschaft")

        app.buttons["question.later"].tap()
        XCTAssertTrue(waitForDisappearance(element("question.view", in: app).firstMatch), "„Später weiter“ schließt nicht")
        XCTAssertTrue(start.waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertEqual(start.label, "Weiter bei Über Sie")
        attachScreenshot(named: "Mein Weg nach Später weiter")

        start.tap()
        XCTAssertTrue(app.buttons["answer.about.pregnancy.no"].waitForExistence(timeout: UITestTimeout.ui),
                      "Fortsetzen landet nicht bei der Frage zur Schwangerschaft")
        XCTAssertFalse(app.buttons["answer.about.pregnancy.no"].isSelected, "Bloßes Ansehen wählt nichts")

        // Wischen schließt das Sheet und speichert denselben Fortsetzpunkt.
        let sheet = element("question.view", in: app).firstMatch
        let top = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02))
        let bottom = sheet.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95))
        top.press(forDuration: 0.05, thenDragTo: bottom)
        XCTAssertTrue(waitForDisappearance(sheet), "Wischen schließt das Sheet nicht")
        XCTAssertTrue(start.waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertEqual(start.label, "Weiter bei Über Sie")
        start.tap()
        XCTAssertTrue(app.buttons["answer.about.pregnancy.no"].waitForExistence(timeout: UITestTimeout.ui),
                      "Nach dem Wischen setzt „Mein Weg“ nicht an derselben Frage fort")
    }

    /// `-uiTestingQuestion` mit Fixture: die gespeicherte Antwort ist vorausgewählt (R2).
    func testFixtureQuestionShowsStoredAnswer() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingOwnFixture", fixtureID, "-uiTestingQuestion", "findings.metastatic"])
        let yes = app.buttons["answer.findings.metastatic.yes"]
        XCTAssertTrue(yes.waitForExistence(timeout: UITestTimeout.launch), "Frage nach Metastasen öffnet nicht")
        XCTAssertTrue(yes.isSelected, "„Ja“ ist nicht vorausgewählt")
        XCTAssertFalse(app.buttons["answer.findings.metastatic.no"].isSelected)
        XCTAssertTrue(app.buttons["answer.findings.metastatic.unknown"].exists)
        XCTAssertTrue(app.buttons["question.next"].isEnabled)
        attachScreenshot(named: "Frage Metastasen")
    }

    /// Jede angezeigte Frage hat eine Karte `answer.<id>.unknown`: alle Stationen mit Fixture P1, jede Antwort
    /// „Weiß nicht“ (Bauplan 5.3). Je Station erst die offenen Fragen („Fragen beantworten“), dann alle
    /// („Noch einmal durchgehen“).
    func testEveryShownQuestionOffersUnknown() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingOwnFixture", fixtureID, "-uiTestingTab", "weg"])
        XCTAssertTrue(element("path.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.launch),
                      "„Mein Weg“ erscheint nicht")
        var seen: [String] = []
        for station in ["aboutYou", "disease", "findings", "therapies", "home"] {
            let row = app.buttons["path.station.\(station)"]
            XCTAssertTrue(scrollAboveBar(row, bar: app.buttons["path.continue"], in: element("path.view", in: app).firstMatch),
                          "Station \(station) fehlt")
            row.tap()
            let review = app.buttons["summary.review"]
            let begin = app.buttons["summary.start"]
            XCTAssertTrue(review.waitForExistence(timeout: UITestTimeout.ui) || begin.exists, "Steckbrief \(station) öffnet nicht")
            if begin.exists {
                begin.tap()
                seen += answerUnknownUntilStationDone(in: app)
            }
            XCTAssertTrue(review.waitForExistence(timeout: UITestTimeout.ui), "\(station) ist nach allen Antworten nicht erledigt")
            review.tap()
            seen += answerUnknownUntilStationDone(in: app)
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        let questions = Set(seen.map { String($0.dropFirst("answer.".count).dropLast(".unknown".count)) })
        for id in ["about.birth", "about.sex", "about.pregnancy", "about.childbearing", "disease.primary",
                   "disease.lungType", "disease.infections", "disease.conditionsComplete", "findings.stage",
                   "findings.metastatic", "findings.marker.EGFR", "findings.labs", "findings.ecog", "therapies.treated",
                   "therapies.comedication", "therapies.complete", "home.place"] {
            XCTAssertTrue(questions.contains(id), "\(id) wurde nicht angezeigt: \(seen)")
        }
        XCTAssertGreaterThanOrEqual(questions.count, 25, "Zu wenige Fragen: \(questions.sorted())")
    }

    /// Steckbrief → Einzelfrage → „Fertig“ schließt das Sheet und bleibt im Steckbrief. Die Einzelfrage zeigt keine
    /// Fortschrittsleiste, nur „Station …“, und der Kopfknopf heißt „Abbrechen“.
    func testSummarySingleQuestionClosesAfterDone() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingOwnFixture", fixtureID, "-uiTestingTab", "weg"])
        let station = app.buttons["path.station.aboutYou"]
        XCTAssertTrue(station.waitForExistence(timeout: UITestTimeout.launch), "Station „Über Sie“ fehlt")
        station.tap()
        let row = app.buttons["summary.question.about.birth"]
        XCTAssertTrue(row.waitForExistence(timeout: UITestTimeout.ui), "Zeile Geburtsdatum fehlt im Steckbrief")
        attachScreenshot(named: "Steckbrief Über Sie")
        row.tap()

        let sheet = element("question.view", in: app).firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: UITestTimeout.ui), "Einzelfrage öffnet nicht")
        XCTAssertTrue(app.buttons["answer.about.birth.date"].isSelected, "Gespeichertes Datum ist nicht vorausgewählt")
        XCTAssertFalse(element("question.progress", in: app).firstMatch.exists, "Einzelfrage zeigt eine Fortschrittsleiste")
        XCTAssertTrue(element("question.station", in: app).firstMatch.exists, "„Station …“ fehlt in der Einzelfrage")
        XCTAssertEqual(app.buttons["question.later"].label, "Abbrechen")
        attachScreenshot(named: "Einzelfrage Geburtsdatum")
        let done = app.buttons["question.next"]
        XCTAssertEqual(done.label, "Fertig")
        done.tap()
        XCTAssertTrue(waitForDisappearance(sheet), "„Fertig“ schließt die Einzelfrage nicht")
        XCTAssertTrue(element("summary.view", in: app).firstMatch.exists, "Nach „Fertig“ ist der Steckbrief weg")

        // „Abbrechen“ schließt ohne Speichern und bleibt im Steckbrief.
        let sexRow = app.buttons["summary.question.about.sex"]
        XCTAssertTrue(sexRow.waitForExistence(timeout: UITestTimeout.ui), "Zeile Geschlecht fehlt im Steckbrief")
        sexRow.tap()
        XCTAssertTrue(sheet.waitForExistence(timeout: UITestTimeout.ui), "Einzelfrage Geschlecht öffnet nicht")
        app.buttons["question.later"].tap()
        XCTAssertTrue(waitForDisappearance(sheet), "„Abbrechen“ schließt die Einzelfrage nicht")
        XCTAssertTrue(element("summary.view", in: app).firstMatch.exists, "Nach „Abbrechen“ ist der Steckbrief weg")
    }

    /// Beispiel: unten steht „Eigenes Profil anlegen“, Fragen öffnen kein Sheet.
    func testExampleOffersOwnProfileInsteadOfQuestions() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingExample", fixtureID, "-uiTestingTab", "weg"])
        let path = element("path.view", in: app).firstMatch
        XCTAssertTrue(path.waitForExistence(timeout: UITestTimeout.launch), "„Mein Weg“ erscheint nicht")
        XCTAssertTrue(app.buttons["profile.startOwnProfile"].waitForExistence(timeout: UITestTimeout.ui),
                      "„Eigenes Profil anlegen“ fehlt")
        XCTAssertFalse(app.buttons["path.continue"].exists, "Im Beispiel gibt es kein „Weiter bei …“")
        XCTAssertTrue(element("banner.exampleProfile", in: app).firstMatch.exists, "FIKTIV-Leiste fehlt")
        attachScreenshot(named: "Mein Weg Beispiel")

        app.buttons["path.station.aboutYou"].tap()
        let row = element("summary.question.about.birth", in: app).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: UITestTimeout.ui), "Steckbrief öffnet nicht")
        row.tap()
        XCTAssertFalse(element("question.view", in: app).firstMatch.waitForExistence(timeout: 2),
                       "Im Beispiel darf kein Frage-Sheet öffnen")
        XCTAssertTrue(app.buttons["profile.startOwnProfile"].exists)
    }

    /// Behandlung hinzufügen (Korrekturrunde): „beendet ohne Enddatum“ wird nie still als laufend gespeichert. Beim
    /// Überspringen von „Wann?“ und bei „Weiter“ ohne „Läuft noch“ und ohne Ende kommt die Rückfrage.
    func testTherapyAddAsksWhetherOngoing() throws {
        continueAfterFailure = false
        // P1 hat keine Behandlung eingetragen: erst „Wurde Ihre Erkrankung schon behandelt?“ mit „Ja“.
        let app = launch(["-uiTestingOwnFixture", fixtureID, "-uiTestingQuestion", "therapies.treated"])
        XCTAssertTrue(element("question.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.launch),
                      "Frage-Sheet öffnet nicht")
        tapAnswer("answer.therapies.treated.yes", in: app)
        tapNext(in: app)
        let add = app.buttons["question.therapy.add"]
        XCTAssertTrue(add.waitForExistence(timeout: UITestTimeout.ui), "„Behandlung hinzufügen“ fehlt")
        add.tap()
        let skip = app.buttons["therapyAdd.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: UITestTimeout.ui), "Hinzufügen-Ablauf öffnet nicht")
        skip.tap()  // Art
        skip.tap()  // Wirkstoffe
        let ongoingToggle = element("therapyAdd.ongoing", in: app).firstMatch
        XCTAssertTrue(ongoingToggle.waitForExistence(timeout: UITestTimeout.ui), "Schritt „Wann?“ erscheint nicht")

        // Überspringen ohne „Läuft noch“: Rückfrage; „Ende angeben“ bleibt im Schritt.
        skip.tap()
        let alert = app.alerts["Läuft die Behandlung noch?"]
        XCTAssertTrue(alert.waitForExistence(timeout: UITestTimeout.ui), "Rückfrage beim Überspringen fehlt")
        attachScreenshot(named: "Rückfrage Läuft die Behandlung noch")
        alert.buttons["Ende angeben"].firstMatch.tap()
        XCTAssertTrue(waitForDisappearance(alert), "Rückfrage schließt nicht")
        XCTAssertTrue(ongoingToggle.exists, "„Ende angeben“ verlässt den Schritt „Wann?“")

        // „Weiter“ ohne Ende: wieder die Rückfrage; „Läuft noch“ geht zum nächsten Schritt.
        app.buttons["therapyAdd.next"].tap()
        XCTAssertTrue(alert.waitForExistence(timeout: UITestTimeout.ui), "Rückfrage bei „Weiter“ ohne Ende fehlt")
        alert.buttons["Läuft noch"].firstMatch.tap()
        XCTAssertTrue(waitForDisappearance(alert), "Rückfrage schließt nicht")
        XCTAssertTrue(app.buttons["therapyAdd.setting.unknown"].waitForExistence(timeout: UITestTimeout.ui),
                      "Nach „Läuft noch“ folgt nicht „In welcher Situation?“")
    }

    // MARK: Hilfen

    /// Beantwortet jede angezeigte Frage mit „Weiß nicht“, bis das Stationsende erscheint, und kehrt mit
    /// „Zu Mein Weg“ zum Steckbrief zurück. Liefert die IDs der getippten Karten. Prüft ohne die festen Wartezeiten
    /// von `waitForExistence` (je Aufruf mindestens eine Sekunde), damit die Schleife über alle Fragen kurz bleibt.
    private func answerUnknownUntilStationDone(in app: XCUIApplication) -> [String] {
        var seen: [String] = []
        let done = element("stationDone.view", in: app).firstMatch
        for _ in 0..<30 {
            var unknownID: String?
            let settled = waitUntil {
                if done.exists { return true }
                unknownID = currentUnknownID(in: app)
                return unknownID != nil && unknownID != seen.last
            }
            if done.exists { break }
            // Gleiche Frage noch einmal (z. B. Konsistenzschritt): nach Ablauf der Wartezeit trotzdem weiter.
            guard let unknownID = unknownID ?? currentUnknownID(in: app) else {
                XCTFail("Frage nach \(seen.last ?? "Start") ohne Karte `unknown` (settled: \(settled))")
                return seen
            }
            seen.append(unknownID)
            tapAnswer(unknownID, in: app)
            tapNext(in: app)
        }
        XCTAssertTrue(done.exists, "Stationsende erscheint nicht nach \(seen)")
        let toPath = app.buttons["stationDone.toPath"]
        XCTAssertTrue(toPath.exists || toPath.waitForExistence(timeout: UITestTimeout.ui))
        toPath.tap()
        XCTAssertTrue(waitUntil { !done.exists }, "„Zu Mein Weg“ schließt das Sheet nicht")
        return seen
    }

    /// ID der Karte „Weiß nicht“ der angezeigten Frage (sofort, ohne Warten). Matrixzeilen
    /// (`answer.<frage>.<zeile>.unknown`) haben mehr Bestandteile als die Karte der Frage selbst; die kürzeste gewinnt.
    private func currentUnknownID(in app: XCUIApplication) -> String? {
        let predicate = NSPredicate(format: "identifier BEGINSWITH 'answer.' AND identifier ENDSWITH '.unknown'")
        let ids = app.buttons.matching(predicate).allElementsBoundByIndex.map(\.identifier)
        return ids.min { $0.split(separator: ".").count < $1.split(separator: ".").count }
    }

    /// Prüft die Bedingung alle 0,2 s bis zum Ablauf der Zeit.
    @discardableResult
    private func waitUntil(timeout: TimeInterval = UITestTimeout.ui, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            Thread.sleep(forTimeInterval: 0.2)
        }
        return condition()
    }

    private func tapAnswer(_ id: String, in app: XCUIApplication) {
        let card = app.buttons[id]
        XCTAssertTrue(card.exists || card.waitForExistence(timeout: UITestTimeout.ui), "\(id) fehlt")
        XCTAssertTrue(scrollAboveBar(card, bar: app.buttons["question.next"], in: element("question.view", in: app).firstMatch),
                      "\(id) lässt sich nicht über die Leiste scrollen")
        card.tap()
    }

    /// Scrollt in kleinen Schritten, bis das Element vollständig über der unteren Leiste liegt. `isHittable` reicht
    /// nicht: Unter der Leiste meldet XCUITest SwiftUI-Elemente als antippbar, der Tipp trifft aber die Leiste.
    @discardableResult
    private func scrollAboveBar(_ target: XCUIElement, bar: XCUIElement, in container: XCUIElement,
                                maxSteps: Int = 12) -> Bool {
        guard target.exists || target.waitForExistence(timeout: UITestTimeout.ui) else { return false }
        func isClear() -> Bool {
            let limit = bar.exists ? bar.frame.minY - 12 : container.frame.maxY
            return target.frame.maxY <= limit && target.frame.minY >= container.frame.minY
        }
        var steps = 0
        while !isClear(), steps < maxSteps {
            let start = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6))
            let end = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
            start.press(forDuration: 0.05, thenDragTo: end)
            steps += 1
        }
        return isClear()
    }

    private func tapNext(in app: XCUIApplication) {
        let next = app.buttons["question.next"]
        XCTAssertTrue(next.exists || next.waitForExistence(timeout: UITestTimeout.ui), "„Weiter“ fehlt")
        XCTAssertTrue(waitUntil(timeout: 3) { next.isEnabled }, "„Weiter“ ist gesperrt")
        next.tap()
    }

    private func waitForDisappearance(_ element: XCUIElement, timeout: TimeInterval = UITestTimeout.ui) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}
