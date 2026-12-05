//  DiscoverSavedUITests.swift
//  StudienfinderUITests
//
//  UI-Tests von P3 (Bauplan 12.2): Entdecken, Merkliste, Fragen fürs Arztgespräch, Teilen und „Bereit fürs
//  Arztgespräch“. Gemeinsame Hilfen in UITestSupport.swift; Tabs immer über `tab(_:in:)`.
//  • Merken auf „Entdecken“ → Karte auf der Merkliste
//  • Beispiel: „Liste teilen oder drucken“ deaktiviert; Fixture als eigenes Profil: Hinweis „Der Text verlässt die App“,
//    Schalter `saved.share.personal` aus, Standardtext ohne Einordnung
//  • leere Merkliste, Entdecken ohne Grunderkrankung, Info-Sheet der Reihenfolge
//  • `path.goal` → `ready.view` (Platzhalter von P0 bzw. Weg von P2)
//  • `mandatoryNoticeOnSavedScreens`: Pflicht-Banner auf `results.list`, `saved.list`, `doctorQuestions.view`
//  Dazu Screenshots der P3-Screens (hell, dunkel, AX5) nur auf Anforderung: Mit der Umgebungsvariable
//  `SF_P3_SHOTS_DIR` (über `TEST_RUNNER_SF_P3_SHOTS_DIR=<Ordner>`) schreiben die `testCapture…`-Tests PNGs dorthin,
//  ohne sie werden sie übersprungen. Nur die fiktiven Beispielprofile P1–P3.

import XCTest

@MainActor
final class DiscoverSavedUITests: XCTestCase {
    private let exampleID = "P1-nsclc-egfr"
    private let copernicus = "NCT06667076"
    private let mainImage = "NCT06302777"

    override func setUp() async throws {
        continueAfterFailure = false
    }

    // MARK: Entdecken → Merkliste

    /// Merken auf der Karte → der Knopf meldet „ausgewählt“ → die Merkliste zeigt die Karte.
    func testSaveFromDiscoverShowsCardInSavedList() throws {
        let app = launch(["-uiTestingExample", exampleID, "-uiTestingTab", "entdecken"])
        let list = element("results.list", in: app).firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: UITestTimeout.launch), "„Entdecken“ erscheint nicht")
        XCTAssertTrue(element("trialCard.\(copernicus)", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui))

        let save = app.buttons["trialCard.save.\(copernicus)"]
        XCTAssertTrue(scrollUntilHittable(save, in: list), "Merken-Knopf von COPERNICUS fehlt")
        XCTAssertFalse(save.isSelected, "COPERNICUS ist schon gemerkt")
        XCTAssertEqual(save.label, "COPERNICUS merken")
        save.tap()
        XCTAssertTrue(waitFor(save, "isSelected == true"), "Merken-Knopf meldet nicht „ausgewählt“")
        XCTAssertEqual(save.label, "COPERNICUS von der Merkliste entfernen")

        tab("tab.saved", in: app).tap()
        let savedList = element("saved.list", in: app).firstMatch
        XCTAssertTrue(savedList.waitForExistence(timeout: UITestTimeout.ui), "Merkliste erscheint nicht")
        XCTAssertTrue(element("saved.card.\(copernicus)", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui),
                      "Gemerkte Studie fehlt auf der Merkliste")
        XCTAssertFalse(element("saved.empty", in: app).exists)
        attachScreenshot(named: "Merkliste mit COPERNICUS")
    }

    // MARK: Teilen

    /// Beispielprofil: „Liste teilen oder drucken“ ist sichtbar, aber deaktiviert (E3).
    func testExampleShareIsDisabled() throws {
        let app = launch(["-uiTestingExample", exampleID, "-uiTestingSaved", copernicus, "-uiTestingTab", "merkliste"])
        let savedList = element("saved.list", in: app).firstMatch
        XCTAssertTrue(savedList.waitForExistence(timeout: UITestTimeout.launch), "Merkliste erscheint nicht")
        XCTAssertTrue(element("saved.card.\(copernicus)", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui))
        let share = element("saved.share", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(share, in: savedList), "„Liste teilen oder drucken“ fehlt")
        XCTAssertFalse(share.isEnabled, "Teilen ist im Beispiel nicht gesperrt")
        XCTAssertTrue(share.label.contains("Mit eigenem Profil verfügbar"))
        share.tap()
        XCTAssertFalse(element("savedShare.view", in: app).firstMatch.waitForExistence(timeout: 2), "Teilen öffnet im Beispiel")
    }

    /// Fixture als eigenes Profil: Hinweis oben, Schalter aus, Standardtext ohne Einordnung; mit Schalter mit Einordnung.
    func testFixtureShareShowsNoticeAndPersonalToggleOff() throws {
        let app = launch(["-uiTestingOwnFixture", exampleID, "-uiTestingSaved", copernicus, "-uiTestingTab", "merkliste"])
        let savedList = element("saved.list", in: app).firstMatch
        XCTAssertTrue(savedList.waitForExistence(timeout: UITestTimeout.launch), "Merkliste erscheint nicht")
        let share = app.buttons["saved.share"]
        XCTAssertTrue(scrollUntilHittable(share, in: savedList), "„Liste teilen oder drucken“ fehlt")
        XCTAssertTrue(share.isEnabled)
        share.tap()

        XCTAssertTrue(element("savedShare.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui),
                      "Teilen-Seite öffnet nicht")
        let warning = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Der Text verlässt die App")).firstMatch
        XCTAssertTrue(warning.waitForExistence(timeout: UITestTimeout.ui), "Hinweis „Der Text verlässt die App“ fehlt")
        let toggle = app.switches["saved.share.personal"]
        XCTAssertTrue(toggle.waitForExistence(timeout: UITestTimeout.ui), "Schalter fehlt")
        XCTAssertEqual(toggle.value as? String, "0", "Schalter ist nicht standardmäßig aus")
        XCTAssertTrue(hasVisibleFictionalMarker(in: app), "FIKTIV-Leiste fehlt auf der Teilen-Seite")

        let preview = element("saved.share.preview", in: app).firstMatch
        XCTAssertTrue(preview.exists, "Vorschau fehlt")
        XCTAssertTrue(preview.label.contains(copernicus))
        XCTAssertFalse(preview.label.contains("Einordnung"), "Standardtext enthält eine Einordnung")
        XCTAssertTrue(app.buttons["saved.share.send"].exists, "„Teilen“ fehlt")
        XCTAssertTrue(app.buttons["saved.share.print"].exists, "„Drucken“ fehlt")
        XCTAssertTrue(app.buttons["saved.share.copy"].exists, "„Kopieren“ fehlt")
        attachScreenshot(named: "Teilen (Fixture)")

        // Der Schalter selbst sitzt rechts; ein Tipp auf die Mitte träfe nur die Beschriftung.
        let inner = toggle.switches.firstMatch
        if inner.exists, inner.isHittable { inner.tap() } else {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        }
        XCTAssertTrue(waitFor(toggle, "value == '1'"), "Schalter lässt sich nicht einschalten")
        XCTAssertTrue(waitFor(preview, "label CONTAINS 'Einordnung'"), "Einordnung fehlt mit Schalter")
    }

    // MARK: Leerzustände

    func testEmptySavedListShowsEmptyState() throws {
        let app = launch(["-uiTestingExample", exampleID, "-uiTestingTab", "merkliste"])
        XCTAssertTrue(element("saved.list", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.launch))
        XCTAssertTrue(element("saved.empty", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui),
                      "Leere Merkliste zeigt keinen Leerzustand")
        XCTAssertFalse(element("saved.questions", in: app).exists)
        XCTAssertFalse(element("saved.share", in: app).exists)
        XCTAssertTrue(hasVisibleFictionalMarker(in: app), "FIKTIV-Leiste fehlt auf der Merkliste")
    }

    /// Eigenes Profil ohne Grunderkrankung: „Ihr Weg beginnt hier“ mit „Weg starten“.
    func testDiscoverWithoutDiseaseShowsEmptyState() throws {
        let app = launch()
        completeOnboarding(in: app, exampleID: nil)
        XCTAssertTrue(element("path.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.launch))
        tab("tab.discover", in: app).tap()
        let empty = element("discover.empty", in: app).firstMatch
        XCTAssertTrue(empty.waitForExistence(timeout: UITestTimeout.ui), "Leerzustand ohne Grunderkrankung fehlt")
        XCTAssertTrue(app.staticTexts["Ihr Weg beginnt hier"].exists)
        XCTAssertTrue(app.buttons["Weg starten"].exists)
        XCTAssertFalse(element("results.row", in: app).exists)
    }

    // MARK: Abschnitte und Reihenfolge

    /// Abschnittsköpfe, Reihenfolge „Nach Entfernung sortiert“ mit Info-Sheet, Karte mit Link-ID; Beispiel-CTA am Ende.
    func testDiscoverSectionsOrderingAndExampleCTA() throws {
        let app = launch(["-uiTestingExample", exampleID, "-uiTestingTab", "entdecken"])
        let list = element("results.list", in: app).firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: UITestTimeout.launch))
        XCTAssertTrue(hasVisibleFictionalMarker(in: app), "FIKTIV-Leiste fehlt auf „Entdecken“")
        XCTAssertTrue(element("results.section.possible", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertTrue(app.staticTexts["Nach Entfernung sortiert"].exists)

        // Nach Entfernung: MAIN-IMAGE (Frankfurt) vor COPERNICUS (Stuttgart).
        let first = element("trialCard.\(mainImage)", in: app).firstMatch
        let second = element("trialCard.\(copernicus)", in: app).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: UITestTimeout.ui) && second.exists)
        XCTAssertLessThan(first.frame.minY, second.frame.minY, "Karten nicht nach Entfernung sortiert")

        let info = app.buttons["discover.orderInfo"]
        XCTAssertTrue(info.isHittable)
        info.tap()
        let sheet = element("discover.infoSheet", in: app).firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: UITestTimeout.ui), "Info zur Reihenfolge öffnet nicht")
        XCTAssertTrue(app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Die Reihenfolge ist keine Empfehlung")).firstMatch.exists)
        app.buttons["discover.infoSheet.done"].tap()
        XCTAssertTrue(waitFor(sheet, "exists == false"))

        XCTAssertTrue(scrollUntilExists(element("results.section.unlikely", in: app).firstMatch, in: list))
        let otherArea = element("results.section.otherArea", in: app).firstMatch
        XCTAssertTrue(scrollUntilExists(otherArea, in: list), "Abschnitt „Anderer Krankheitsbereich“ fehlt")
        XCTAssertTrue(scrollUntilExists(app.buttons["profile.startOwnProfile"], in: list), "„Eigenes Profil anlegen“ fehlt")
    }

    // MARK: Bereit fürs Arztgespräch

    /// `path.goal` → „Bereit fürs Arztgespräch“ mit Weg- und Merkliste-Zeile; „Fragen“ öffnet die Fragen.
    func testPathGoalOpensReadyChecklist() throws {
        let app = launch(["-uiTestingOwnFixture", exampleID, "-uiTestingSaved", copernicus, "-uiTestingTab", "weg"])
        let path = element("path.view", in: app).firstMatch
        XCTAssertTrue(path.waitForExistence(timeout: UITestTimeout.launch), "„Mein Weg“ erscheint nicht")
        let goal = element("path.goal", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(goal, in: path), "„Bereit fürs Arztgespräch“ fehlt")
        goal.tap()

        let ready = element("ready.view", in: app).firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: UITestTimeout.ui), "„Bereit fürs Arztgespräch“ öffnet nicht")
        XCTAssertTrue(hasVisibleFictionalMarker(in: app), "FIKTIV-Leiste fehlt auf „Bereit“")
        let pathRow = app.buttons["ready.path"]
        XCTAssertTrue(pathRow.exists, "Weg-Zeile fehlt")
        XCTAssertTrue(pathRow.label.hasPrefix("Mein Weg: "))
        let savedRow = app.buttons["ready.saved"]
        XCTAssertTrue(savedRow.exists, "Merkliste-Zeile fehlt")
        XCTAssertTrue(savedRow.label.contains("1 Studie"))
        XCTAssertFalse((savedRow.value as? String ?? "").contains("erledigt"), "Merkliste trägt einen Haken")
        XCTAssertTrue(app.buttons["ready.share"].exists, "Teilen-Zeile fehlt beim eigenen Profil")
        attachScreenshot(named: "Bereit fürs Arztgespräch")

        let questions = app.buttons["ready.questions"]
        XCTAssertTrue(scrollUntilHittable(questions, in: ready), "Fragen-Zeile fehlt")
        questions.tap()
        XCTAssertTrue(element("doctorQuestions.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui))
    }

    // MARK: Pflicht-Banner (Regel 6.0)

    /// `notice.mandatory` sichtbar auf „Entdecken“, der Merkliste und „Fragen fürs Arztgespräch“.
    func testMandatoryNoticeOnSavedScreens() throws {
        let app = launch(["-uiTestingExample", exampleID, "-uiTestingSaved", "\(copernicus),\(mainImage)",
                          "-uiTestingTab", "entdecken"])
        XCTAssertTrue(element("results.list", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.launch))
        XCTAssertTrue(visibleMandatoryNotice(in: app), "Pflicht-Banner fehlt auf „Entdecken“")

        tab("tab.saved", in: app).tap()
        let savedList = element("saved.list", in: app).firstMatch
        XCTAssertTrue(savedList.waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertTrue(visibleMandatoryNotice(in: app), "Pflicht-Banner fehlt auf der Merkliste")

        let questions = app.buttons["saved.questions"]
        XCTAssertTrue(scrollUntilHittable(questions, in: savedList), "„Fragen fürs Arztgespräch“ fehlt")
        XCTAssertTrue(questions.label.contains("Fragen"))
        questions.tap()
        let doctor = element("doctorQuestions.view", in: app).firstMatch
        XCTAssertTrue(doctor.waitForExistence(timeout: UITestTimeout.ui), "Fragen fürs Arztgespräch öffnen nicht")
        XCTAssertTrue(visibleMandatoryNotice(in: app), "Pflicht-Banner fehlt auf „Fragen fürs Arztgespräch“")
        XCTAssertTrue(hasVisibleFictionalMarker(in: app), "FIKTIV-Leiste fehlt auf „Fragen fürs Arztgespräch“")
        XCTAssertTrue(element("doctorQuestions.card.\(copernicus)", in: app).firstMatch.exists)
        attachScreenshot(named: "Fragen fürs Arztgespräch")
    }

    // MARK: Screenshots (nur mit SF_P3_SHOTS_DIR)

    func testCaptureP3ScreensLight() throws {
        try captureScreens(suffix: "hell", extra: [])
    }

    func testCaptureP3ScreensDark() throws {
        try captureScreens(suffix: "dunkel", extra: ["-uiTestingAppearance", "dark"])
    }

    func testCaptureP3ScreensAX5() throws {
        try captureScreens(
            suffix: "ax5", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"],
            pages: 6, listEnd: false
        )
    }

    // MARK: Helpers

    /// `listEnd`: auch das Ende von „Entdecken“ (bei AX5 zu lang: Die UI-Abfrage läuft nach rund 40 Wischern in eine
    /// Zeitüberschreitung, deshalb dort nur die ersten Seiten).
    private func captureScreens(suffix: String, extra: [String], pages: Int = 3, listEnd: Bool = true) throws {
        guard let directory = ProcessInfo.processInfo.environment["SF_P3_SHOTS_DIR"], !directory.isEmpty else {
            throw XCTSkip("SF_P3_SHOTS_DIR fehlt: P3-Screenshots werden nur auf Anforderung erzeugt.")
        }
        let folder = URL(fileURLWithPath: directory, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let saved = "\(copernicus),\(mainImage)"

        // Entdecken (Beispiel), durchgescrollt; „Anderer Krankheitsbereich“ aufgeklappt.
        var app = launch(["-uiTestingExample", exampleID, "-uiTestingTab", "entdecken"] + extra)
        var scroll = element("results.list", in: app).firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: UITestTimeout.launch))
        try capturePages("entdecken", suffix: suffix, in: scroll, folder: folder, pages: pages)
        // Ende der Liste: „Anderer Krankheitsbereich“ eingeklappt, „Eigenes Profil anlegen“; dann aufgeklappt.
        let startOwn = app.buttons["profile.startOwnProfile"]
        if listEnd, scrollUntilHittable(startOwn, in: scroll, maxSwipes: 40) {
            try capture("entdecken-ende-\(suffix)", folder: folder)
            let otherArea = element("results.section.otherArea", in: app).firstMatch.buttons.firstMatch
            scrollBack(until: otherArea, in: scroll)
            if otherArea.exists, otherArea.isHittable {
                otherArea.tap()
                try capture("entdecken-aufgeklappt-\(suffix)", folder: folder)
            }
        }

        // Merkliste (Beispiel) mit zwei Studien, dann „Fragen fürs Arztgespräch“.
        app = launch(["-uiTestingExample", exampleID, "-uiTestingSaved", saved, "-uiTestingTab", "merkliste"] + extra)
        scroll = element("saved.list", in: app).firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: UITestTimeout.launch))
        try capturePages("merkliste", suffix: suffix, in: scroll, folder: folder, pages: pages)
        let questions = app.buttons["saved.questions"]
        if scrollUntilHittable(questions, in: scroll) {
            questions.tap()
            let doctor = element("doctorQuestions.view", in: app).firstMatch
            XCTAssertTrue(doctor.waitForExistence(timeout: UITestTimeout.ui))
            try capturePages("fragen", suffix: suffix, in: app.scrollViews.firstMatch, folder: folder, pages: pages)
        }

        // Leere Merkliste.
        app = launch(["-uiTestingExample", exampleID, "-uiTestingTab", "merkliste"] + extra)
        XCTAssertTrue(element("saved.empty", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.launch))
        try capture("merkliste-leer-\(suffix)", folder: folder)

        // Teilen und „Bereit“ mit der Fixture als eigenem Profil.
        app = launch(["-uiTestingOwnFixture", exampleID, "-uiTestingSaved", saved, "-uiTestingTab", "merkliste"] + extra)
        scroll = element("saved.list", in: app).firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: UITestTimeout.launch))
        let share = app.buttons["saved.share"]
        if scrollUntilHittable(share, in: scroll) {
            share.tap()
            XCTAssertTrue(element("savedShare.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui))
            try capturePages("teilen", suffix: suffix, in: app.scrollViews.firstMatch, folder: folder, pages: pages)
        }
        tab("tab.path", in: app).tap()
        let path = element("path.view", in: app).firstMatch
        XCTAssertTrue(path.waitForExistence(timeout: UITestTimeout.ui))
        let goal = element("path.goal", in: app).firstMatch
        if scrollUntilHittable(goal, in: path) {
            goal.tap()
            let ready = element("ready.view", in: app).firstMatch
            XCTAssertTrue(ready.waitForExistence(timeout: UITestTimeout.ui))
            try capturePages("bereit", suffix: suffix, in: ready, folder: folder, pages: pages)
        }

        // Entdecken ohne Grunderkrankung (eigenes leeres Profil).
        app = launch(extra)
        completeOnboarding(in: app, exampleID: nil)
        XCTAssertTrue(element("path.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.launch))
        tab("tab.discover", in: app).tap()
        XCTAssertTrue(element("discover.empty", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui))
        try capture("entdecken-ohne-erkrankung-\(suffix)", folder: folder)
    }

    /// Bis zu `pages` Bildschirmseiten mit Überlappung; Schluss, wenn sich das Bild nicht mehr ändert.
    private func capturePages(_ name: String, suffix: String, in scroll: XCUIElement, folder: URL, pages: Int) throws {
        var previous: Data?
        for page in 0..<pages {
            Thread.sleep(forTimeInterval: 1.2)
            let data = XCUIScreen.main.screenshot().pngRepresentation
            if let previous, previous == data { break }
            try data.write(to: folder.appendingPathComponent(String(format: "%@-%@-%02d.png", name, suffix, page + 1)))
            previous = data
            // Start über der unteren Leiste (dort läge sonst ein Knopf, und der Wisch scrollte nicht).
            let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65))
            let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
    }

    private func capture(_ name: String, folder: URL) throws {
        Thread.sleep(forTimeInterval: 1.2)
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appendingPathComponent("\(name).png"))
    }

    /// Wartet, bis das Prädikat für das Element gilt.
    private func waitFor(_ element: XCUIElement, _ format: String, timeout: TimeInterval = UITestTimeout.ui) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Ein Pflicht-Banner ist auf dem sichtbaren Screen antippbar (nicht nur in einem verdeckten Tab oder Stack).
    private func visibleMandatoryNotice(in app: XCUIApplication) -> Bool {
        let notices = app.descendants(matching: .any).matching(identifier: "notice.mandatory")
        guard notices.firstMatch.waitForExistence(timeout: UITestTimeout.ui) else { return false }
        return notices.allElementsBoundByIndex.contains { $0.isHittable }
    }

    /// Eine FIKTIV-Leiste liegt sichtbar im Fenster (Bauplan 4.5).
    private func hasVisibleFictionalMarker(in app: XCUIApplication) -> Bool {
        let window = app.windows.firstMatch.frame
        let markers = app.descendants(matching: .any).matching(identifier: "banner.exampleProfile")
        guard markers.firstMatch.waitForExistence(timeout: UITestTimeout.ui) else { return false }
        return markers.allElementsBoundByIndex.contains { marker in
            let frame = marker.frame
            return !frame.isEmpty && window.contains(CGPoint(x: frame.midX, y: frame.midY))
        }
    }
}
