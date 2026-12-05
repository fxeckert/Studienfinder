//  SmokeTests.swift
//  StudienfinderUITests
//
//  Rauchtests (Spezifikation Abschnitt 8, Bauplan 12.2), gemeinsame Hilfen in UITestSupport.swift:
//  (1) Onboarding mit dem FIKTIVEN Beispiel P1 → Entdecken mit Abschnitten → Studie mit Pflichthinweis → zurück.
//  (2) Onboarding mit eigenem Profil → „Mein Weg“ mit `path.continue` und `path.goal` → Einstellungen.
//  (3) Navigation des Fundaments: vier Tabs, FIKTIV-Leiste auch mit `-uiTestingOwnFixture`, Pflicht-Sheet.
//  Der Kontakt-Test im Beispielmodus zieht nach `TrialUITests` (P4), weil P4 den bisherigen Einstieg entfernt.
//  Nur die fiktiven Beispielprofile P1–P3; jeder Start läuft mit `-uiTesting` (temporärer Speicher).

import XCTest

@MainActor
final class SmokeTests: XCTestCase {
    private let exampleID = "P1-nsclc-egfr"

    /// Beispiel → „Entdecken“ → erste Studie → zurück.
    func testOnboardingExampleResultsDetailAndBack() throws {
        continueAfterFailure = false
        let app = launch()

        completeOnboarding(in: app, exampleID: exampleID)

        // Ein Beispiel startet auf „Entdecken“ (Bauplan 4.3).
        let list = element("results.list", in: app)
        XCTAssertTrue(list.waitForExistence(timeout: UITestTimeout.launch), "Liste „Entdecken“ erscheint nicht")
        XCTAssertTrue(element("banner.exampleProfile", in: app).exists, "FIKTIV-Leiste fehlt auf „Entdecken“")
        XCTAssertTrue(element("results.section.possible", in: app).waitForExistence(timeout: UITestTimeout.ui))
        attachScreenshot(named: "Entdecken")
        XCTAssertTrue(
            scrollUntilExists(element("results.section.unlikely", in: app), in: list),
            "Abschnitt „Wahrscheinlich nicht passend“ fehlt"
        )
        scrollBack(until: element("results.section.possible", in: app), in: list)

        // Erste Studie öffnen.
        let firstRow = element("results.row", in: app).firstMatch
        XCTAssertTrue(firstRow.waitForExistence(timeout: UITestTimeout.ui), "Keine Studie in der Liste")
        firstRow.tap()

        let detail = element("trialDetail.view", in: app).firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: UITestTimeout.ui), "Studie öffnet nicht")
        XCTAssertTrue(mandatoryNotice(in: app).exists, "Pflichthinweis fehlt auf der Studie")
        XCTAssertTrue(element("banner.exampleProfile", in: app).exists, "FIKTIV-Leiste fehlt auf der Studie")
        attachScreenshot(named: "Studie")

        // Zurück, ohne den Titel der Studienseite vorauszusetzen.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(list.waitForExistence(timeout: UITestTimeout.ui), "Zurück zu „Entdecken“ klappt nicht")
        XCTAssertTrue(element("results.section.possible", in: app).waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertFalse(detail.exists)
    }

    /// Eigenes Profil ohne Grunderkrankung → „Mein Weg“ mit Zahnrad → Einstellungen öffnen und schließen.
    func testOwnProfileStartsOnPathAndOpensSettings() throws {
        continueAfterFailure = false
        let app = launch()

        completeOnboarding(in: app, exampleID: nil)

        let path = element("path.view", in: app).firstMatch
        XCTAssertTrue(path.waitForExistence(timeout: UITestTimeout.launch), "„Mein Weg“ erscheint nicht")
        XCTAssertTrue(tab("tab.path", in: app).isSelected, "Tab „Mein Weg“ ist nicht gewählt")
        XCTAssertTrue(element("path.continue", in: app).firstMatch.exists, "Knopf „Weg starten“ fehlt")
        XCTAssertTrue(scrollUntilExists(element("path.goal", in: app).firstMatch, in: path), "„Bereit fürs Arztgespräch“ fehlt")
        XCTAssertFalse(element("banner.exampleProfile", in: app).exists, "Eigenes Profil darf keine FIKTIV-Leiste zeigen")
        attachScreenshot(named: "Mein Weg")

        // Das Zahnrad hängt an „Mein Weg“ (Bauplan 4.4).
        let settingsButton = app.navigationBars.buttons["toolbar.settings"]
        XCTAssertTrue(settingsButton.waitForExistence(timeout: UITestTimeout.ui), "Zahnrad fehlt auf „Mein Weg“")
        settingsButton.tap()
        let done = app.buttons["settings.done"]
        XCTAssertTrue(done.waitForExistence(timeout: UITestTimeout.ui), "Einstellungen öffnen nicht")
        attachScreenshot(named: "Einstellungen")
        XCTAssertTrue(
            scrollUntilExists(element("settings.deleteAll", in: app), in: app.collectionViews.firstMatch),
            "„Alle Daten löschen“ fehlt"
        )
        done.tap()
        XCTAssertTrue(path.waitForExistence(timeout: UITestTimeout.ui), "Zurück zu „Mein Weg“ klappt nicht")
    }

    /// Vier Tabs; die FIKTIV-Leiste steht auch bei der Test-Fixture als eigenes Profil auf jedem Tab mit Profil- oder
    /// Studieninhalt; das Pflicht-Banner öffnet das Pflicht-Sheet mit „Wie die App vorgeht“ und „Fehler melden“.
    func testTabsFixtureMarkerAndMandatoryNotice() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingOwnFixture", exampleID])

        let list = element("results.list", in: app)
        XCTAssertTrue(list.waitForExistence(timeout: UITestTimeout.launch), "Liste „Entdecken“ erscheint nicht")
        for id in ["tab.path", "tab.discover", "tab.saved", "tab.info"] {
            XCTAssertTrue(tab(id, in: app).exists, "Tab \(id) fehlt")
        }
        XCTAssertEqual(app.tabBars.buttons.count, 4, "Die Tab-Leiste hat nicht genau vier Tabs")
        XCTAssertTrue(tab("tab.discover", in: app).isSelected, "Fixture mit Grunderkrankung startet nicht auf „Entdecken“")
        XCTAssertEqual(fictionalMarkerCount(in: app), 1, "FIKTIV-Leiste fehlt auf „Entdecken“")

        // Pflicht-Sheet einen Tipp vom Banner entfernt.
        let notice = element("notice.mandatory", in: app).firstMatch
        XCTAssertTrue(notice.waitForExistence(timeout: UITestTimeout.ui), "Pflicht-Banner fehlt auf „Entdecken“")
        notice.tap()
        let sheet = element("notice.sheet", in: app).firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: UITestTimeout.ui), "Pflicht-Sheet öffnet nicht")
        // Halbe Höhe: Die Links stehen unter den fünf Absätzen; Wischen vergrößert das Sheet bzw. scrollt.
        XCTAssertTrue(
            scrollUntilExists(element("notice.methodology", in: app).firstMatch, in: sheet, maxSwipes: 4),
            "„Wie die App vorgeht“ fehlt"
        )
        XCTAssertTrue(
            scrollUntilExists(element("notice.reportProblem", in: app).firstMatch, in: sheet, maxSwipes: 4),
            "„Fehler melden“ fehlt"
        )
        attachScreenshot(named: "Pflicht-Sheet")
        app.buttons["notice.done"].tap()
        XCTAssertTrue(list.waitForExistence(timeout: UITestTimeout.ui), "Pflicht-Sheet schließt nicht")

        // Merkliste.
        tab("tab.saved", in: app).tap()
        XCTAssertTrue(element("saved.list", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui), "Merkliste erscheint nicht")
        XCTAssertTrue(element("notice.mandatory", in: app).firstMatch.exists, "Pflicht-Banner fehlt auf der Merkliste")
        XCTAssertEqual(fictionalMarkerCount(in: app), 1, "FIKTIV-Leiste fehlt auf der Merkliste")

        // Mein Weg und das Ziel „Bereit fürs Arztgespräch“.
        tab("tab.path", in: app).tap()
        let path = element("path.view", in: app).firstMatch
        XCTAssertTrue(path.waitForExistence(timeout: UITestTimeout.ui), "„Mein Weg“ erscheint nicht")
        XCTAssertEqual(fictionalMarkerCount(in: app), 1, "FIKTIV-Leiste fehlt auf „Mein Weg“")
        let goal = element("path.goal", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(goal, in: path), "„Bereit fürs Arztgespräch“ fehlt")
        goal.tap()
        XCTAssertTrue(element("ready.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui), "„Bereit fürs Arztgespräch“ öffnet nicht")
        XCTAssertEqual(fictionalMarkerCount(in: app), 1, "FIKTIV-Leiste fehlt auf „Bereit fürs Arztgespräch“")
        attachScreenshot(named: "Bereit fürs Arztgespräch (Fixture)")
    }

    // MARK: Helpers

    /// Anzahl der FIKTIV-Leisten auf dem sichtbaren Screen (Bauplan 4.5: genau eine je Screen).
    private func fictionalMarkerCount(in app: XCUIApplication) -> Int {
        app.descendants(matching: .any).matching(identifier: "banner.exampleProfile").count
    }

    /// Pflichthinweis über alle Elementarten (Banner-Knopf, Text oder Container).
    private func mandatoryNotice(in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Die Eignung prüft nur das Studienzentrum"))
            .firstMatch
    }
}
