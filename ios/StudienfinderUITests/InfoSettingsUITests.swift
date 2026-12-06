//  InfoSettingsUITests.swift
//  StudienfinderUITests
//
//  Info-Tab und Einstellungen nach dem Inventar in Bauplan 4.10 (12.2, Paket P1): Jede Zeile des Info-Tabs öffnet ihr
//  Ziel („Fehler melden“ nur auf Existenz, weil die Mail-App nicht zum Test gehört), „Einstellungen“ öffnet das Sheet,
//  und die Einstellungen tragen alle IDs aus 4.10. Der Import mit Code-Eingabe braucht eine echte Sicherungsdatei aus
//  der Dateiauswahl des Systems und bleibt eine manuelle Prüfung (Bauplan 11.4 Nr. 6); geprüft wird hier, dass
//  „Profil importieren“ die Dateiauswahl öffnet. Dazu: Der Hinweis zu „Fehler melden“ steht unter dieser Zeile, der
//  Hinweis zur App-Sperre nennt nur die Methoden des Geräts, und Pflichthinweis-Sheets lassen sich nicht stapeln
//  (Methodik im Sheet ohne tippbares Banner). Nur die fiktiven Beispielprofile P1–P3; jeder Start mit `-uiTesting`.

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

        // Der Hinweis zur Mail-Vorlage steht direkt unter „Fehler melden“, vor „Einstellungen“.
        let reportFooter = text(beginningWith: "Öffnet eine E-Mail-Vorlage", in: app)
        XCTAssertTrue(reportFooter.exists, "Hinweis zu „Fehler melden“ fehlt")
        XCTAssertLessThan(report.frame.maxY, reportFooter.frame.minY, "Hinweis steht nicht unter „Fehler melden“")
        XCTAssertLessThan(reportFooter.frame.maxY, settings.frame.minY, "Hinweis steht unter „Einstellungen“")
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
        // Hinweis zur App-Sperre: ein Satz mit den Methoden dieses Geräts, ohne „Verfügbar: …“ und ohne die Aufzählung
        // aller Methoden.
        XCTAssertFalse(text(containing: "Verfügbar:", in: app).exists, "Hinweis zur App-Sperre wiederholt sich")
        XCTAssertFalse(text(containing: "Face ID, Touch ID", in: app).exists, "Hinweis nennt Methoden, die das Gerät nicht hat")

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

    /// Pflicht-Banner → „Wie die App vorgeht“ → Methodik: Die Pflichtangaben stehen dort ohne Knopf, ein zweites
    /// Pflicht-Sheet öffnet sich nicht.
    func testMethodologyInNoticeSheetHasNoNoticeButton() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingExample", p1, "-uiTestingTab", "info"])
        let info = element("info.view", in: app).firstMatch
        XCTAssertTrue(info.waitForExistence(timeout: UITestTimeout.launch), "Info-Tab erscheint nicht")

        let banner = info.buttons["notice.mandatory"].firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: UITestTimeout.ui), "Pflicht-Banner fehlt im Info-Tab")
        banner.tap()
        assertMethodologyInSheetHasNoNoticeButton(in: app)
    }

    /// Info → Methodik: Dort öffnet das Banner das Pflicht-Sheet; die Methodik in diesem Sheet zeigt die
    /// Pflichtangaben wieder ohne Knopf (höchstens ein Sheet).
    func testMethodologyFromInfoOpensNoticeSheetOnce() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingExample", p1, "-uiTestingTab", "info"])
        let info = element("info.view", in: app).firstMatch
        XCTAssertTrue(info.waitForExistence(timeout: UITestTimeout.launch), "Info-Tab erscheint nicht")

        let row = element("info.methodology", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(row, in: info), "Zeile „Methodik und Qualität“ fehlt")
        row.tap()
        let page = element("methodology.view", in: app).firstMatch
        XCTAssertTrue(page.waitForExistence(timeout: UITestTimeout.ui), "Methodik öffnet nicht")
        let banner = page.buttons["notice.mandatory"].firstMatch
        XCTAssertTrue(scrollUntilHittable(banner, in: page, maxSwipes: 25), "Aus dem Info-Tab ist das Banner der Methodik nicht tippbar")
        banner.tap()
        assertMethodologyInSheetHasNoNoticeButton(in: app)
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

    // MARK: Helpers

    /// Im offenen Pflicht-Sheet: „Wie die App vorgeht“ → ans Ende der Methodik. Dort stehen die Pflichtangaben
    /// (`notice.mandatory`) ohne Knopf, kein `notice.mandatory`-Knopf ist tippbar, und Tippen auf die Angaben öffnet kein
    /// zweites Sheet.
    private func assertMethodologyInSheetHasNoNoticeButton(
        in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line
    ) {
        let sheet = element("notice.sheet", in: app).firstMatch
        XCTAssertTrue(sheet.waitForExistence(timeout: UITestTimeout.ui), "Pflicht-Sheet öffnet nicht", file: file, line: line)
        let link = element("notice.methodology", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(link, in: sheet, maxSwipes: 4), "„Wie die App vorgeht“ fehlt", file: file, line: line)
        link.tap()

        let staticNotice = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier == %@ AND elementType != %@",
            "notice.mandatory", NSNumber(value: XCUIElement.ElementType.button.rawValue)
        )).firstMatch
        XCTAssertTrue(
            scrollUntilHittable(staticNotice, in: sheet, maxSwipes: 30),
            "Pflichtangaben fehlen auf der Methodik im Pflicht-Sheet", file: file, line: line
        )
        XCTAssertTrue(
            staticNotice.label.contains("Die Eignung prüft nur das Studienzentrum"),
            "Pflichtangaben unvollständig: \(staticNotice.label)", file: file, line: line
        )
        let tappableButtons = app.buttons.matching(identifier: "notice.mandatory").allElementsBoundByIndex.filter(\.isHittable)
        XCTAssertTrue(
            tappableButtons.isEmpty,
            "Auf der Methodik im Pflicht-Sheet ist notice.mandatory als Knopf tippbar", file: file, line: line
        )
        attachScreenshot(named: "Methodik im Pflicht-Sheet")

        staticNotice.tap()
        let sheets = app.descendants(matching: .any).matching(identifier: "notice.sheet")
        XCTAssertFalse(
            sheets.element(boundBy: 1).waitForExistence(timeout: 2),
            "Tippen auf die Pflichtangaben öffnet ein zweites Pflicht-Sheet", file: file, line: line
        )
    }

    /// Element mit diesem Teiltext im Label.
    private func text(containing value: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", value)).firstMatch
    }

    /// Element, dessen Label so beginnt.
    private func text(beginningWith value: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", value)).firstMatch
    }
}
