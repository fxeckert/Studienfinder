//  ExampleModeUITests.swift
//  StudienfinderUITests
//
//  `fictionalMarkerEverywhere` (Bauplan 12.2, 4.5; Leitplanken Z. 38): Im Beispielmodus trägt jeder Screen mit
//  Profil- oder Studieninhalt genau eine sichtbare FIKTIV-Leiste `banner.exampleProfile` – die vier Tabs, Steckbrief,
//  „Alle Angaben“, ein Detail-Editor, die Einstellungen, die Studie mit allen Unterseiten aus
//  `mandatoryNoticeOnEverySubpage`, die Merkliste und „Fragen fürs Arztgespräch“. Dasselbe mit
//  `-uiTestingOwnFixture` (Text „Testdaten“), dort zusätzlich Frage-Sheet, „Bereit fürs Arztgespräch“, Teilen,
//  Empfängerwahl und Kontakt-Vorlage – Screens, die es im Beispiel nicht gibt (kein Zielknoten, kein Kontakt, kein
//  Teilen; 4.5).
//
//  Gezählt werden nur sichtbare, antippbare Leisten: Unter einem Sheet mittlerer Höhe und unter gepushten Screens
//  bleibt die Leiste der Seite darunter im Element-Baum (abgedunkelt bzw. außerhalb des Fensters); VoiceOver liest
//  das Sheet modal. Nur die fiktiven Beispielprofile P1–P3; jeder Start läuft mit `-uiTesting`.

import XCTest

@MainActor
final class ExampleModeUITests: XCTestCase {
    private let exampleID = "P1-nsclc-egfr"
    private let copernicus = "NCT06667076"

    /// Text, den die Leiste im Beispiel trägt (VoiceOver-Label, Personenzeile).
    private let exampleText = "Frau A."
    /// Text der Leiste mit der Fixture als eigenem Profil.
    private let fixtureText = "Testdaten"

    override func setUp() async throws {
        continueAfterFailure = false
    }

    // MARK: Tests

    /// Beispielprofil P1: Tabs, Weg-Screens, Einstellungen, Merkliste, Studie mit Unterseiten.
    func testFictionalMarkerEverywhere() throws {
        try checkTabsAndPath(profile: ["-uiTestingExample", exampleID], text: exampleText, isFixture: false)
        try checkTrialPages(profile: ["-uiTestingExample", exampleID], text: exampleText, isFixture: false)
    }

    /// Fixture als eigenes Profil: dieselben Screens plus Frage-Sheet, Bereit, Teilen und Kontakt.
    func testFictionalMarkerEverywhereWithOwnFixture() throws {
        try checkTabsAndPath(profile: ["-uiTestingOwnFixture", exampleID], text: fixtureText, isFixture: true)
        try checkTrialPages(profile: ["-uiTestingOwnFixture", exampleID], text: fixtureText, isFixture: true)

        let app = launch(["-uiTestingOwnFixture", exampleID, "-uiTestingQuestion", "findings.metastatic"])
        XCTAssertTrue(element("question.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.launch),
                      "Frage-Sheet öffnet nicht")
        assertOneMarker(on: "Frage-Sheet", text: fixtureText, in: app)
    }

    // MARK: Abläufe

    private func checkTabsAndPath(profile: [String], text: String, isFixture: Bool) throws {
        let app = launch(profile + ["-uiTestingSaved", copernicus, "-uiTestingTab", "weg"])

        // Mein Weg
        let path = waitFor("path.view", in: app, timeout: UITestTimeout.launch)
        XCTAssertTrue(element("path.station.aboutYou", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui))
        assertOneMarker(on: "Mein Weg", text: text, in: app)

        // Steckbrief
        tapRevealed("path.station.disease", in: path, app: app)
        waitFor("summary.view", in: app)
        assertOneMarker(on: "Steckbrief", text: text, in: app)
        goBack(in: app)

        // Alle Angaben und ein Detail-Editor
        tapRevealed("path.allDetails", in: path, app: app)
        let section = waitFor("profile.section.diagnosis", in: app)
        assertOneMarker(on: "Alle Angaben", text: text, in: app)
        section.tap()
        XCTAssertTrue(waitUntil(section, "exists == false"), "Detail-Editor „Erkrankung“ öffnet nicht")
        assertOneMarker(on: "Detail-Editor Erkrankung", text: text, in: app)
        goBack(in: app)
        XCTAssertTrue(section.waitForExistence(timeout: UITestTimeout.ui))
        goBack(in: app)

        // Bereit fürs Arztgespräch (nur eigenes Profil: Im Beispiel entfällt der Zielknoten, 5.1)
        let goal = element("path.goal", in: app).firstMatch
        if isFixture {
            scrollBack(until: element("path.station.aboutYou", in: app).firstMatch, in: path)
            tapRevealed("path.goal", in: path, app: app)
            waitFor("ready.view", in: app)
            assertOneMarker(on: "Bereit fürs Arztgespräch", text: text, in: app)
            goBack(in: app)
        } else {
            XCTAssertFalse(goal.exists, "Zielknoten im Beispielmodus")
        }

        // Einstellungen (Sheet an der Wurzel)
        let gear = app.buttons["toolbar.settings"].firstMatch
        XCTAssertTrue(gear.waitForExistence(timeout: UITestTimeout.ui), "Zahnrad fehlt")
        gear.tap()
        let done = waitFor("settings.done", in: app)
        assertOneMarker(on: "Einstellungen", text: text, in: app)
        done.tap()
        XCTAssertTrue(waitUntil(done, "exists == false"), "Einstellungen schließen nicht")

        // Entdecken
        tab("tab.discover", in: app).tap()
        waitFor("results.list", in: app)
        assertOneMarker(on: "Entdecken", text: text, in: app)

        // Merkliste, Fragen fürs Arztgespräch, Teilen (nur eigenes Profil)
        tab("tab.saved", in: app).tap()
        let saved = waitFor("saved.list", in: app)
        XCTAssertTrue(element("saved.card.\(copernicus)", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui))
        assertOneMarker(on: "Merkliste", text: text, in: app)
        tapRevealed("saved.questions", in: saved, app: app)
        waitFor("doctorQuestions.view", in: app)
        assertOneMarker(on: "Fragen fürs Arztgespräch", text: text, in: app)
        goBack(in: app)
        if isFixture {
            tapRevealed("saved.share", in: saved, app: app)
            waitFor("savedShare.view", in: app)
            assertOneMarker(on: "Liste teilen oder drucken", text: text, in: app)
            goBack(in: app)
        }

        // Info
        tab("tab.info", in: app).tap()
        waitFor("info.view", in: app)
        assertOneMarker(on: "Info", text: text, in: app)
    }

    /// Studie und jede Unterseite aus `mandatoryNoticeOnEverySubpage`; Kontakt nur mit eigenem Profil.
    private func checkTrialPages(profile: [String], text: String, isFixture: Bool) throws {
        let app = launch(profile + ["-uiTestingTrial", copernicus])
        let detail = waitFor("trialDetail.view", in: app, timeout: UITestTimeout.launch)
        XCTAssertTrue(element("notice.mandatory", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui))
        assertOneMarker(on: "Studie", text: text, in: app)

        func open(_ link: String, page: String, name: String) {
            scrollBack(until: element("trial.originalText", in: app).firstMatch, in: detail)
            tapRevealed(link, in: detail, app: app)
            waitFor(page, in: app)
            assertOneMarker(on: name, text: text, in: app)
        }

        open("trial.more", page: "trialMore.view", name: "Mehr erfahren")
        goBack(in: app)

        open("trial.tile.open", page: "criteria.view", name: "Kriterienliste")
        let list = element("criteria.view", in: app).firstMatch
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "criteria.row.")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: UITestTimeout.ui), "Keine Zeile in der Kriterienliste")
        reveal(row, in: list, app: app)
        row.tap()
        waitFor("criterion.view", in: app)
        assertOneMarker(on: "Kriterium", text: text, in: app)
        goBack(in: app)
        goBack(in: app)

        open("trial.answerable", page: "answerable.view", name: "Können Sie beantworten")
        goBack(in: app)

        open("trial.centerClarifies", page: "centerClarifies.view", name: "Klärt das Studienzentrum")
        goBack(in: app)

        open("trial.sites", page: "sites.view", name: "Zentren")
        goBack(in: app)

        if isFixture {
            let contact = app.buttons["trial.contact"].firstMatch
            XCTAssertTrue(contact.waitForExistence(timeout: UITestTimeout.ui), "„Kontakt aufnehmen“ fehlt")
            contact.tap()
            let picker = waitFor("contactPicker.view", in: app)
            assertOneMarker(on: "Empfängerwahl", text: text, in: app)
            tapRevealed("contactPicker.general", in: picker, app: app)
            waitFor("contact.view", in: app)
            assertOneMarker(on: "Kontakt-Vorlage", text: text, in: app)
            goBack(in: app)
            goBack(in: app)
        } else {
            XCTAssertFalse(element("trial.contact", in: app).exists, "„Kontakt aufnehmen“ im Beispielmodus")
        }

        open("trial.originalText", page: "originalText.view", name: "Originaltext")
        app.buttons["originalText.done"].tap()
        XCTAssertTrue(detail.waitForExistence(timeout: UITestTimeout.ui), "Originaltext schließt nicht")
    }

    // MARK: Hilfen

    /// Genau eine sichtbare, antippbare FIKTIV-Leiste mit dem erwarteten Text. Wartet kurz, bis Übergänge (Push,
    /// Sheet) abgeschlossen sind, in denen zwei Leisten gleichzeitig sichtbar sein können.
    private func assertOneMarker(on screen: String, text: String, in app: XCUIApplication,
                                 file: StaticString = #filePath, line: UInt = #line) {
        let markers = app.descendants(matching: .any).matching(identifier: "banner.exampleProfile")
        XCTAssertTrue(markers.firstMatch.waitForExistence(timeout: UITestTimeout.ui),
                      "FIKTIV-Leiste fehlt auf „\(screen)“", file: file, line: line)
        let window = app.windows.firstMatch.frame
        func visible() -> [XCUIElement] {
            markers.allElementsBoundByIndex.filter { marker in
                guard marker.exists, marker.isHittable else { return false }
                let frame = marker.frame
                return !frame.isEmpty && window.contains(CGPoint(x: frame.midX, y: frame.midY))
            }
        }
        var current = visible()
        let deadline = Date().addingTimeInterval(5)
        while current.count != 1, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.3)
            current = visible()
        }
        XCTAssertEqual(current.count, 1, "„\(screen)“ zeigt \(current.count) FIKTIV-Leisten statt genau einer",
                       file: file, line: line)
        if let marker = current.first {
            XCTAssertTrue(marker.label.contains(text), "FIKTIV-Leiste auf „\(screen)“ ohne „\(text)“: \(marker.label)",
                          file: file, line: line)
        }
    }

    @discardableResult
    private func waitFor(_ id: String, in app: XCUIApplication, timeout: TimeInterval = UITestTimeout.ui) -> XCUIElement {
        let target = element(id, in: app).firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "\(id) erscheint nicht")
        return target
    }

    private func waitUntil(_ element: XCUIElement, _ format: String, timeout: TimeInterval = UITestTimeout.ui) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    private func goBack(in app: XCUIApplication) {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssertTrue(back.waitForExistence(timeout: UITestTimeout.ui), "Zurück-Knopf fehlt")
        back.tap()
    }

    private func tapRevealed(_ id: String, in container: XCUIElement, app: XCUIApplication) {
        let target = element(id, in: app).firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: UITestTimeout.ui), "\(id) fehlt")
        reveal(target, in: container, app: app)
        target.tap()
    }

    /// Scrollt in kleinen Schritten, bis das Element im mittleren Bereich des Fensters liegt – über einer gepinnten
    /// unteren Leiste (XCUITest meldet Elemente darunter als antippbar) und unter Navigations- und FIKTIV-Leiste.
    private func reveal(_ target: XCUIElement, in container: XCUIElement, app: XCUIApplication, maxSteps: Int = 20) {
        let window = app.windows.firstMatch.frame
        func isClear() -> Bool {
            let frame = target.frame
            return target.exists && target.isHittable
                && frame.maxY <= window.minY + window.height * 0.72
                && frame.minY >= window.minY + window.height * 0.12
        }
        var steps = 0
        while !isClear(), steps < maxSteps {
            let before = target.frame
            let below = before.minY > window.minY + window.height * 0.5
            let from = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: below ? 0.62 : 0.35))
            let to = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: below ? 0.35 : 0.62))
            from.press(forDuration: 0.05, thenDragTo: to)
            steps += 1
            // Am Anfang oder Ende der Liste bewegt sich nichts mehr: so nah wie möglich, weiter mit dem Tipp.
            if target.exists, target.frame == before, target.isHittable { break }
        }
        XCTAssertTrue(target.exists && target.isHittable, "\(target) lässt sich nicht antippbar scrollen")
    }
}
