//  UITestSupport.swift
//  StudienfinderUITests
//
//  Gemeinsame Hilfen aller UI-Tests (Bauplan 12.2). Eingefroren ab P0: Signaturen bleiben bis zur Integration (PI).
//
//  Jeder Start läuft mit `-uiTesting` (frischer, temporärer Speicher, keine App-Sperre; echtes Profil und Schlüsselbund
//  bleiben unberührt). Weitere Launch-Argumente: Bauplan 4.8, z. B.
//      let app = launch(["-uiTestingExample", "P1-nsclc-egfr", "-uiTestingTab", "entdecken"])
//  Testdaten sind nur die fiktiven Beispielprofile P1–P3.

import XCTest

/// Wartezeiten der UI-Tests.
enum UITestTimeout {
    /// Start mit Laden des Katalogs und erster Auswertung (kann auf einem kalten Simulator dauern).
    static let launch: TimeInterval = 60
    /// Übergänge in der App: Push, Sheet, Tabwechsel.
    static let ui: TimeInterval = 10
}

@MainActor
extension XCTestCase {
    /// Startet die App mit `-uiTesting` und den übergebenen Launch-Argumenten (fehlt `-uiTesting`, wird es vorangestellt).
    @discardableResult
    func launch(_ args: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = args.contains("-uiTesting") ? args : ["-uiTesting"] + args
        app.launch()
        return app
    }

    /// Element mit dieser Accessibility-ID, gleich welcher Art (Knopf, Text, Liste, Container).
    /// Bei mehreren Treffern `.firstMatch` verwenden.
    func element(_ id: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any)[id]
    }

    /// Knopf eines Tabs der Tab-Leiste über seine ID (`tab.path`, `tab.discover`, `tab.saved`, `tab.info`).
    /// Fällt auf den sichtbaren Titel zurück: Unter iOS 26 gibt SwiftUI die ID eines `Tab` nicht an den Knopf der
    /// Leiste weiter (geprüft mit dem Simulator iOS 26.5). UI-Tests wählen Tabs deshalb immer über diese Hilfe,
    /// nie direkt über `app.tabBars.buttons["tab.…"]`.
    func tab(_ id: String, in app: XCUIApplication) -> XCUIElement {
        let byID = app.tabBars.buttons[id]
        if byID.exists { return byID }
        let titles = ["tab.path": "Mein Weg", "tab.discover": "Entdecken", "tab.saved": "Merkliste", "tab.info": "Info"]
        return app.tabBars.buttons[titles[id] ?? id]
    }

    /// Listen zeichnen Zeilen erst beim Scrollen: wischt nach oben, bis das Element existiert.
    @discardableResult
    func scrollUntilExists(_ element: XCUIElement, in scrollable: XCUIElement, maxSwipes: Int = 10) -> Bool {
        var attempts = 0
        while !element.exists, attempts < maxSwipes {
            scrollable.swipeUp()
            attempts += 1
        }
        return element.exists
    }

    /// Wischt nach oben, bis das Element angetippt werden kann (große Schrift, Leisten über dem Inhalt).
    @discardableResult
    func scrollUntilHittable(_ element: XCUIElement, in scrollable: XCUIElement, maxSwipes: Int = 15) -> Bool {
        var attempts = 0
        while !(element.exists && element.isHittable), attempts < maxSwipes {
            scrollable.swipeUp()
            attempts += 1
        }
        return element.exists && element.isHittable
    }

    /// Wischt nach unten, bis das Element wieder sichtbar und antippbar ist.
    func scrollBack(until element: XCUIElement, in scrollable: XCUIElement, maxSwipes: Int = 10) {
        var attempts = 0
        while !(element.exists && element.isHittable), attempts < maxSwipes {
            scrollable.swipeDown()
            attempts += 1
        }
    }

    /// Geht durch das Onboarding und bestätigt ein fiktives Beispiel (`exampleID`, z. B. "P1-nsclc-egfr") oder das
    /// eigene Profil (`nil`). Tippt `onboarding.next`, bis `onboarding.confirm` erscheint (höchstens 6-mal), und
    /// funktioniert damit mit dem bisherigen und dem neuen Onboarding.
    func completeOnboarding(in app: XCUIApplication, exampleID: String?) {
        let next = app.buttons["onboarding.next"]
        let confirm = app.buttons["onboarding.confirm"]
        XCTAssertTrue(
            next.waitForExistence(timeout: UITestTimeout.launch) || confirm.exists,
            "Onboarding erscheint nicht"
        )
        var taps = 0
        while !confirm.exists, taps < 6 {
            guard next.waitForExistence(timeout: UITestTimeout.ui) else { break }
            next.tap()
            taps += 1
        }
        XCTAssertTrue(confirm.waitForExistence(timeout: UITestTimeout.ui), "„Ich habe verstanden“ erscheint nicht")

        let option = app.buttons[exampleID.map { "onboarding.example.\($0)" } ?? "onboarding.option.own"]
        XCTAssertTrue(option.waitForExistence(timeout: UITestTimeout.ui), "Auswahl im Onboarding fehlt")
        scrollUntilHittable(option, in: app.scrollViews.firstMatch, maxSwipes: 8)
        option.tap()
        XCTAssertTrue(option.isSelected, "Auswahl wird nicht als gewählt gemeldet")

        scrollUntilHittable(confirm, in: app.scrollViews.firstMatch, maxSwipes: 8)
        XCTAssertTrue(confirm.isEnabled, "„Ich habe verstanden“ ist nicht aktiv")
        confirm.tap()
    }

    /// Hängt einen Screenshot des ganzen Bildschirms an das Testergebnis (bleibt auch bei Erfolg erhalten).
    func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
