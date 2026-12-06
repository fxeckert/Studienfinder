//  ScreenshotTests.swift
//  StudienfinderUITests
//
//  Screenshot-Liste des UI-Umbaus (Bauplan 12.3, PI): Nr. 01–19 für Durchsicht und Store-Auswahl, Nr. 20–43 und 46
//  als Audit-Ergänzung (Screens, die die Abnahme 11.4 sonst nicht erreicht), 44/45 Galerie. Je Nummer ein Test,
//  damit ein Fehler nur das eine Bild kostet und Läufe sich teilen lassen.
//
//  Die Bilder entstehen nur auf Anforderung: Mit der Umgebungsvariable `SF_SHOTS_DIR` (über
//  `TEST_RUNNER_SF_SHOTS_DIR=<Ordner>`) schreibt jeder Test ein PNG – 01–19 nach `<Ordner>/`, 20–43 und 46 nach
//  `<Ordner>/audit/`, die Galerie 44/45 (P0-Abnahme, Bauplan 13.2) nach `<Ordner>/p0/`. Ohne die Variable werden
//  die Tests übersprungen, damit normale Testläufe keine Dateien schreiben. Aufruf:
//      TEST_RUNNER_SF_SHOTS_DIR=<Ordner> xcodebuild test-without-building … \
//          -only-testing:StudienfinderUITests/ScreenshotTests
//  Ablage im Repo: docs/screenshots/ui-weg/ mit audit/ und p0/.
//  Zusätzlich `TEST_RUNNER_SF_A11Y_AUDIT=1`: nach jedem Bild `performAccessibilityAudit()` für den Screen; Befunde
//  stehen mit `A11Y-AUDIT` im Log und machen den Test rot (Bauplan 11.4 Nr. 1), ausgenommene Befunde stehen mit
//  `A11Y-AUDIT-IGNORED` und Grund im Log (darunter die benannten Messartefakte aus `namedExceptions`, Bauplan 11.4).
//  Ohne die Variable nur Bilder.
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
        // Die gesperrte Zeile „Liste teilen oder drucken“ steht am Ort des Bildes an der Tab-Leiste.
        try save(app, "09-merkliste", auditFocus: ["saved.share"], focusContainer: wait(for: "saved.list", in: app))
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
        XCTAssertTrue(next.waitForExistence(timeout: UITestTimeout.ui), "„Station abschließen“ fehlt")
        XCTAssertEqual(next.label, "Station abschließen")
        XCTAssertTrue(waitFor(next, "isEnabled == true"), "„Station abschließen“ ist gesperrt")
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

    // MARK: 46 Einzelfrage (Audit)

    /// Einzelfrage aus dem Steckbrief (R14): „Abbrechen“ statt „Später weiter“, „Station …“ ohne Fortschritt, „Fertig“.
    func test46Einzelfrage() throws {
        let app = launch(fixture + ["-uiTestingTab", "weg"])
        let path = wait(for: "path.view", in: app, timeout: UITestTimeout.launch)
        tapRevealed("path.station.disease", in: path, app: app)
        let summary = wait(for: "summary.view", in: app)
        tapRevealed("summary.question.disease.course", in: summary, app: app)
        wait(for: "question.view", in: app)
        XCTAssertTrue(courseAnswer(in: app).waitForExistence(timeout: UITestTimeout.ui), "Einzelfrage öffnet nicht")
        XCTAssertEqual(app.buttons["question.later"].label, "Abbrechen")
        XCTAssertEqual(app.buttons["question.next"].label, "Fertig")
        try save(app, "46-einzelfrage", audit: true)
    }

    // MARK: 44–45 Galerie (P0-Abnahme, Ablage p0/)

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

    /// Frage im Weg, auf die eine weitere offene Frage folgt (Fortschritt „Frage k von n“, Knopf „Weiter“). P1 hat
    /// bei den Befunden alles beantwortet; dort hieße der Knopf „Station abschließen“.
    private func question(extra: [String], name: String) throws {
        let app = launch(fixture + ["-uiTestingQuestion", "disease.course"] + extra)
        XCTAssertTrue(courseAnswer(in: app).waitForExistence(timeout: UITestTimeout.launch), "Frage nach dem Verlauf öffnet nicht")
        let next = app.buttons["question.next"]
        XCTAssertTrue(next.waitForExistence(timeout: UITestTimeout.ui), "„Weiter“ fehlt")
        XCTAssertEqual(next.label, "Weiter", "Auf die Frage folgt keine weitere offene Frage")
        try save(app, name)
    }

    private func courseAnswer(in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "answer.disease.course.")).firstMatch
    }

    private func discover(extra: [String], name: String) throws {
        let app = launch(example + ["-uiTestingTab", "entdecken"] + extra)
        wait(for: "results.list", in: app, timeout: UITestTimeout.launch)
        wait(for: "notice.mandatory", in: app)
        try save(app, name)
    }

    private func trial(_ profile: [String], extra: [String], name: String) throws {
        let app = launch(profile + ["-uiTestingTrial", copernicus] + extra)
        let detail = openedTrial(in: app)
        // Kacheln und Verweiszeilen stehen am Ort des Bildes an oder unter der unteren Leiste.
        try save(app, name, auditFocus: ["trial.tile.met", "trial.answerable", "trial.centerClarifies", "trial.more"],
                 focusContainer: detail)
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

    /// Galerie: je Bildschirmseite ein Bild nach `p0/`, bis ein weiteres Wischen nichts mehr ändert.
    private func gallery(prefix: String, extra: [String]) throws {
        let folder = try outputFolder().appendingPathComponent("p0", isDirectory: true)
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
    /// `auditFocus`: Abschnitte, die zusätzlich in der Bildschirmmitte geprüft werden (`runAccessibilityAudit`);
    /// gescrollt wird in `focusContainer` (sonst in der ersten Scroll-Ansicht).
    private func save(
        _ app: XCUIApplication, _ name: String, audit: Bool = false,
        auditFocus: [String] = [], focusContainer: XCUIElement? = nil
    ) throws {
        var folder = try outputFolder()
        if audit { folder.appendPathComponent("audit", isDirectory: true) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        Thread.sleep(forTimeInterval: 1.5)
        let screenshot = XCUIScreen.main.screenshot()
        try uprightPNG(screenshot).write(to: folder.appendingPathComponent("\(name).png"))
        attach(screenshot, name: name)
        if ProcessInfo.processInfo.environment["SF_A11Y_AUDIT"] == "1" {
            try runAccessibilityAudit(app, name: name, focus: auditFocus, container: focusContainer)
        }
    }

    /// Sammelt erst alle Befunde (sonst endet der Test mit `continueAfterFailure = false` beim ersten) und meldet sie
    /// dann gemeinsam als einen Testfehler; jede Zeile steht zusätzlich mit `A11Y-AUDIT` im Log.
    /// Der Handler gibt immer `true` zurück (das Audit selbst bricht nie ab); ob ein Befund zählt, entscheidet
    /// `exemption(for:in:section:)` nach den Ausnahmen in Bauplan 11.4. Ausgenommene Befunde stehen mit
    /// `A11Y-AUDIT-IGNORED` und Grund im Log, damit sie nachprüfbar bleiben.
    ///
    /// Leisten-Nähe wird nicht großzügig verworfen, sondern in der Bildschirmmitte nachgemessen (`reveal()`), jeweils
    /// in einem Kontrast-Durchgang, der nur die Zeile des Abschnitts zählt (der Rest ist im ersten Durchgang am Ort des
    /// Bildes geprüft; nach dem Scrollen läge oben Inhalt hinter Navigations- und FIKTIV-Leiste):
    /// • `focus`: IDs von Abschnitten, die am Ort des Bildes an oder unter einer Leiste liegen (Abschnitte ganz außerhalb
    ///   des Bildes werden übersprungen). Kontrastbefunde des ersten Durchgangs in ihrer Zeile gelten als ersetzt.
    /// • Kontrastbefunde in der unteren Bildhälfte (Verlauf über der schwebenden Tab-Leiste) zählen erst, wenn sie
    ///   auch mittig auftreten; lässt sich das Element nicht dorthin scrollen, zählt der ursprüngliche Befund.
    /// Nur Kontrast, weil die übrigen Prüfungen (gesehen an „Text clipped“ auf 07) die Scroll-Ansicht nach oben
    /// zurücksetzen; Rahmen und gemessenes Bild passten dann nicht mehr zusammen.
    private func runAccessibilityAudit(
        _ app: XCUIApplication, name: String, focus: [String], container: XCUIElement?
    ) throws {
        var findings: [String] = []
        var ignored: [String] = []
        var lowerContrast: [(label: String, line: String)] = []
        let window = app.windows.firstMatch.frame
        let scroller = container ?? app.windows.firstMatch
        // Zeilen der Fokus-Abschnitte am Ort des Bildes.
        let focusRows = focus.map { element($0, in: app).firstMatch }.filter { $0.exists }.map { $0.frame }
        func audit(
            pass: String, types: XCUIAccessibilityAuditType = .all, section: CGRect? = nil, deferLower: Bool = false
        ) throws {
            let zones = AuditZones(app, focusRows: section == nil ? focusRows : [])
            if section == nil { print("A11Y-AUDIT-ZONES \(name): Fenster \(zones.window), Leisten \(zones.bars)") }
            // Bild für die Pixelmessung der benannten Kontrast-Ausnahmen: erst bei Bedarf und einmal je Durchgang.
            // Ein Bild unmittelbar vor dem Audit ließ die Kontrastbefunde ohne Element zurück.
            var image: UIImage?
            let currentImage = { () -> UIImage in
                if let image { return image }
                let shot = XCUIScreen.main.screenshot().image
                image = shot
                return shot
            }
            try app.performAccessibilityAudit(for: types) { [self] issue in
                // Nur die erste Zeile der Beschreibung (danach folgt der Teilbaum), damit jeder Befund eine Logzeile ist.
                let element = issue.element.map {
                    String(($0.debugDescription.split(separator: "\n").first ?? "").prefix(160))
                } ?? "ohne Element"
                let detail = String(issue.detailedDescription.replacingOccurrences(of: "\n", with: " ").prefix(220))
                let line = "\(pass)\(issue.auditType.rawValue) – \(issue.compactDescription) – \(element) – \(detail)"
                if let reason = exemption(for: issue, in: zones, section: section)
                    ?? namedException(for: issue, screen: name, image: currentImage) {
                    ignored.append("\(line) – \(reason)")
                } else if deferLower, issue.auditType == .contrast, let target = issue.element, target.exists,
                          !target.label.isEmpty, target.frame.midY > window.midY {
                    lowerContrast.append((target.label, line))
                } else {
                    findings.append(line)
                }
                return true
            }
        }
        func recheck(_ target: XCUIElement, pass: String) throws -> CGRect? {
            guard revealSoftly(target, in: scroller, app: app) else { return nil }
            Thread.sleep(forTimeInterval: 1.5)
            let row = target.frame
            print("A11Y-AUDIT-FOCUS \(name): \(pass) \(row)")
            attach(XCUIScreen.main.screenshot(), name: "\(name) [\(pass)]")
            try audit(pass: "[\(pass)] ", types: .contrast, section: row)
            return row
        }

        try audit(pass: "", deferLower: true)
        for id in focus {
            let target = element(id, in: app).firstMatch
            guard target.waitForExistence(timeout: 2) else {
                print("A11Y-AUDIT-FOCUS \(name): \(id) fehlt, kein weiterer Durchgang")
                continue
            }
            // Nur Abschnitte, die im Bild stehen (an oder unter der Leiste); bei großer Schrift liegen sie oft weit
            // unterhalb und gehören nicht zu diesem Screenshot.
            guard window.intersects(target.frame) else {
                print("A11Y-AUDIT-FOCUS \(name): \(id) nicht im Bild (\(target.frame)), kein weiterer Durchgang")
                continue
            }
            if try recheck(target, pass: id) == nil {
                findings.append("[\(id)] Fokus-Abschnitt lässt sich nicht ins Fenster scrollen: \(target.frame)")
                attach(XCUIScreen.main.screenshot(), name: "\(name) [\(id)] nicht ins Fenster scrollbar")
            }
        }
        var covered: [CGRect] = []
        for (label, line) in lowerContrast {
            let target = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
            if target.exists, covered.contains(where: { $0.intersects(target.frame) }) {
                ignored.append("\(line) – Zeile schon mittig nachgeprüft")
                continue
            }
            let before = findings.count
            guard target.exists, let row = try recheck(target, pass: "nachgeprüft: \(label.prefix(40))") else {
                findings.append(line)
                continue
            }
            covered.append(row)
            if findings.count == before {
                ignored.append("\(line) – untere Bildhälfte; mittig nachgeprüft ohne Befund")
            }
        }
        for line in ignored { print("A11Y-AUDIT-IGNORED \(name): \(line)") }
        for finding in findings { print("A11Y-AUDIT \(name): \(finding)") }
        if !findings.isEmpty {
            // Letzter Schritt des Tests: ohne Abbruch melden, sonst startet der Test-Runner nach jedem roten Audit neu.
            continueAfterFailure = true
            XCTFail("Accessibility-Audit \(name): \(findings.count) Befund(e)\n" + findings.joined(separator: "\n"))
        }
    }

    /// Tatsächliche Rahmen, an denen das Audit nicht den Text, sondern Leiste oder Systemfläche misst (Bauplan 11.4).
    /// Bewusst nicht nach oben erweitert: Was über der Leiste steht, wird geprüft.
    private struct AuditZones {
        let window: CGRect
        /// Tab-Leiste und untere Leiste (`actionBar`, BottomActionBar.swift), soweit vorhanden.
        let bars: [CGRect]
        /// Elemente der Leisten selbst (Tabs, Knöpfe): Die werden geprüft, nicht ausgenommen.
        let barElements: [CGRect]
        let navigationBars: [CGRect]
        /// Zeilen, die ein Fokus-Durchgang mittig auf Kontrast prüft.
        let focusRows: [CGRect]

        @MainActor
        init(_ app: XCUIApplication, focusRows: [CGRect]) {
            self.focusRows = focusRows
            window = app.windows.firstMatch.frame
            var barQueries = app.otherElements.matching(identifier: "actionBar").allElementsBoundByIndex
            let tabBar = app.tabBars.firstMatch
            if tabBar.exists { barQueries.append(tabBar) }
            let present = barQueries.filter { $0.exists }
            bars = present.map { $0.frame }.filter { !$0.isEmpty }
            barElements = present.flatMap { $0.descendants(matching: .any).allElementsBoundByIndex.map { $0.frame } }
            navigationBars = app.navigationBars.allElementsBoundByIndex.filter { $0.exists }.map { $0.frame }
                .filter { !$0.isEmpty }
        }

        func isBarElement(_ frame: CGRect) -> Bool {
            barElements.contains { abs($0.minX - frame.minX) < 0.5 && abs($0.minY - frame.minY) < 0.5
                && abs($0.width - frame.width) < 0.5 && abs($0.height - frame.height) < 0.5 }
        }
    }

    /// Ausnahmen nach Bauplan 11.4 Nr. 1; nil heißt: Der Befund zählt.
    /// (1) Kontrast oder abgeschnittener Text an einem Element des Inhalts, das Tab-Leiste oder untere Leiste schneidet
    ///     oder nicht ganz im Fenster liegt (gemessen wird dort die Leiste bzw. nichts). Elemente der Leisten selbst
    ///     zählen.
    /// (2) Dynamic Type an Elementen der Navigationsleisten und am „Fertig“ der Sheets (Systemleisten).
    /// (3) Im Fokus-Durchgang (`section`): Elemente außerhalb der Zeile des Abschnitts. Im ersten Durchgang:
    ///     Kontrast in der Zeile eines Fokus-Abschnitts, weil der Fokus-Durchgang sie mittig prüft.
    private func exemption(
        for issue: XCUIAccessibilityAuditIssue, in zones: AuditZones, section: CGRect?
    ) -> String? {
        guard let element = issue.element, element.exists else { return nil }
        let frame = element.frame
        let overlapsRow = { (row: CGRect) in frame.maxY > row.minY && frame.minY < row.maxY }
        if let section, !overlapsRow(section) {
            return "außerhalb des Fokus-Abschnitts (im ersten Durchgang geprüft)"
        }
        if issue.auditType == .contrast, zones.focusRows.contains(where: overlapsRow) {
            return "Zeile eines Fokus-Abschnitts, Kontrast im Fokus-Durchgang mittig geprüft"
        }
        switch issue.auditType {
        case .contrast, .textClipped:
            if zones.bars.contains(where: { $0.intersects(frame) }), !zones.isBarElement(frame) {
                return "schneidet Tab- oder untere Leiste"
            }
            if !zones.window.contains(frame) { return "liegt nicht ganz im Fenster" }
        case .dynamicType:
            if zones.navigationBars.contains(where: { $0.intersects(frame) }) { return "in Navigationsleiste" }
            if element.identifier.hasSuffix(".done") { return "„Fertig“ eines Sheets" }
        default:
            break
        }
        return nil
    }

    /// Benannte Messartefakte (Bauplan 11.4 Nr. 1, Korrekturrunde nach der Schlussprüfung); nil heißt: Der Befund
    /// zählt. Jede Ausnahme nennt Prüfung, Element und Grund und ist so eng wie möglich gefasst (Bildschirm, Elementart,
    /// Beschriftung). Kontrast-Ausnahmen gelten nur, wenn die Pixelmessung im Bild des Durchgangs mindestens 4,5:1
    /// ergibt (`pixelContrast`); sonst zählt der Befund.
    private func namedException(
        for issue: XCUIAccessibilityAuditIssue, screen: String, image: () -> UIImage
    ) -> String? {
        guard let element = issue.element, element.exists else { return nil }
        let label = element.label
        switch issue.auditType {
        case .contrast:
            let what: String
            var measured = element.frame
            if element.elementType == .staticText, label == "FIKTIV" {
                what = "FIKTIV-Kennzeichnung (ink auf page, rechnerisch 13,9:1)"
            } else if element.elementType == .staticText, ["01-", "02-", "03-"].contains(where: { screen.hasPrefix($0) }) {
                what = "Onboarding-Fließtext (inkSecondary auf page, rechnerisch 7,1:1)"
            } else if element.elementType == .staticText, label == "Weiß nicht", element.frame.width > 300,
                      ["05-", "46-"].contains(where: { screen.hasPrefix($0) }) {
                // Antwortkarte (ein Element samt Piktogramm): Unter 3:1 liegen nur die Zeilen des dekorativen
                // Dokument-Piktogramms (docLine, für VoiceOver verborgen). Gemessen wird die Textfläche rechts davon
                // (Innenabstand 12 + Piktogramm 68 + Abstand 14 bei Standardschrift).
                what = "Antwortkarte „Weiß nicht“ (Text ink auf card; Piktogrammzeilen in docLine sind dekorativ)"
                measured = element.frame.divided(atDistance: 90, from: .minXEdge).remainder
            } else {
                return nil
            }
            guard let ratio = Self.pixelContrast(in: measured, of: image()), ratio >= 4.5 else { return nil }
            return "Messartefakt: \(what); Pixelmessung im Bild \(String(format: "%.1f", ratio)):1"
        case .dynamicType:
            // Systemtextstile ohne Begrenzung (Typo.meta/cardTitle/footnote, keine `dynamicTypeSize`-Klammer, kein
            // `minimumScaleFactor`); die Kartentexte wachsen in 17-entdecken-ax5 sichtbar mit.
            // `\s` auch für die geschützten Leerzeichen in „ca. 288 km“ (`ResultsFormat.distance`).
            let cardFooter = label.range(of: #"^\d+\sKriteri(en|um)\soffen$"#, options: .regularExpression) != nil
                || label.range(of: #"^.+\s·\s(ca\.|unter)\s\d+\skm$"#, options: .regularExpression) != nil
                || label.hasPrefix("Ausschlusskriterium trifft laut Ihren Angaben zu")
            if cardFooter { return "Messartefakt: Kartenfuß in Typo.meta (Systemtextstil, wächst in 17-entdecken-ax5)" }
            if label == "Fürs Arztgespräch" { return "Messartefakt: Abschnittskopf Merkliste in Typo.cardTitle (Systemtextstil)" }
            if label == "Hinweise ausblenden", element.elementType == .button {
                return "Messartefakt: Systemknopf im Hinweiskasten (Standardschrift, Systemtextstil)"
            }
            if let reason = noticeSheetRow(element, screen: screen) { return reason }
            return nil
        case .textClipped:
            if element.identifier == "notice.done", element.elementType == .button {
                return "Messartefakt: Systemknopf „Fertig“ der Sheet-Leiste (Glas), Text im Bild vollständig (24-pflichthinweis)"
            }
            if let reason = noticeSheetRow(element, screen: screen) { return reason }
            return nil
        default:
            return nil
        }
    }

    /// Zeilen der Liste im Pflichthinweis-Sheet (24, mittlere Höhe): Typo.body mit vertikalem `fixedSize` in einer
    /// scrollbaren Liste. Bei größerer Schrift wächst die Zeile und die Liste scrollt; das Audit misst am unteren
    /// Sheet-Rand „Text clipped“ bzw. „Dynamic Type partially unsupported“.
    private func noticeSheetRow(_ element: XCUIElement, screen: String) -> String? {
        let rows = ["Die Eignung prüft nur das Studienzentrum. Die App", "Von KI aufbereitet – maßgeblich",
                    "Diese Aufbereitung kann Fehler enthalten", "Stand: "]
        guard screen.hasPrefix("24-"), element.elementType == .staticText,
              rows.contains(where: { element.label.hasPrefix($0) }) else { return nil }
        return "Messartefakt: Zeile der scrollbaren Liste im Pflichthinweis-Sheet (Typo.body, wächst mit, Liste scrollt)"
    }

    /// Kontrast zwischen hellstem und dunkelstem Pixel im Rahmen (WCAG-Formel, sRGB). Für Text auf einfarbiger Fläche
    /// ist das Schrift gegen Hintergrund (geglättete Kantenpixel liegen dazwischen). nil, wenn der Rahmen nicht im Bild
    /// liegt.
    private static func pixelContrast(in frame: CGRect, of image: UIImage) -> Double? {
        guard let cgImage = image.cgImage else { return nil }
        let scale = image.scale
        let rect = CGRect(x: frame.minX * scale, y: frame.minY * scale, width: frame.width * scale,
                          height: frame.height * scale).integral
            .intersection(CGRect(x: 0, y: 0, width: cgImage.width, height: cgImage.height))
        guard !rect.isEmpty, let crop = cgImage.cropping(to: rect),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let width = crop.width
        let height = crop.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return false }
            context.draw(crop, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        func linear(_ value: UInt8) -> Double {
            let channel = Double(value) / 255
            return channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        var darkest = 1.0
        var lightest = 0.0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let luminance = 0.2126 * linear(pixels[index]) + 0.7152 * linear(pixels[index + 1])
                + 0.0722 * linear(pixels[index + 2])
            darkest = min(darkest, luminance)
            lightest = max(lightest, luminance)
        }
        return (lightest + 0.05) / (darkest + 0.05)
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

    /// Wie `reveal()`, aber ohne Testfehler (für das Nachmessen im Audit); false, wenn das Element nicht ganz im
    /// Fenster landet. Elemente, die höher als das halbe Fenster sind (große Schrift), gelten als mittig, sobald ihre
    /// Oberkante im mittleren Bereich liegt.
    private func revealSoftly(_ target: XCUIElement, in container: XCUIElement, app: XCUIApplication) -> Bool {
        let window = app.windows.firstMatch.frame
        func isClear() -> Bool {
            let frame = target.frame
            return target.exists && target.isHittable
                && (frame.maxY <= window.minY + window.height * 0.72 || frame.height > window.height * 0.5)
                && frame.minY >= window.minY + window.height * 0.12
        }
        var steps = 0
        while target.exists, !isClear(), steps < 12 {
            let before = target.frame
            let below = before.minY > window.minY + window.height * 0.5
            let from = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: below ? 0.62 : 0.35))
            let to = container.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: below ? 0.35 : 0.62))
            from.press(forDuration: 0.05, thenDragTo: to)
            steps += 1
            if target.exists, target.frame == before { break }
        }
        return target.exists && window.contains(target.frame)
    }
}
