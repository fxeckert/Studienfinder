//  GalleryScreenshotTests.swift
//  StudienfinderUITests
//
//  Galerie-Screenshots der P0-Abnahme (Bauplan 13.2 P0, 12.3 Nr. 44/45): startet die App mit `-uiTestingGallery`
//  (hell und mit `-uiTestingAppearance dark`), scrollt die `IllustrationGallery` durch und schreibt je Bildschirmseite
//  ein PNG in das Verzeichnis aus der Umgebungsvariable `SF_GALLERY_DIR`. Ohne die Variable wird der Test übersprungen,
//  damit normale Testläufe keine Dateien schreiben. Aufruf:
//      TEST_RUNNER_SF_GALLERY_DIR=<Ordner> xcodebuild test-without-building … \
//          -only-testing:StudienfinderUITests/GalleryScreenshotTests
//  Ablage im Repo: docs/screenshots/ui-weg/p0/. PI kann den Test in ScreenshotTests übernehmen.

import XCTest

final class GalleryScreenshotTests: XCTestCase {
    override func setUp() async throws {
        continueAfterFailure = false
    }

    @MainActor
    func testGalleryLight() throws {
        try captureGallery(prefix: "44-galerie-hell", extraArguments: [])
    }

    @MainActor
    func testGalleryDark() throws {
        try captureGallery(prefix: "45-galerie-dunkel", extraArguments: ["-uiTestingAppearance", "dark"])
    }

    /// Höchstzahl der Bildschirmseiten; die Galerie hat heute etwa zehn.
    private static let maxPages = 30

    @MainActor
    private func captureGallery(prefix: String, extraArguments: [String]) throws {
        guard let directory = ProcessInfo.processInfo.environment["SF_GALLERY_DIR"], !directory.isEmpty else {
            throw XCTSkip("SF_GALLERY_DIR fehlt: Galerie-Screenshots werden nur auf Anforderung erzeugt.")
        }
        let folder = URL(fileURLWithPath: directory, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let app = launch(["-uiTestingGallery"] + extraArguments)
        let gallery = element("gallery.view", in: app).firstMatch
        XCTAssertTrue(gallery.waitForExistence(timeout: UITestTimeout.launch), "Galerie erscheint nicht")
        let scrollView = app.scrollViews.firstMatch
        XCTAssertTrue(scrollView.waitForExistence(timeout: UITestTimeout.ui), "Galerie hat keine Scroll-Ansicht")

        var previous: Data?
        var page = 1
        while page <= Self.maxPages {
            // Warten, bis Scrollen und Scroll-Balken ausgelaufen sind und LazyVStack/Canvas gezeichnet haben.
            Thread.sleep(forTimeInterval: 1.5)
            let screenshot = XCUIScreen.main.screenshot()
            let data = screenshot.pngRepresentation
            // Am Ende ändert ein weiteres Wischen nichts mehr: gleiches Bild → fertig, ohne Duplikat.
            if let previous, previous == data { break }
            let name = String(format: "%@-%02d", prefix, page)
            try data.write(to: folder.appendingPathComponent("\(name).png"))
            let attachment = XCTAttachment(screenshot: screenshot)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
            previous = data
            page += 1
            // Um gut eine halbe Bildschirmhöhe weiterziehen, ohne Schwung, damit die Seiten sich überlappen.
            let start = scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.82))
            let end = scrollView.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.22))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        XCTAssertGreaterThan(page, 2, "Galerie lässt sich nicht scrollen")
        XCTAssertLessThanOrEqual(page, Self.maxPages, "Ende der Galerie nicht erreicht")
    }
}
