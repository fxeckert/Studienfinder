//  ScreenshotTests.swift
//  StudienfinderUITests
//
//  Screenshot-Liste des UI-Umbaus (Bauplan 12.3, PI): Nr. 01–19 für Durchsicht und Store-Auswahl, Nr. 20–45 als
//  Audit-Ergänzung (Screens, die die Abnahme 11.4 sonst nicht erreicht). Je Nummer ein Test, damit ein Fehler nur
//  das eine Bild kostet und Läufe sich teilen lassen.
//
//  Die Bilder entstehen nur auf Anforderung: Mit der Umgebungsvariable `SF_SHOTS_DIR` (über
//  `TEST_RUNNER_SF_SHOTS_DIR=<Ordner>`) schreibt jeder Test ein PNG – 01–19 nach `<Ordner>/`, 20–45 nach
//  `<Ordner>/audit/`. Ohne die Variable werden die Tests übersprungen, damit normale Testläufe keine Dateien
//  schreiben. Aufruf:
//      TEST_RUNNER_SF_SHOTS_DIR=<Ordner> xcodebuild test-without-building … \
//          -only-testing:StudienfinderUITests/ScreenshotTests
//  Ablage im Repo: docs/screenshots/ui-weg/ und docs/screenshots/ui-weg/audit/.
//  Zusätzlich `TEST_RUNNER_SF_A11Y_AUDIT=1`: nach jedem Bild `performAccessibilityAudit()` für den Screen; alle
//  Befunde stehen mit `A11Y-AUDIT` im Log und machen den Test rot (Bauplan 11.4 Nr. 1). Ohne die Variable nur Bilder.
//
//  Feste NCT statt `first`, weil `first` bei P1 MAIN-IMAGE ist (Bauplan 1.2). Eigenes-Profil-Screens laufen mit
//  `-uiTestingOwnFixture` und zeigen die FIKTIV-Leiste „Testdaten“: Jeder Screenshot ist als fiktiv erkennbar.
//  Nur die fiktiven Beispielprofile P1–P3; jeder Start läuft mit `-uiTesting` (temporärer Speicher).

import UIKit
import XCTest

@MainActor
final class ScreenshotTests: XCTestCase {
    private let exampleID = "P1-nsclc-egfr"
    private let copernicus = "NCT06667076"
    private let harmoni7 = "NCT06767514"

    private var example: [String] { ["-uiTestingExample", exampleID] }
    private var fixture: [String] { ["-uiTestingOwnFixture", exampleID] }
    private let dark = ["-uiTestingAppearance", "dark"]
    private let ax5 = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUp() async throws {
        continueAfterFailure = false
        _ = try outputFolder()
    }

    override func tearDown() async throws {
        XCUIDevice.shared.orientation = .portrait
    }

    // MARK: 01–03 Onboarding

    func test01Start() throws {
        let app = launch(["-uiTestingOnboardingPage", "1"])
        wait(for: "onboarding.next", in: app, timeout: UITestTimeout.launch)
        try save(app, "01-start")
    }

    func test02OnboardingWissen() throws {
        let app = launch(["-uiTestingOnboardingPage", "2"])
        wait(for: "onboarding.more", in: app, timeout: UITestTimeout.launch)
        try save(app, "02-onboarding-wissen")
    }

    func test03OnboardingDaten() throws {
        let app = launch(["-uiTestingOnboardingPage", "3"])
        wait(for: "onboarding.confirm", in: app, timeout: UITestTimeout.launch)
        try save(app, "03-onboarding-daten")
    }

    // MARK: 04–12 Hauptscreens

    func test04MeinWeg() throws {
        try meinWeg(extra: [], name: "04-mein-weg")
    }

    func test05Frage() throws {
        try question(extra: [], name: "05-frage")
    }

    func test06Entdecken() throws {
        try discover(extra: [], name: "06-entdecken")
    }

    func test07Studie() throws {
        try trial(example, extra: [], name: "07-studie")
    }

    func test08StudieEigenesProfil() throws {
        try trial(fixture, extra: [], name: "08-studie-eigenes-profil")
    }

    func test09Merkliste() throws {
        let app = launch(example + ["-uiTestingSaved", "\(copernicus),\(harmoni7)", "-uiTestingTab", "merkliste"])
        wait(for: "saved.card.\(copernicus)", in: app, timeout: UITestTimeout.launch)
        try save(app, "09-merkliste")
    }

    func test10Bereit() throws {
        let app = launch(fixture + ["-uiTestingSaved", copernicus, "-uiTestingTab", "weg"])
        let path = wait(for: "path.view", in: app, timeout: UITestTimeout.launch)
        tapRevealed("path.goal", in: path, app: app)
        wait(for: "ready.view", in: app)
        try save(app, "10-bereit")
    }

    func test11Einstellungen() throws {
        let app = launch(example + ["-uiTestingSettings"])
        wait(for: "settings.done", in: app, timeout: UITestTimeout.launch)
        try save(app, "11-einstellungen")
    }

    func test12Info() throws {
        let app = launch(example + ["-uiTestingTab", "info"])
        wait(for: "info.view", in: app, timeout: UITestTimeout.launch)
        try save(app, "12-info")
    }

    // MARK: 13–19 Dunkel, AX5, Querformat

    func test13MeinWegDunkel() throws {
        try meinWeg(extra: dark, name: "13-mein-weg-dunkel")
    }

    func test14EntdeckenDunkel() throws {
        try discover(extra: dark, name: "14-entdecken-dunkel")
    }

    func test15StudieDunkel() throws {
        try trial(example, extra: dark, name: "15-studie-dunkel")
    }

    func test16FrageAX5() throws {
        try question(extra: ax5, name: "16-frage-ax5")
    }

    func test17EntdeckenAX5() throws {
        try discover(extra: ax5, name: "17-entdecken-ax5")
    }

    func test18StudieAX5() throws {
        try trial(example, extra: ax5, name: "18-studie-ax5")
    }

    func test19EntdeckenQuer() throws {
        let app = launch(example + ["-uiTestingTab", "entdecken"])
        wait(for: "trialCard.\(copernicus)", in: app, timeout: UITestTimeout.launch)
        XCUIDevice.shared.orientation = .landscapeLeft
        Thread.sleep(forTimeInterval: 1.5)
        try save(app, "19-entdecken-quer")
    }

    // MARK: 20–23 Weg (Audit)

    func test20Steckbrief() throws {
        let app = launch(example + ["-uiTestingTab", "weg"])
        let path = wait(for: "path.view", in: app, timeout: UITestTimeout.launch)
        tapRevealed("path.station.disease", in: path, app: app)
        wait(for: "summary.view", in: app)
        try save(app, "20-steckbrief", audit: true)
    }

    func test21StationErledigt() throws {
        let app = launch(fixture + ["-uiTestingQuestion", "home.place"])
        wait(for: "question.view", in: app, timeout: UITestTimeout.launch)
        let next = app.buttons["question.next"]
        XCTAssertTrue(next.waitForExistence(timeout: UITestTimeout.ui), "„Fertig“ fehlt")
        XCTAssertTrue(waitFor(next, "isEnabled == true"), "„Fertig“ ist gesperrt")
        next.tap()
        wait(for: "stationDone.view", in: app)
        try save(app, "21-station-erledigt", audit: true)
    }

    func test22AlleAngaben() throws {
        let app = allDetails()
        wait(for: "profile.section.diagnosis", in: app)
        try save(app, "22-alle-angaben", audit: true)
    }

    func test23DetailEditor() throws {
        let app = allDetails()
        let row = wait(for: "profile.section.diagnosis", in: app)
        row.tap()
        XCTAssertTrue(waitFor(row, "exists == false"), "Detail-Editor „Erkrankung“ öffnet nicht")
        try save(app, "23-detail-editor", audit: true)
    }

    // MARK: 24–33 Entdecken und Studie (Audit)

    func test24Pflichthinweis() throws {
        let app = launch(example + ["-uiTestingTab", "entdecken"])
        wait(for: "results.list", in: app, timeout: UITestTimeout.launch)
        let notice = wait(for: "notice.mandatory", in: app)
        notice.tap()
        wait(for: "notice.sheet", in: app)
        try save(app, "24-pflichthinweis", audit: true)
    }

    func test25Originaltext() throws {
        try trialSubpage(example, link: "trial.originalText", page: "originalText.view", name: "25-originaltext")
    }

    func test26Kriterien() throws {
        try trialSubpage(example, link: "trial.tile.met", page: "criteria.view", name: "26-kriterien")
    }

    func test27Kriterium() throws {
        let app = launch(example + ["-uiTestingTrial", copernicus])
        let detail = openedTrial(in: app)
        tapRevealed("trial.tile.met", in: detail, app: app)
        let list = wait(for: "criteria.view", in: app)
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "criteria.row.")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: UITestTimeout.ui), "Keine Zeile in der Kriterienliste")
        reveal(row, in: list, app: app)
        row.tap()
        wait(for: "criterion.view", in: app)
        try save(app, "27-kriterium", audit: true)
    }

    func test28KoennenSieBeantworten() throws {
        try trialSubpage(example, link: "trial.answerable", page: "answerable.view", name: "28-koennen-sie-beantworten")
    }

    func test29KlaertZentrum() throws {
        try trialSubpage(example, link: "trial.centerClarifies", page: "centerClarifies.view", name: "29-klaert-zentrum")
    }

    func test30MehrErfahren() throws {
        try trialSubpage(example, link: "trial.more", page: "trialMore.view", name: "30-mehr-erfahren")
    }

    func test31Zentren() throws {
        try trialSubpage(fixture, link: "trial.sites", page: "sites.view", name: "31-zentren")
    }

    func test32KontaktAuswahl() throws {
        let app = launch(fixture + ["-uiTestingTrial", copernicus])
        _ = openedTrial(in: app)
        tapContact(in: app)
        wait(for: "contactPicker.view", in: app)
        try save(app, "32-kontakt-auswahl", audit: true)
    }

    func test33KontaktVorlage() throws {
        let app = launch(fixture + ["-uiTestingTrial", copernicus])
        _ = openedTrial(in: app)
        tapContact(in: app)
        let picker = wait(for: "contactPicker.view", in: app)
        tapRevealed("contactPicker.general", in: picker, app: app)
        wait(for: "contact.view", in: app)
        try save(app, "33-kontakt-vorlage", audit: true)
    }

    // MARK: 34–37 Merkliste und Leerzustände (Audit)

    func test34FragenArztgespraech() throws {
        let app = launch(example + ["-uiTestingSaved", "\(copernicus),\(harmoni7)", "-uiTestingTab", "merkliste"])
        let list = wait(for: "saved.list", in: app, timeout: UITestTimeout.launch)
        tapRevealed("saved.questions", in: list, app: app)
        wait(for: "doctorQuestions.view", in: app)
        try save(app, "34-fragen-arztgespraech", audit: true)
    }

    func test35Teilen() throws {
        let app = launch(fixture + ["-uiTestingSaved", copernicus, "-uiTestingTab", "merkliste"])
        let list = wait(for: "saved.list", in: app, timeout: UITestTimeout.launch)
        tapRevealed("saved.share", in: list, app: app)
        wait(for: "savedShare.view", in: app)
        try save(app, "35-teilen", audit: true)
    }

    func test36MerklisteLeer() throws {
        let app = launch(example + ["-uiTestingTab", "merkliste"])
        wait(for: "saved.empty", in: app, timeout: UITestTimeout.launch)
        try save(app, "36-merkliste-leer", audit: true)
    }

    func test37EntdeckenOhneErkrankung() throws {
        let app = launch(["-StudienfinderResetData"])
        let start = app.buttons["onboarding.next"]
        XCTAssertTrue(start.waitForExistence(timeout: UITestTimeout.launch), "„Los geht’s“ fehlt")
        // „Los geht’s“, dann „Weiter“ auf Seite 2 bis Seite 3 mit „Ich habe verstanden“.
        let confirm = app.buttons["onboarding.confirm"]
        var taps = 0
        while !confirm.exists, taps < 3 {
            XCTAssertTrue(start.waitForExistence(timeout: UITestTimeout.ui), "„Weiter“ fehlt im Onboarding")
            start.tap()
            taps += 1
            _ = confirm.waitForExistence(timeout: 2)
        }
        XCTAssertTrue(confirm.waitForExistence(timeout: UITestTimeout.ui), "„Ich habe verstanden“ fehlt")
        XCTAssertTrue(app.buttons["onboarding.option.own"].isSelected, "Eigenes Profil ist nicht vorausgewählt")
        scrollUntilHittable(confirm, in: app.scrollViews.firstMatch, maxSwipes: 8)
        confirm.tap()
        wait(for: "path.view", in: app, timeout: UITestTimeout.launch)
        tab("tab.discover", in: app).tap()
        wait(for: "discover.empty", in: app)
        try save(app, "37-entdecken-ohne-erkrankung", audit: true)
    }

    // MARK: 38–43 Sperre und Katalogzustände (Audit)

    func test38Sperrbildschirm() throws {
        let app = launch(["-uiTestingLocked"])
        wait(for: "lock.unlock", in: app, timeout: UITestTimeout.launch)
        try save(app, "38-sperrbildschirm", audit: true)
    }

    func test39StatusDisabled() throws {
        let app = launch(["-uiTestingCatalogState", "disabled"])
        waitForText("Der Studienfinder ist vorübergehend nicht verfügbar", in: app)
        try save(app, "39-status-disabled", audit: true)
    }

    func test40StatusFailed() throws {
        let app = launch(["-uiTestingCatalogState", "failed"])
        waitForText("Das hat nicht geklappt", in: app)
        try save(app, "40-status-failed", audit: true)
    }

    func test41BannerAbgelaufen() throws {
        try catalogBanner("expired", name: "41-banner-abgelaufen")
    }

    func test42BannerUnvollstaendig() throws {
        try catalogBanner("incomplete", name: "42-banner-unvollstaendig")
    }

    func test43BannerEingeschraenkt() throws {
        try catalogBanner("degraded", name: "43-banner-eingeschraenkt")
    }

    // MARK: 44–45 Galerie (Audit)

    func test44GalerieHell() throws {
        try gallery(prefix: "44-galerie-hell", extra: [])
    }

    func test45GalerieDunkel() throws {
        try gallery(prefix: "45-galerie-dunkel", extra: dark)
    }

    // MARK: Abläufe

    private func meinWeg(extra: [String], name: String) throws {
        let app = launch(fixture + ["-uiTestingTab", "weg"] + extra)
        wait(for: "path.station.aboutYou", in: app, timeout: UITestTimeout.launch)
        try save(app, name)
    }

    private func question(extra: [String], name: String) throws {
        let app = launch(fixture + ["-uiTestingQuestion", "findings.metastatic"] + extra)
        let yes = app.buttons["answer.findings.metastatic.yes"]
        XCTAssertTrue(yes.waitForExistence(timeout: UITestTimeout.launch), "Frage nach Metastasen öffnet nicht")
        try save(app, name)
    }

    private func discover(extra: [String], name: String) throws {
        let app = launch(example + ["-uiTestingTab", "entdecken"] + extra)
        wait(for: "results.list", in: app, timeout: UITestTimeout.launch)
        wait(for: "notice.mandatory", in: app)
        try save(app, name)
    }

    private func trial(_ profile: [String], extra: [String], name: String) throws {
        let app = launch(profile + ["-uiTestingTrial", copernicus] + extra)
        _ = openedTrial(in: app)
        try save(app, name)
    }

    private func trialSubpage(_ profile: [String], link: String, page: String, name: String) throws {
        let app = launch(profile + ["-uiTestingTrial", copernicus])
        let detail = openedTrial(in: app)
        tapRevealed(link, in: detail, app: app)
        wait(for: page, in: app)
        try save(app, name, audit: true)
    }

    private func allDetails() -> XCUIApplication {
        let app = launch(example + ["-uiTestingTab", "weg"])
        let path = wait(for: "path.view", in: app, timeout: UITestTimeout.launch)
        tapRevealed("path.allDetails", in: path, app: app)
        return app
    }

    private func catalogBanner(_ state: String, name: String) throws {
        let app = launch(example + ["-uiTestingTab", "entdecken", "-uiTestingCatalogState", state])
        wait(for: "results.list", in: app, timeout: UITestTimeout.launch)
        wait(for: "notice.mandatory", in: app)
        try save(app, name, audit: true)
    }

    private func tapContact(in app: XCUIApplication) {
        let contact = app.buttons["trial.contact"].firstMatch
        XCTAssertTrue(contact.waitForExistence(timeout: UITestTimeout.ui), "„Kontakt aufnehmen“ fehlt")
        contact.tap()
    }

    /// Galerie: je Bildschirmseite ein Bild, bis ein weiteres Wischen nichts mehr ändert.
    private func gallery(prefix: String, extra: [String]) throws {
        let folder = try outputFolder().appendingPathComponent("audit", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let app = launch(["-uiTestingGallery"] + extra)
        wait(for: "gallery.view", in: app, timeout: UITestTimeout.launch)
        let scrollView = app.scrollViews.firstMatch
        XCTAssertTrue(scrollView.waitForExistence(timeout: UITestTimeout.ui), "Galerie hat keine Scroll-Ansicht")

        var previous: Data?
        var page = 1
        while page <= 30 {
            Thread.sleep(forTimeInterval: 1.5)
            let screenshot = XCUIScreen.main.screenshot()
            let data = screenshot.pngRepresentation
            if let previous, previous == data { break }
            let name = String(format: "%@-%02d", prefix, page)
            try data.write(to: folder.appendingPathComponent("\(name).png"))
            attach(screenshot, name: name)
            previous = data
            page += 1
            let start = scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.82))
            let end = scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.22))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        XCTAssertGreaterThan(page, 2, "Galerie lässt sich nicht scrollen")
    }

    // MARK: Hilfen

    /// Zielordner aus `SF_SHOTS_DIR`; ohne die Variable wird der Test übersprungen.
    private func outputFolder() throws -> URL {
        guard let directory = ProcessInfo.processInfo.environment["SF_SHOTS_DIR"], !directory.isEmpty else {
            throw XCTSkip("SF_SHOTS_DIR fehlt: Screenshots werden nur auf Anforderung erzeugt.")
        }
        return URL(fileURLWithPath: directory, isDirectory: true)
    }

    /// Wartet, bis Übergänge und Scroll-Balken ausgelaufen sind, und schreibt das Bild (Audit-Bilder in `audit/`).
    /// Mit `SF_A11Y_AUDIT=1` (über `TEST_RUNNER_SF_A11Y_AUDIT=1`) folgt nach dem Bild
    /// `performAccessibilityAudit()` für den Screen; Befunde machen den Test rot (Bauplan 11.4 Nr. 1).
    private func save(_ app: XCUIApplication, _ name: String, audit: Bool = false) throws {
        var folder = try outputFolder()
        if audit { folder.appendPathComponent("audit", isDirectory: true) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        Thread.sleep(forTimeInterval: 1.5)
        let screenshot = XCUIScreen.main.screenshot()
        try uprightPNG(screenshot).write(to: folder.appendingPathComponent("\(name).png"))
        attach(screenshot, name: name)
        if ProcessInfo.processInfo.environment["SF_A11Y_AUDIT"] == "1" {
            try runAccessibilityAudit(app, name: name)
        }
    }

    /// Sammelt erst alle Befunde (sonst endet der Test mit `continueAfterFailure = false` beim ersten) und meldet sie
    /// dann gemeinsam als einen Testfehler; jede Zeile steht zusätzlich mit `A11Y-AUDIT` im Log.
    private func runAccessibilityAudit(_ app: XCUIApplication, name: String) throws {
        var findings: [String] = []
        try app.performAccessibilityAudit { issue in
            let element = issue.element.map { String($0.debugDescription.prefix(160)) } ?? "ohne Element"
            findings.append("\(issue.auditType.rawValue) – \(issue.compactDescription) – \(element)")
            return true
        }
        for finding in findings { print("A11Y-AUDIT \(name): \(finding)") }
        if !findings.isEmpty {
            XCTFail("Accessibility-Audit \(name): \(findings.count) Befund(e)\n" + findings.joined(separator: "\n"))
        }
    }

    /// Querformat-Bilder liefert XCUITest als Hochformat-Pixel mit EXIF-Drehung; nicht jede Ansicht wertet die aus.
    /// Deshalb werden gedrehte Bilder hier aufrecht neu gezeichnet.
    private func uprightPNG(_ screenshot: XCUIScreenshot) -> Data {
        let image = screenshot.image
        guard image.imageOrientation != .up else { return screenshot.pngRepresentation }
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = true
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: image.size, format: format).pngData { _ in image.draw(at: .zero) }
    }

    private func attach(_ screenshot: XCUIScreenshot, name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Wartet auf das Element mit dieser ID und schlägt sonst fehl.
    @discardableResult
    private func wait(for id: String, in app: XCUIApplication, timeout: TimeInterval = UITestTimeout.ui) -> XCUIElement {
        let target = element(id, in: app).firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: timeout), "\(id) erscheint nicht")
        return target
    }

    private func waitForText(_ text: String, in app: XCUIApplication) {
        let label = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
        XCTAssertTrue(label.waitForExistence(timeout: UITestTimeout.launch), "„\(text)“ erscheint nicht")
    }

    private func waitFor(_ element: XCUIElement, _ format: String, timeout: TimeInterval = UITestTimeout.ui) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: format), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Studie aus `-uiTestingTrial` mit Pflicht-Banner.
    private func openedTrial(in app: XCUIApplication) -> XCUIElement {
        let detail = wait(for: "trialDetail.view", in: app, timeout: UITestTimeout.launch)
        wait(for: "notice.mandatory", in: app)
        return detail
    }

    private func tapRevealed(_ id: String, in container: XCUIElement, app: XCUIApplication) {
        let target = element(id, in: app).firstMatch
        XCTAssertTrue(target.waitForExistence(timeout: UITestTimeout.ui), "\(id) fehlt")
        reveal(target, in: container, app: app)
        target.tap()
    }

    /// Scrollt in kleinen Schritten, bis das Element im mittleren Bereich des Fensters liegt – oberhalb einer
    /// gepinnten unteren Leiste (XCUITest meldet Elemente darunter als antippbar, der Tipp träfe die Leiste) und
    /// unterhalb von Navigations- und FIKTIV-Leiste.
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
