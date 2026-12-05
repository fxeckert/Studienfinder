//  InfoSettingsUITests.swift
//  StudienfinderUITests
//
//  Info-Tab und Einstellungen nach dem Inventar in Bauplan 4.10 (12.2, Paket P1): Jede Zeile des Info-Tabs öffnet ihr
//  Ziel („Fehler melden“ nur auf Existenz, weil die Mail-App nicht zum Test gehört), „Einstellungen“ öffnet das Sheet,
//  und die Einstellungen tragen alle IDs aus 4.10. Der Import mit Code-Eingabe braucht eine echte Sicherungsdatei aus
//  der Dateiauswahl des Systems und bleibt eine manuelle Prüfung (Bauplan 11.4 Nr. 6); geprüft wird hier, dass
//  „Profil importieren“ die Dateiauswahl öffnet. Nur die fiktiven Beispielprofile P1–P3; jeder Start mit `-uiTesting`.

import XCTest

@MainActor
final class InfoSettingsUITests: XCTestCase {
    private let p1 = "P1-nsclc-egfr"

    /// Info-Tab: Pflicht-Banner oben, jede Zeile des Inventars mit ihrem Ziel, „Einstellungen“ → `settings.done`.
    func testInfoInventory() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingExample", p1, "-uiTestingTab", "info"])

        let info = element("info.view", in: app).firstMatch
        XCTAssertTrue(info.waitForExistence(timeout: UITestTimeout.launch), "Info-Tab erscheint nicht")
        XCTAssertTrue(tab("tab.info", in: app).isSelected, "Tab „Info“ ist nicht gewählt")
        XCTAssertTrue(element("notice.mandatory", in: app).firstMatch.exists, "Pflicht-Banner fehlt im Info-Tab")
        XCTAssertEqual(
            app.descendants(matching: .any).matching(identifier: "banner.exampleProfile").count, 1,
            "FIKTIV-Leiste fehlt im Info-Tab"
        )
        attachScreenshot(named: "Info")

        let destinations = [
            ("info.methodology", "methodology.view"),
            ("info.aboutData", "aboutData.view"),
            ("info.licenses", "licenses.view"),
            ("info.imprint", "imprint.view"),
            ("info.privacy", "privacy.view"),
        ]
        for (rowID, viewID) in destinations {
            let row = element(rowID, in: app).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: UITestTimeout.ui), "Zeile \(rowID) fehlt")
            XCTAssertTrue(scrollUntilHittable(row, in: info), "Zeile \(rowID) ist nicht erreichbar")
            row.tap()
            let destination = element(viewID, in: app).firstMatch
            XCTAssertTrue(destination.waitForExistence(timeout: UITestTimeout.ui), "\(rowID) öffnet \(viewID) nicht")
            attachScreenshot(named: viewID)
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(destination.waitForNonExistence(timeout: UITestTimeout.ui), "Zurück von \(viewID) klappt nicht")
        }

        // Methodik: Reihenfolge nach Entfernung (Entscheidung E1, Bauplan 6.2).
        let methodology = element("info.methodology", in: app).firstMatch
        scrollBack(until: methodology, in: info)
        methodology.tap()
        let methodologyView = element("methodology.view", in: app).firstMatch
        XCTAssertTrue(methodologyView.waitForExistence(timeout: UITestTimeout.ui))
        let orderText = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "nach Entfernung zum nächsten rekrutierenden Zentrum"))
            .firstMatch
        XCTAssertTrue(scrollUntilExists(orderText, in: methodologyView), "Abschnitt „Reihenfolge“ nennt nicht die Entfernung")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        // „Fehler melden“ nur auf Existenz (öffnet die Mail-App).
        let report = element("info.reportProblem", in: app).firstMatch
        XCTAssertTrue(report.waitForExistence(timeout: UITestTimeout.ui), "„Fehler melden“ fehlt")

        // „Einstellungen“ → Sheet mit „Fertig“.
        let settings = element("info.settings", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(settings, in: info), "„Einstellungen“ fehlt im Info-Tab")
        settings.tap()
        let done = app.buttons["settings.done"]
        XCTAssertTrue(done.waitForExistence(timeout: UITestTimeout.ui), "„Einstellungen“ öffnet das Sheet nicht")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: UITestTimeout.ui), "Einstellungen schließen nicht")
        XCTAssertTrue(info.exists)
    }

    /// Einstellungen im Beispiel: alle IDs aus 4.10; Export zeigt den Wiederherstellungscode, Import öffnet die
    /// Dateiauswahl, „Alle Daten löschen“ fragt nach.
    func testSettingsInventory() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingExample", p1, "-uiTestingSettings"])

        let done = app.buttons["settings.done"]
        XCTAssertTrue(done.waitForExistence(timeout: UITestTimeout.launch), "Einstellungen öffnen nicht")
        attachScreenshot(named: "Einstellungen")
        let scroll = app.scrollViews.firstMatch

        for id in ["settings.switchExample", "settings.export", "settings.import", "settings.appLock", "settings.deleteAll"] {
            XCTAssertTrue(scrollUntilExists(element(id, in: app).firstMatch, in: scroll), "\(id) fehlt in den Einstellungen")
        }
        XCTAssertTrue(
            element("settings.refresh", in: app).firstMatch.exists
                || element("settings.refreshUnavailable", in: app).firstMatch.exists,
            "Weder „Daten aktualisieren“ noch der Hinweis ohne Server"
        )
        // Ohne Gerätecode (Simulator je nach Zustand) steht die Warnung da und der Schalter ist aus; mit Gerätecode
        // ist der Schalter bedienbar.
        let appLock = element("settings.appLock", in: app).firstMatch
        XCTAssertTrue(
            element("settings.noPasscodeWarning", in: app).firstMatch.exists || appLock.isEnabled,
            "Ohne Gerätecode fehlt die Warnung"
        )

        // Export → Wiederherstellungscode → Fertig.
        let export = element("settings.export", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(export, in: scroll))
        export.tap()
        XCTAssertTrue(
            element("export.recoveryCode", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui),
            "Export zeigt keinen Wiederherstellungscode"
        )
        attachScreenshot(named: "Export")
        app.buttons["export.done"].tap()
        XCTAssertTrue(element("export.recoveryCode", in: app).firstMatch.waitForNonExistence(timeout: UITestTimeout.ui))

        // Import → Dateiauswahl des Systems → Abbrechen.
        let importRow = element("settings.import", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(importRow, in: scroll))
        importRow.tap()
        let cancel = app.buttons["Abbrechen"].firstMatch
        let cancelEnglish = app.buttons["Cancel"].firstMatch
        XCTAssertTrue(
            cancel.waitForExistence(timeout: UITestTimeout.ui) || cancelEnglish.exists,
            "„Profil importieren“ öffnet die Dateiauswahl nicht"
        )
        (cancel.exists ? cancel : cancelEnglish).tap()
        XCTAssertTrue(done.waitForExistence(timeout: UITestTimeout.ui), "Nach der Dateiauswahl fehlen die Einstellungen")

        // „Alle Daten löschen“ → Rückfrage mit `settings.deleteAll.confirm` → Abbrechen.
        let deleteAll = element("settings.deleteAll", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(deleteAll, in: scroll), "„Alle Daten löschen“ ist nicht erreichbar")
        deleteAll.tap()
        let confirm = app.buttons["settings.deleteAll.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: UITestTimeout.ui), "Rückfrage zum Löschen fehlt")
        app.alerts.buttons["Abbrechen"].tap()
        XCTAssertTrue(confirm.waitForNonExistence(timeout: UITestTimeout.ui))

        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: UITestTimeout.ui), "Einstellungen schließen nicht")
    }

    /// „Alle Daten löschen“ bestätigt → zurück ins Onboarding.
    func testDeleteAllReturnsToOnboarding() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingExample", p1, "-uiTestingSettings"])

        let deleteAll = element("settings.deleteAll", in: app).firstMatch
        XCTAssertTrue(deleteAll.waitForExistence(timeout: UITestTimeout.launch), "Einstellungen öffnen nicht")
        XCTAssertTrue(scrollUntilHittable(deleteAll, in: app.scrollViews.firstMatch))
        deleteAll.tap()
        let confirm = app.buttons["settings.deleteAll.confirm"].firstMatch
        XCTAssertTrue(confirm.waitForExistence(timeout: UITestTimeout.ui))
        confirm.tap()

        XCTAssertTrue(app.buttons["onboarding.next"].waitForExistence(timeout: UITestTimeout.launch), "Nach dem Löschen kommt nicht das Onboarding")
        XCTAssertFalse(app.buttons["settings.done"].exists, "Einstellungen bleiben nach dem Löschen offen")
    }

    /// Sperrbildschirm (DEBUG `-uiTestingLocked`): Titel und Knopf „Entsperren“ mit ID `lock.unlock`.
    func testLockScreen() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingExample", p1, "-uiTestingLocked"])
        let unlock = app.buttons["lock.unlock"]
        XCTAssertTrue(unlock.waitForExistence(timeout: UITestTimeout.launch), "Sperrbildschirm erscheint nicht")
        XCTAssertEqual(unlock.label, "Entsperren")
        XCTAssertTrue(
            app.staticTexts["Studienfinder ist gesperrt"].exists,
            "Titel des Sperrbildschirms fehlt"
        )
        attachScreenshot(named: "Sperrbildschirm")
    }
}
