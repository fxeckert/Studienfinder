//  TrialUITests.swift
//  StudienfinderUITests
//
//  Studie und Unterseiten (Bauplan 6.4–6.6, 12.2, P4), gemeinsame Hilfen in UITestSupport.swift:
//  (1) Beispiel P1 + COPERNICUS: Kacheln, kein Kontakt-Einstieg (auch nicht unter „Zentren“ und „Mehr erfahren“;
//      übernimmt den früheren Kontakt-Test aus SmokeTests), Notiz „Ja“ setzen und wieder entfernen, Originaltext.
//  (2) Fixture als eigenes Profil: Merken wechselt zu „Gemerkt“; „Kontakt aufnehmen“ → Empfänger → allgemeine
//      Anfrage → Kontakt-Vorlage mit sichtbarem Datenschutzhinweis.
//  (3) `mandatoryNoticeOnEverySubpage`: Pflicht-Banner auf der Studie und jeder Unterseite.
//  (4) Fixture + COPERNICUS (kein Zentrum mit eigener Adresse): Die Vorlage für ein Zentrum nennt das Zentrum und
//      den zentralen Kontakt als tatsächlichen Empfänger, nie „An: <Zentrum>“; die Adresse liegt außerhalb der EU.
//  (5) Allgemeine Anfrage an eine Adresse außerhalb der EU: „In Mail-App öffnen“ fragt erst nach; „Abbrechen“
//      öffnet nichts.
//  Nur die fiktiven Beispielprofile P1–P3; jeder Start läuft mit `-uiTesting` (temporärer Speicher).

import XCTest

@MainActor
final class TrialUITests: XCTestCase {
    private let exampleID = "P1-nsclc-egfr"
    private let copernicus = "NCT06667076"

    // MARK: Beispiel

    /// Beispiel: Kacheln, kein Kontakt-Einstieg, Notiz setzen und entfernen, Originaltext.
    func testExampleTrialTilesNoContactNotesAndOriginalText() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingExample", exampleID, "-uiTestingTrial", copernicus])
        let detail = openedTrial(in: app)
        XCTAssertEqual(fictionalMarkerCount(in: app), 1, "FIKTIV-Leiste fehlt auf der Studie")

        for kind in ["open", "met", "notMet"] {
            XCTAssertTrue(element("trial.tile.\(kind)", in: app).firstMatch.exists, "Kachel \(kind) fehlt")
        }
        XCTAssertTrue(element("profile.startOwnProfile", in: app).firstMatch.exists, "„Eigenes Profil anlegen“ fehlt in der Leiste")
        XCTAssertTrue(app.navigationBars.buttons["trial.save"].exists, "Lesezeichen in der Werkzeugleiste fehlt")
        assertNoContactEntry(in: app, on: "der Studie")
        attachScreenshot(named: "Studie (Beispiel)")

        // Zentren: keine „Anfrage an dieses Zentrum“.
        let sitesLink = element("trial.sites", in: app).firstMatch
        XCTAssertTrue(sitesLink.waitForExistence(timeout: UITestTimeout.ui), "Ortszeile fehlt")
        sitesLink.tap()
        let sites = element("sites.view", in: app).firstMatch
        XCTAssertTrue(sites.waitForExistence(timeout: UITestTimeout.ui), "„Zentren“ öffnet nicht")
        XCTAssertEqual(fictionalMarkerCount(in: app), 1, "FIKTIV-Leiste fehlt auf „Zentren“")
        for _ in 0..<4 {
            XCTAssertEqual(siteRequestCount(in: app), 0, "„Anfrage an dieses Zentrum“ im Beispielmodus")
            sites.swipeUp()
        }
        XCTAssertEqual(siteRequestCount(in: app), 0, "„Anfrage an dieses Zentrum“ im Beispielmodus")
        goBack(in: app)

        // Mehr erfahren: kein Kontakt.
        let more = element("trial.more", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(more, in: detail), "„Mehr erfahren“ fehlt")
        more.tap()
        let moreView = element("trialMore.view", in: app).firstMatch
        XCTAssertTrue(moreView.waitForExistence(timeout: UITestTimeout.ui), "„Mehr erfahren“ öffnet nicht")
        XCTAssertTrue(scrollUntilExists(element("trialMore.source", in: app).firstMatch, in: moreView), "Quelle fehlt")
        XCTAssertFalse(element("trialMore.contact", in: app).exists, "Kontakt-Zeile im Beispielmodus")
        goBack(in: app)

        // Notiz „Ja“ setzen: Knopf meldet „ausgewählt“, die Zahl in der Studie bleibt; erneutes Tippen entfernt sie.
        let answerable = element("trial.answerable", in: app).firstMatch
        scrollBack(until: answerable, in: detail)
        XCTAssertTrue(scrollUntilHittable(answerable, in: detail), "„Können Sie beantworten“ fehlt")
        let countBefore = answerable.label
        answerable.tap()
        let answerableView = element("answerable.view", in: app).firstMatch
        XCTAssertTrue(answerableView.waitForExistence(timeout: UITestTimeout.ui), "„Können Sie beantworten“ öffnet nicht")
        let yes = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@ AND identifier ENDSWITH %@", "answerable.note.", ".yes")
        ).firstMatch
        XCTAssertTrue(scrollUntilHittable(yes, in: answerableView), "Keine Frage „Als Notiz beantworten“")
        XCTAssertFalse(yes.isSelected, "Notiz ist schon gesetzt")
        yes.tap()
        XCTAssertTrue(waitUntil(yes, isSelected: true), "„Ja“ wird nicht als ausgewählt gemeldet")
        attachScreenshot(named: "Können Sie beantworten (Notiz Ja)")
        goBack(in: app)
        XCTAssertTrue(answerable.waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertEqual(answerable.label, countBefore, "Die Notiz ändert die Zahl in der Studie")

        answerable.tap()
        XCTAssertTrue(answerableView.waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertTrue(scrollUntilHittable(yes, in: answerableView))
        XCTAssertTrue(yes.isSelected, "Notiz ist nicht gespeichert")
        yes.tap()
        XCTAssertTrue(waitUntil(yes, isSelected: false), "Erneutes Tippen entfernt die Notiz nicht")
        goBack(in: app)

        // Originaltext.
        let originalLink = element("trial.originalText", in: app).firstMatch
        scrollBack(until: originalLink, in: detail)
        XCTAssertTrue(originalLink.isHittable, "„Originaltext“ fehlt")
        originalLink.tap()
        XCTAssertTrue(element("originalText.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui),
                      "Originaltext öffnet nicht")
        // Sheet in voller Höhe (`.large`): Die Leiste der Studie darunter bleibt im Element-Baum (verdeckt, nicht
        // antippbar; VoiceOver liest das Sheet modal). Sichtbar ist genau die Leiste des Sheets.
        XCTAssertEqual(fictionalMarkerCount(in: app, hittableOnly: true), 1, "FIKTIV-Leiste fehlt im Originaltext")
        attachScreenshot(named: "Originaltext")
        app.buttons["originalText.done"].tap()
        XCTAssertTrue(detail.waitForExistence(timeout: UITestTimeout.ui), "Originaltext schließt nicht")
    }

    // MARK: Eigenes Profil (Fixture)

    /// Fixture als eigenes Profil: Merken und Kontakt-Vorlage mit Datenschutzhinweis.
    func testOwnFixtureSaveAndContact() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingOwnFixture", exampleID, "-uiTestingTrial", copernicus])
        _ = openedTrial(in: app)

        let save = app.buttons["trial.save"].firstMatch
        XCTAssertTrue(save.waitForExistence(timeout: UITestTimeout.ui), "„Fürs Arztgespräch merken“ fehlt")
        XCTAssertEqual(save.label, "Fürs Arztgespräch merken")
        save.tap()
        XCTAssertTrue(waitUntil(save, label: "Gemerkt"), "Merken wechselt nicht zu „Gemerkt“")
        XCTAssertTrue(save.isSelected, "„Gemerkt“ wird nicht als ausgewählt gemeldet")
        attachScreenshot(named: "Studie (eigenes Profil, gemerkt)")

        let contact = app.buttons["trial.contact"].firstMatch
        XCTAssertTrue(contact.exists, "„Kontakt aufnehmen“ fehlt")
        contact.tap()
        let picker = element("contactPicker.view", in: app).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: UITestTimeout.ui), "Empfängerwahl öffnet nicht")
        attachScreenshot(named: "Kontakt aufnehmen")
        let general = element("contactPicker.general", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(general, in: picker), "„Allgemeine Anfrage“ fehlt")
        general.tap()

        XCTAssertTrue(element("contact.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui),
                      "Kontakt-Vorlage öffnet nicht")
        let privacy = element("contact.privacyNotice", in: app).firstMatch
        XCTAssertTrue(privacy.waitForExistence(timeout: UITestTimeout.ui), "Datenschutzhinweis fehlt")
        XCTAssertTrue(privacy.isHittable, "Datenschutzhinweis ist nicht sichtbar")
        XCTAssertTrue(app.buttons["contact.openMail"].exists, "„In Mail-App öffnen“ fehlt")
        XCTAssertEqual(fictionalMarkerCount(in: app), 1, "FIKTIV-Leiste fehlt auf der Kontakt-Vorlage (Fixture)")
        attachScreenshot(named: "Kontakt-Vorlage")
    }

    /// Zentrum ohne eigene Adresse: Der Kopf der Vorlage legt den Rückfall auf den zentralen Kontakt offen.
    func testSiteWithoutAddressDisclosesCentralContact() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingOwnFixture", exampleID, "-uiTestingTrial", copernicus])
        _ = openedTrial(in: app)
        let picker = openContactPicker(in: app)

        let site = element("contactPicker.site.0", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(site, in: picker), "Kein Zentrum in der Empfängerwahl")
        XCTAssertTrue(site.label.contains("über den zentralen Kontakt"),
                      "Empfängerwahl nennt den Umweg nicht: \(site.label)")
        site.tap()

        XCTAssertTrue(element("contact.view", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui),
                      "Kontakt-Vorlage öffnet nicht")
        let siteLine = element("contact.siteLine", in: app).firstMatch
        XCTAssertTrue(siteLine.waitForExistence(timeout: UITestTimeout.ui), "„Zentrum: …“ fehlt")
        XCTAssertTrue(siteLine.label.hasPrefix("Zentrum: "), "Zentrumszeile: \(siteLine.label)")
        let recipientLine = element("contact.recipientLine", in: app).firstMatch
        XCTAssertTrue(recipientLine.exists, "Empfängerzeile fehlt")
        let recipientText = recipientLine.label.replacingOccurrences(of: "\u{200B}", with: "")
        XCTAssertTrue(recipientText.hasPrefix("An: ") && recipientText.contains("@"),
                      "Empfängerzeile nennt keine Adresse: \(recipientText)")
        XCTAssertTrue(recipientText.hasSuffix("zentraler Kontakt der Studie"),
                      "Empfängerzeile nennt den zentralen Kontakt nicht: \(recipientText)")
        let facility = String(siteLine.label.dropFirst("Zentrum: ".count))
        XCTAssertFalse(recipientText.contains(facility), "Kopf tut so, als ginge die Anfrage an das Zentrum")
        XCTAssertTrue(element("contact.intro.outsideEU", in: app).firstMatch.exists,
                      "Kurzer EU-Hinweis im Kopf fehlt")
        attachScreenshot(named: "Kontakt-Vorlage (Zentrum ohne Adresse)")
    }

    /// Adresse außerhalb der EU: Rückfrage vor dem Öffnen der Mail-App, „Abbrechen“ öffnet nichts.
    func testOutsideEUAddressAsksBeforeOpeningMail() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingOwnFixture", exampleID, "-uiTestingTrial", copernicus])
        _ = openedTrial(in: app)
        let picker = openContactPicker(in: app)
        let general = element("contactPicker.general", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(general, in: picker), "„Allgemeine Anfrage“ fehlt")
        general.tap()
        let view = element("contact.view", in: app).firstMatch
        XCTAssertTrue(view.waitForExistence(timeout: UITestTimeout.ui), "Kontakt-Vorlage öffnet nicht")

        let openMail = app.buttons["contact.openMail"].firstMatch
        XCTAssertTrue(openMail.waitForExistence(timeout: UITestTimeout.ui), "„In Mail-App öffnen“ fehlt")
        XCTAssertTrue(openMail.isEnabled, "„In Mail-App öffnen“ ist gesperrt")
        openMail.tap()

        let cancel = app.buttons["Abbrechen"].firstMatch
        XCTAssertTrue(cancel.waitForExistence(timeout: UITestTimeout.ui), "Keine Rückfrage vor dem Öffnen der Mail-App")
        XCTAssertTrue(app.staticTexts["Mail-App trotzdem öffnen?"].firstMatch.exists, "Titel der Rückfrage fehlt")
        attachScreenshot(named: "Rückfrage außerhalb der EU")
        cancel.tap()

        XCTAssertTrue(view.waitForExistence(timeout: UITestTimeout.ui), "Kontakt-Vorlage ist nicht mehr da")
        XCTAssertTrue(openMail.waitForExistence(timeout: UITestTimeout.ui))
        XCTAssertFalse(app.alerts["Keine Mail-App verfügbar"].exists, "Nach „Abbrechen“ wurde trotzdem gesendet")
        XCTAssertFalse(app.buttons["Abbrechen"].exists, "Rückfrage schließt nicht")
    }

    // MARK: Pflicht-Banner

    /// Pflicht-Banner auf der Studie und auf jeder Unterseite (Bauplan 6.0, Leitplanken Z. 35–36).
    func testMandatoryNoticeOnEverySubpage() throws {
        continueAfterFailure = false
        let app = launch(["-uiTestingOwnFixture", exampleID, "-uiTestingTrial", copernicus])
        let detail = openedTrial(in: app)
        var checked: [String] = []

        func check(_ viewID: String) {
            let page = element(viewID, in: app).firstMatch
            XCTAssertTrue(page.waitForExistence(timeout: UITestTimeout.ui), "\(viewID) öffnet nicht")
            // Das Banner muss zur Seite selbst gehören, nicht zur Seite darunter.
            XCTAssertTrue(page.descendants(matching: .any)["notice.mandatory"].waitForExistence(timeout: UITestTimeout.ui),
                          "Pflicht-Banner fehlt auf \(viewID)")
            checked.append(viewID)
        }

        func open(_ id: String) {
            let link = element(id, in: app).firstMatch
            scrollBack(until: link, in: detail)
            XCTAssertTrue(scrollUntilHittable(link, in: detail), "\(id) fehlt")
            link.tap()
        }

        check("trialDetail.view")

        open("trial.more")
        check("trialMore.view")
        goBack(in: app)

        open("trial.tile.open")
        check("criteria.view")
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "criteria.row.")).firstMatch
        XCTAssertTrue(scrollUntilHittable(row, in: element("criteria.view", in: app).firstMatch), "Kein Kriterium")
        row.tap()
        check("criterion.view")
        XCTAssertTrue(
            scrollUntilExists(element("criterion.originalText", in: app).firstMatch,
                              in: element("criterion.view", in: app).firstMatch),
            "Originaltext des Kriteriums fehlt")
        goBack(in: app)
        goBack(in: app)

        open("trial.answerable")
        check("answerable.view")
        goBack(in: app)

        open("trial.centerClarifies")
        check("centerClarifies.view")
        goBack(in: app)

        open("trial.sites")
        check("sites.view")
        goBack(in: app)

        let contact = app.buttons["trial.contact"].firstMatch
        XCTAssertTrue(contact.waitForExistence(timeout: UITestTimeout.ui), "„Kontakt aufnehmen“ fehlt")
        contact.tap()
        check("contactPicker.view")
        let general = element("contactPicker.general", in: app).firstMatch
        XCTAssertTrue(scrollUntilHittable(general, in: element("contactPicker.view", in: app).firstMatch))
        general.tap()
        check("contact.view")
        goBack(in: app)
        goBack(in: app)

        open("trial.originalText")
        check("originalText.view")
        app.buttons["originalText.done"].tap()
        XCTAssertTrue(detail.waitForExistence(timeout: UITestTimeout.ui))

        XCTAssertEqual(checked, [
            "trialDetail.view", "trialMore.view", "criteria.view", "criterion.view", "answerable.view",
            "centerClarifies.view", "sites.view", "contactPicker.view", "contact.view", "originalText.view",
        ])
    }

    // MARK: Helpers

    /// „Kontakt aufnehmen“ → Empfängerwahl.
    private func openContactPicker(in app: XCUIApplication) -> XCUIElement {
        let contact = app.buttons["trial.contact"].firstMatch
        XCTAssertTrue(contact.waitForExistence(timeout: UITestTimeout.ui), "„Kontakt aufnehmen“ fehlt")
        contact.tap()
        let picker = element("contactPicker.view", in: app).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: UITestTimeout.ui), "Empfängerwahl öffnet nicht")
        return picker
    }

    /// Wartet auf die über `-uiTestingTrial` geöffnete Studie und den Pflichthinweis.
    private func openedTrial(in app: XCUIApplication) -> XCUIElement {
        let detail = element("trialDetail.view", in: app).firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: UITestTimeout.launch), "Studie öffnet nicht")
        XCTAssertTrue(element("notice.mandatory", in: app).firstMatch.waitForExistence(timeout: UITestTimeout.ui),
                      "Pflicht-Banner fehlt auf der Studie")
        return detail
    }

    private func goBack(in app: XCUIApplication) {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssertTrue(back.waitForExistence(timeout: UITestTimeout.ui), "Zurück-Knopf fehlt")
        back.tap()
    }

    /// Kein Kontakt-Einstieg und keine Versandknöpfe im Beispielmodus (früher SmokeTests, Kontakt im Beispiel).
    private func assertNoContactEntry(in app: XCUIApplication, on screen: String) {
        XCTAssertFalse(element("trial.contact", in: app).exists, "„Kontakt aufnehmen“ auf \(screen) im Beispielmodus")
        XCTAssertFalse(app.buttons["Kontakt aufnehmen"].exists, "„Kontakt aufnehmen“ auf \(screen) im Beispielmodus")
        XCTAssertFalse(app.buttons["In Mail-App öffnen"].exists, "„In Mail-App öffnen“ auf \(screen) im Beispielmodus")
        XCTAssertFalse(app.buttons["Text kopieren"].exists, "„Text kopieren“ auf \(screen) im Beispielmodus")
    }

    private func siteRequestCount(in app: XCUIApplication) -> Int {
        let byID = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "sites.request.")).count
        let byLabel = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Anfrage an dieses Zentrum")).count
        return byID + byLabel
    }

    private func fictionalMarkerCount(in app: XCUIApplication, hittableOnly: Bool = false) -> Int {
        let markers = app.descendants(matching: .any).matching(identifier: "banner.exampleProfile")
        guard hittableOnly else { return markers.count }
        return markers.allElementsBoundByIndex.filter(\.isHittable).count
    }

    private func waitUntil(_ element: XCUIElement, isSelected selected: Bool) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isSelected == %@", NSNumber(value: selected)),
                                                    object: element)
        return XCTWaiter().wait(for: [expectation], timeout: UITestTimeout.ui) == .completed
    }

    private func waitUntil(_ element: XCUIElement, label: String) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", label), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: UITestTimeout.ui) == .completed
    }
}
