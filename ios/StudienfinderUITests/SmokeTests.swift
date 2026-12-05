//  SmokeTests.swift
//  StudienfinderUITests
//
//  Smoke test (spec section 8): onboarding → FICTIONAL lung cancer example → results with section headers →
//  trial detail → back. The app is launched with "-uiTesting": fresh temporary storage, no app lock, the real
//  profile and Keychain stay untouched.

import XCTest

@MainActor
final class SmokeTests: XCTestCase {
    /// Matching all trials of the start snapshot can take a moment on a cold simulator.
    private let resultsTimeout: TimeInterval = 60
    private let uiTimeout: TimeInterval = 10

    func testOnboardingExampleResultsDetailAndBack() throws {
        continueAfterFailure = false
        let app = launchFreshApp()

        // Onboarding: four information pages, then the choice.
        completeOnboarding(in: app, exampleID: "P1-nsclc-egfr")

        // Results: list with the section headers.
        let list = element("results.list", in: app)
        XCTAssertTrue(list.waitForExistence(timeout: resultsTimeout), "Ergebnisliste erscheint nicht")
        XCTAssertTrue(element("banner.exampleProfile", in: app).exists, "Hinweis „Fiktives Beispielprofil“ fehlt")
        XCTAssertTrue(element("results.section.possible", in: app).waitForExistence(timeout: uiTimeout))
        attachScreenshot(named: "Ergebnisse")
        XCTAssertTrue(scrollUntilExists(element("results.section.unlikely", in: app), in: list), "Abschnitt „Wahrscheinlich nicht passend“ fehlt")
        scrollBack(until: element("results.section.possible", in: app), in: list)

        // First trial → detail.
        let firstRow = element("results.row", in: app).firstMatch
        XCTAssertTrue(firstRow.waitForExistence(timeout: uiTimeout), "Keine Studie in der Ergebnisliste")
        firstRow.tap()

        let detail = element("trialDetail.view", in: app).firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: uiTimeout), "Studiendetail öffnet nicht")
        XCTAssertTrue(app.navigationBars["Studiendetail"].exists)
        XCTAssertTrue(
            app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Die Eignung prüft nur das Studienzentrum")).firstMatch.exists,
            "Pflichthinweis fehlt im Detail"
        )
        XCTAssertTrue(element("banner.exampleProfile", in: app).exists, "Hinweis „Fiktives Beispielprofil“ fehlt im Detail")
        attachScreenshot(named: "Studiendetail")

        // Back to the list.
        app.navigationBars["Studiendetail"].buttons.element(boundBy: 0).tap()
        XCTAssertTrue(list.waitForExistence(timeout: uiTimeout), "Zurück zur Ergebnisliste klappt nicht")
        XCTAssertTrue(element("results.section.possible", in: app).waitForExistence(timeout: uiTimeout))
        XCTAssertFalse(detail.exists)
    }

    /// The FICTIONAL marker stays visible on pushed screens, and the example profile cannot be sent to a real site.
    func testExampleProfileIsMarkedAndCannotBeSent() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-uiTestingExample", "P1-nsclc-egfr", "-uiTestingTrial", "first"]
        app.launch()

        let detail = element("trialDetail.view", in: app).firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: resultsTimeout), "Studiendetail öffnet nicht")
        XCTAssertTrue(element("banner.exampleProfile", in: app).exists, "Hinweis „Fiktives Beispielprofil“ fehlt im Detail")

        let contactLink = app.buttons["Kontakt-Vorlage erstellen"]
        XCTAssertTrue(scrollUntilHittable(contactLink, in: app.scrollViews.firstMatch), "Link zur Kontakt-Vorlage fehlt")
        contactLink.tap()

        XCTAssertTrue(element("contact.exampleNotice", in: app).waitForExistence(timeout: uiTimeout), "Hinweis statt Vorlage fehlt")
        XCTAssertTrue(element("banner.exampleProfile", in: app).exists, "Hinweis „Fiktives Beispielprofil“ fehlt in der Kontakt-Vorlage")
        XCTAssertFalse(app.buttons["In Mail-App öffnen"].exists, "Beispielprofil darf nicht versendet werden")
        XCTAssertFalse(app.buttons["Text kopieren"].exists)
        attachScreenshot(named: "Kontakt-Vorlage (Beispielprofil)")
    }

    func testOwnProfileOpensProfileTabAndSettings() throws {
        continueAfterFailure = false
        let app = launchFreshApp()

        completeOnboarding(in: app, exampleID: nil)

        // An own profile starts on the Profile tab.
        XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: uiTimeout), "Profil-Tab erscheint nicht")
        XCTAssertTrue(element("profile.section.diagnosis", in: app).waitForExistence(timeout: uiTimeout))
        attachScreenshot(named: "Profil")

        // Settings sheet opens and closes.
        app.navigationBars["Profil"].buttons["toolbar.settings"].tap()
        let done = app.buttons["settings.done"]
        XCTAssertTrue(done.waitForExistence(timeout: uiTimeout), "Einstellungen öffnen nicht")
        attachScreenshot(named: "Einstellungen")
        XCTAssertTrue(scrollUntilExists(element("settings.deleteAll", in: app), in: app.collectionViews.firstMatch))
        done.tap()
        XCTAssertTrue(app.navigationBars["Profil"].waitForExistence(timeout: uiTimeout))
    }

    // MARK: Helpers

    private func launchFreshApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
        return app
    }

    /// Goes through the four information pages and confirms an example (`exampleID`) or the own profile (`nil`).
    private func completeOnboarding(in app: XCUIApplication, exampleID: String?) {
        let next = app.buttons["onboarding.next"]
        XCTAssertTrue(next.waitForExistence(timeout: resultsTimeout), "Onboarding erscheint nicht")
        for _ in 0..<4 {
            next.tap()
        }

        let option = app.buttons[exampleID.map { "onboarding.example.\($0)" } ?? "onboarding.option.own"]
        XCTAssertTrue(option.waitForExistence(timeout: uiTimeout), "Auswahl im Onboarding fehlt")
        scrollIntoView(option, in: app)
        option.tap()
        XCTAssertTrue(option.isSelected, "Auswahl wird nicht als gewählt gemeldet")
        attachScreenshot(named: "Onboarding-Auswahl")

        let confirm = app.buttons["onboarding.confirm"]
        XCTAssertTrue(confirm.isEnabled)
        confirm.tap()
    }

    /// Scrolls the onboarding page until the element is hittable (large Dynamic Type sizes).
    private func scrollIntoView(_ element: XCUIElement, in app: XCUIApplication) {
        var attempts = 0
        while !element.isHittable, attempts < 8 {
            app.scrollViews.firstMatch.swipeUp()
            attempts += 1
        }
    }

    /// Lists render rows lazily: swipe up until the element exists.
    private func scrollUntilExists(_ element: XCUIElement, in scrollable: XCUIElement) -> Bool {
        var attempts = 0
        while !element.exists, attempts < 10 {
            scrollable.swipeUp()
            attempts += 1
        }
        return element.exists
    }

    /// Swipes up until the element can be tapped.
    private func scrollUntilHittable(_ element: XCUIElement, in scrollable: XCUIElement) -> Bool {
        var attempts = 0
        while !(element.exists && element.isHittable), attempts < 15 {
            scrollable.swipeUp()
            attempts += 1
        }
        return element.exists && element.isHittable
    }

    /// Swipes down until the element is visible again.
    private func scrollBack(until element: XCUIElement, in scrollable: XCUIElement) {
        var attempts = 0
        while !(element.exists && element.isHittable), attempts < 10 {
            scrollable.swipeDown()
            attempts += 1
        }
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[identifier]
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
