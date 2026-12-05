//  OnboardingUITests.swift
//  StudienfinderUITests
//
//  Onboarding in drei Seiten (Bauplan 4.2, 12.2, Paket P1): Seitenpunkte, Pflichtinhalte von Seite 2 und 3, beide Wege
//  von Seite 1 mit der passenden Vorauswahl auf Seite 3, Ziel nach dem Onboarding (Beispiel → „Entdecken“, eigenes
//  Profil → „Mein Weg“ mit „Weg starten“ vom P0-Platzhalter), Startseite per `-uiTestingOnboardingPage` und
//  „Anderes Beispiel ansehen“ in den Einstellungen. Nur die fiktiven Beispielprofile P1–P3; jeder Start mit `-uiTesting`.

import XCTest

@MainActor
final class OnboardingUITests: XCTestCase {
    private let p1 = "P1-nsclc-egfr"
    private let p2 = "P2-mamma-hr-pos"
    private let p3 = "P3-als"

    /// Drei Seiten mit Seitenpunkten; Zurück nur ab Seite 2; Pflichtinhalte ohne Tippen sichtbar.
    func testThreePagesWithPageDotsAndMandatoryContent() throws {
        continueAfterFailure = false
        let app = launch()

        // Seite 1 „Start“
        let next = app.buttons["onboarding.next"]
        XCTAssertTrue(next.waitForExistence(timeout: UITestTimeout.launch), "Onboarding erscheint nicht")
        XCTAssertEqual(next.label, "Los geht’s")
        XCTAssertTrue(app.buttons["onboarding.exampleFirst"].exists, "„Erst ein fiktives Beispiel ansehen“ fehlt")
        XCTAssertEqual(pageDots(in: app).label, "Seite 1 von 3")
        XCTAssertFalse(app.buttons["onboarding.back"].exists, "Seite 1 hat keinen Zurück-Knopf")
        XCTAssertTrue(text(containing: "Studien finden – Schritt für Schritt", in: app).exists)
        XCTAssertTrue(text(containing: "Bleibt auf diesem iPhone", in: app).exists)
        XCTAssertTrue(text(containing: "Eignung prüft nur das Studienzentrum", in: app).exists)
        attachScreenshot(named: "Onboarding Seite 1")

        // Seite 2 „Gut zu wissen“
        next.tap()
        XCTAssertTrue(waitForPage(2, in: app), "Seite 2 erscheint nicht")
        XCTAssertTrue(app.buttons["onboarding.back"].exists, "Zurück-Knopf fehlt auf Seite 2")
        XCTAssertTrue(text(containing: "Eine Vorauswahl – keine Empfehlung", in: app).exists)
        XCTAssertTrue(text(containing: "Kein Medizinprodukt", in: app).exists, "„Kein Medizinprodukt“ fehlt")
        XCTAssertTrue(text(containing: "112", in: app).exists, "Notruf 112 fehlt")
        XCTAssertTrue(text(containing: "Stand: ", in: app).exists, "Datenstand fehlt")
        XCTAssertTrue(text(containing: "rund 2 %", in: app).exists, "Fehlerquote „rund 2 %“ steht nicht ohne Tippen da")
        XCTAssertTrue(text(containing: "Wahrscheinlich nicht passend", in: app).exists, "Statusname fehlt")
        XCTAssertEqual(app.buttons["onboarding.next"].label, "Weiter")
        attachScreenshot(named: "Onboarding Seite 2")

        // „Mehr erfahren“ klappt die Volltexte auf.
        let more = app.buttons["onboarding.more"]
        XCTAssertTrue(scrollUntilHittable(more, in: app.scrollViews.firstMatch), "„Mehr erfahren“ fehlt")
        more.tap()
        XCTAssertTrue(
            text(containing: "Studien, die nur in anderen Registern stehen, fehlen", in: app)
                .waitForExistence(timeout: UITestTimeout.ui),
            "„Mehr erfahren“ zeigt die Volltexte nicht"
        )

        // Zurück auf Seite 1 und wieder vor.
        app.buttons["onboarding.back"].tap()
        XCTAssertTrue(waitForPage(1, in: app), "Zurück auf Seite 1 klappt nicht")
        app.buttons["onboarding.next"].tap()
        XCTAssertTrue(waitForPage(2, in: app))

        // Seite 3 „Ihre Daten“
        app.buttons["onboarding.next"].tap()
        XCTAssertTrue(waitForPage(3, in: app), "Seite 3 erscheint nicht")
        XCTAssertTrue(text(containing: "Ihre Daten bleiben bei Ihnen", in: app).exists)
        XCTAssertTrue(text(containing: "keine Nutzungsanalyse", in: app).exists, "„keine Nutzungsanalyse“ fehlt")
        XCTAssertTrue(text(containing: "kein automatisches Backup", in: app).exists, "Hinweis „kein Backup“ fehlt")
        XCTAssertTrue(text(containing: "„Profil exportieren“", in: app).exists, "Verweis auf „Profil exportieren“ fehlt")
        XCTAssertTrue(text(containing: "So beginnen Sie", in: app).exists)
        let confirm = app.buttons["onboarding.confirm"]
        XCTAssertTrue(confirm.exists, "„Ich habe verstanden“ fehlt")
        XCTAssertEqual(confirm.label, "Ich habe verstanden")
        XCTAssertTrue(app.buttons["onboarding.restore"].exists, "„Sicherung wiederherstellen“ fehlt")
        XCTAssertFalse(app.buttons["onboarding.next"].exists, "Seite 3 hat keinen „Weiter“-Knopf")
        for id in [p1, p2, p3] {
            XCTAssertTrue(app.buttons["onboarding.example.\(id)"].exists, "Beispielkarte \(id) fehlt")
        }
        attachScreenshot(named: "Onboarding Seite 3")
    }

    /// „Erst ein fiktives Beispiel ansehen“ → Seite 2 → Seite 3 mit P1 vorausgewählt → „Entdecken“ mit FIKTIV-Leiste.
    func testExampleFirstPreselectsP1AndOpensDiscover() throws {
        continueAfterFailure = false
        let app = launch()

        let exampleFirst = app.buttons["onboarding.exampleFirst"]
        XCTAssertTrue(exampleFirst.waitForExistence(timeout: UITestTimeout.launch), "Onboarding erscheint nicht")
        exampleFirst.tap()
        XCTAssertTrue(waitForPage(2, in: app), "Der Beispiel-Weg führt nicht über Seite 2")
        app.buttons["onboarding.next"].tap()
        XCTAssertTrue(waitForPage(3, in: app), "Seite 3 erscheint nicht")

        let example = app.buttons["onboarding.example.\(p1)"]
        XCTAssertTrue(example.waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertTrue(example.isSelected, "P1 ist nicht vorausgewählt")
        XCTAssertFalse(app.buttons["onboarding.option.own"].isSelected, "Eigenes Profil darf nicht gewählt sein")

        let confirm = app.buttons["onboarding.confirm"]
        XCTAssertTrue(confirm.isEnabled)
        confirm.tap()

        XCTAssertTrue(element("results.list", in: app).waitForExistence(timeout: UITestTimeout.launch), "„Entdecken“ erscheint nicht")
        XCTAssertTrue(tab("tab.discover", in: app).isSelected, "Tab „Entdecken“ ist nicht gewählt")
        XCTAssertTrue(element("banner.exampleProfile", in: app).firstMatch.exists, "FIKTIV-Leiste fehlt")
        XCTAssertTrue(
            element("banner.exampleProfile", in: app).firstMatch.label.contains("Frau A."),
            "Die FIKTIV-Leiste nennt nicht das Beispiel P1"
        )
    }

    /// „Los geht’s“ → Seite 2 → Seite 3 mit eigenem Profil vorausgewählt → „Mein Weg“ mit „Weg starten“.
    func testStartPreselectsOwnProfileAndOpensPath() throws {
        continueAfterFailure = false
        let app = launch()

        let next = app.buttons["onboarding.next"]
        XCTAssertTrue(next.waitForExistence(timeout: UITestTimeout.launch), "Onboarding erscheint nicht")
        next.tap()
        XCTAssertTrue(waitForPage(2, in: app))
        app.buttons["onboarding.next"].tap()
        XCTAssertTrue(waitForPage(3, in: app))

        let own = app.buttons["onboarding.option.own"]
        XCTAssertTrue(own.waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertTrue(own.isSelected, "Eigenes Profil ist nicht vorausgewählt")
        XCTAssertFalse(app.buttons["onboarding.example.\(p1)"].isSelected)

        // Die Auswahl lässt sich ändern und wieder zurücksetzen (Einzelauswahl).
        let p2Card = app.buttons["onboarding.example.\(p2)"]
        scrollUntilHittable(p2Card, in: app.scrollViews.firstMatch)
        p2Card.tap()
        XCTAssertTrue(p2Card.isSelected)
        XCTAssertFalse(own.isSelected, "Einzelauswahl: Eigenes Profil bleibt gewählt")
        scrollBack(until: own, in: app.scrollViews.firstMatch)
        own.tap()
        XCTAssertTrue(own.isSelected)

        app.buttons["onboarding.confirm"].tap()

        let path = element("path.view", in: app).firstMatch
        XCTAssertTrue(path.waitForExistence(timeout: UITestTimeout.launch), "„Mein Weg“ erscheint nicht")
        XCTAssertTrue(tab("tab.path", in: app).isSelected, "Tab „Mein Weg“ ist nicht gewählt")
        let start = element("path.continue", in: app).firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: UITestTimeout.ui), "Knopf „Weg starten“ fehlt")
        XCTAssertEqual(start.label, "Weg starten")
        XCTAssertFalse(element("banner.exampleProfile", in: app).exists, "Eigenes Profil darf keine FIKTIV-Leiste zeigen")
    }

    /// `-uiTestingOnboardingPage` wählt die Startseite (Screenshots, Bauplan 4.8).
    func testOnboardingPageLaunchArgument() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingOnboardingPage", "3"])
        XCTAssertTrue(app.buttons["onboarding.confirm"].waitForExistence(timeout: UITestTimeout.launch), "Seite 3 erscheint nicht")
        XCTAssertEqual(pageDots(in: app).label, "Seite 3 von 3")
        XCTAssertTrue(app.buttons["onboarding.option.own"].isSelected, "Ohne Wahl auf Seite 1 ist das eigene Profil vorausgewählt")

        app.terminate()
        let second = launch(["-uiTestingOnboardingPage", "2"])
        XCTAssertTrue(second.buttons["onboarding.more"].waitForExistence(timeout: UITestTimeout.launch), "Seite 2 erscheint nicht")
        XCTAssertEqual(pageDots(in: second).label, "Seite 2 von 3")
    }

    /// Beispiel → Einstellungen → „Anderes Beispiel ansehen“ → anderes fiktives Beispiel, Sheet schließt sich.
    func testSwitchExampleInSettings() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingExample", p1, "-uiTestingTab", "info"])

        let settingsRow = element("info.settings", in: app).firstMatch
        XCTAssertTrue(settingsRow.waitForExistence(timeout: UITestTimeout.launch), "Zeile „Einstellungen“ fehlt im Info-Tab")
        scrollUntilHittable(settingsRow, in: app.scrollViews.firstMatch)
        settingsRow.tap()

        let switchExample = element("settings.switchExample", in: app).firstMatch
        XCTAssertTrue(switchExample.waitForExistence(timeout: UITestTimeout.ui), "„Anderes Beispiel ansehen“ fehlt")
        XCTAssertTrue(element("banner.exampleProfile", in: app).firstMatch.exists, "FIKTIV-Leiste fehlt in den Einstellungen")
        switchExample.tap()

        // Auswahl mit den anderen Beispielen (ohne das gerade gezeigte P1). Der Dialog kann dieselbe Schaltfläche
        // mehrfach im Baum führen (Aktionsblatt und Popover-Hülle), daher `firstMatch`.
        let optionP2 = app.buttons["Beispiel: Brustkrebs, hormonrezeptorpositiv"].firstMatch
        XCTAssertTrue(optionP2.waitForExistence(timeout: UITestTimeout.ui), "Beispiel P2 fehlt in der Auswahl")
        XCTAssertTrue(app.buttons["Beispiel: ALS (Amyotrophe Lateralsklerose)"].firstMatch.exists, "Beispiel P3 fehlt in der Auswahl")
        XCTAssertFalse(app.buttons["Beispiel: Lungenkrebs mit EGFR-Mutation"].firstMatch.exists, "Das aktuelle Beispiel steht in der Auswahl")
        attachScreenshot(named: "Anderes Beispiel ansehen")
        optionP2.tap()

        // `useExample` schließt die Einstellungen und zeigt „Entdecken“ mit dem neuen Beispiel.
        XCTAssertTrue(app.buttons["settings.done"].waitForNonExistence(timeout: UITestTimeout.ui), "Einstellungen schließen nicht")
        XCTAssertTrue(element("results.list", in: app).waitForExistence(timeout: UITestTimeout.launch), "„Entdecken“ erscheint nicht")
        let marker = element("banner.exampleProfile", in: app).firstMatch
        XCTAssertTrue(marker.waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertTrue(marker.label.contains("Frau B."), "Die FIKTIV-Leiste nennt nicht das Beispiel P2: \(marker.label)")
    }

    /// Eigenes Profil: kein Abschnitt „Beispielprofil“ in den Einstellungen.
    func testOwnProfileHasNoSwitchExample() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingOwnFixture", p1, "-uiTestingSettings"])
        XCTAssertTrue(app.buttons["settings.done"].waitForExistence(timeout: UITestTimeout.launch), "Einstellungen öffnen nicht")
        XCTAssertTrue(element("settings.deleteAll", in: app).firstMatch.exists)
        XCTAssertFalse(element("settings.switchExample", in: app).exists, "„Anderes Beispiel ansehen“ nur im Beispiel")
    }

    // MARK: Helpers

    private func pageDots(in app: XCUIApplication) -> XCUIElement {
        element("onboarding.pageDots", in: app).firstMatch
    }

    /// Wartet, bis die Seitenpunkte „Seite n von 3“ melden.
    private func waitForPage(_ number: Int, in app: XCUIApplication) -> Bool {
        let dots = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@ AND label == %@", "onboarding.pageDots", "Seite \(number) von 3"))
            .firstMatch
        return dots.waitForExistence(timeout: UITestTimeout.ui)
    }

    /// Text (oder anderes Element) mit diesem Teiltext im Label.
    private func text(containing value: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", value)).firstMatch
    }
}
