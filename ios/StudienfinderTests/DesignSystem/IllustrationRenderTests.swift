//  IllustrationRenderTests.swift
//  StudienfinderTests
//
//  Zeichnet jede Illustration D1–D16 (Bauplan 3.3) in Hell und Dunkel mit `ImageRenderer`:
//  • Jede Zeichnung läuft durch (ungültige SVG-Pfaddaten lösen in DEBUG eine Assertion aus).
//  • `Canvas` löst die dynamischen `Palette`-Farben gegen die Umgebung auf, und die Regel „Linien auf hellen Flächen“
//    (3.2) hält: Pixelproben an Stellen, die im Dunkelmodus sonst hell auf hell stünden.
//  • Sichtprüfung: Mit der Umgebungsvariable `SF_RENDER_DIR` (über xcodebuild `TEST_RUNNER_SF_RENDER_DIR=…`) schreibt
//    `writesRenderings` jede Illustration mit Faktor 3 hell und dunkel als PNG in diesen Ordner; ohne Variable
//    wird der Test übersprungen.

import Foundation
import SwiftUI
import Testing
import UIKit
import Catalog
@testable import Studienfinder

@MainActor
@Suite("Illustrationen: zeichnen in Hell und Dunkel")
struct IllustrationRenderTests {
    /// Zielordner der Sichtprüfung oder nil.
    nonisolated static var renderDirectory: URL? {
        guard let path = ProcessInfo.processInfo.environment["SF_RENDER_DIR"], !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path, isDirectory: true)
    }

    @Test("Jede Illustration zeichnet in Hell und Dunkel")
    func rendersEveryIllustration() throws {
        for item in RenderItem.allCases {
            for scheme in [ColorScheme.light, .dark] {
                let renderer = ImageRenderer(content: item.sheet.environment(\.colorScheme, scheme))
                renderer.scale = 1
                let image = try #require(renderer.uiImage, "\(item.rawValue) lässt sich nicht zeichnen")
                #expect(image.size.width >= 40 && image.size.height >= 40, "\(item.rawValue): \(image.size)")
            }
        }
    }

    @Test("Sichtprüfung: alle Illustrationen als PNG (Faktor 3) nach SF_RENDER_DIR",
          .enabled(if: IllustrationRenderTests.renderDirectory != nil))
    func writesRenderings() throws {
        let directory = try #require(Self.renderDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for item in RenderItem.allCases {
            for scheme in [ColorScheme.light, .dark] {
                let renderer = ImageRenderer(content: item.sheet.environment(\.colorScheme, scheme))
                renderer.scale = 3
                let image = try #require(renderer.uiImage, "\(item.rawValue) lässt sich nicht zeichnen")
                let data = try #require(image.pngData())
                let name = "\(item.rawValue)-\(scheme == .dark ? "dark" : "light").png"
                try data.write(to: directory.appending(path: name))
            }
        }
    }

    // MARK: - Farbproben

    @Test("Canvas löst Palette-Farben gegen die Umgebung auf (App-Logo hell #0A5C86, dunkel #7CC4F0)")
    func canvasColorsFollowColorScheme() throws {
        let logo = AppLogo().frame(width: 30, height: 30)
        try expect(pixel(of: logo, scheme: .light, at: CGPoint(x: 6, y: 15)), 0x0A5C86, "Logo hell")
        try expect(pixel(of: logo, scheme: .dark, at: CGPoint(x: 6, y: 15)), 0x7CC4F0, "Logo dunkel")
    }

    @Test("Linien auf hellen Flächen bleiben im Dunkelmodus dunkel (Regel 3.2)")
    func linesOnLightSurfacesStayDark() throws {
        // Begleiter: Gesicht paper (dunkel #DCE8ED), Auge inkOnLight #102A3A.
        let companion = CompassCompanion(size: .large).frame(width: 54, height: 62)
        try expect(pixel(of: companion, scheme: .dark, at: CGPoint(x: 22, y: 37)), 0x102A3A, "Auge")
        try expect(pixel(of: companion, scheme: .dark, at: CGPoint(x: 27, y: 51)), 0xDCE8ED, "Gesicht")
        // Station „current“: Basis sun, Zeile auf dem Dokument inkOnLight.
        let current = StationIcon(.findings, state: .current).frame(width: 56, height: 56)
        try expect(pixel(of: current, scheme: .dark, at: CGPoint(x: 6, y: 28)), 0xFFC94A, "Basis current")
        try expect(pixel(of: current, scheme: .dark, at: CGPoint(x: 26, y: 21)), 0x102A3A, "Zeile current")
        // Piktogramm „Weiß nicht“: Umriss des Dokuments strokeOnLight #0A5C86.
        let unknown = AnswerPictogram(.unknown).frame(width: 68, height: 68)
        try expect(pixel(of: unknown, scheme: .dark, at: CGPoint(x: 18, y: 31)), 0x0A5C86, "Dokument-Umriss")
        // Startlandschaft: Zeilen auf der Sonnen-Sprechblase inkOnLight.
        let landscape = StartLandscape().frame(width: 358, height: 318)
        try expect(pixel(of: landscape, scheme: .dark, at: CGPoint(x: 277, y: 115)), 0x102A3A, "Sprechblase")
    }

    @Test("Offene Station dunkel: Kreis card, Glyphe teal; Wolken dunkel mit Deckkraft 0,18")
    func darkSurfaces() throws {
        let open = StationIcon(.therapies, state: .open).frame(width: 56, height: 56)
        try expect(pixel(of: open, scheme: .dark, at: CGPoint(x: 8, y: 28)), 0x152833, "Kreis open")
        try expect(pixel(of: open, scheme: .dark, at: CGPoint(x: 28, y: 24)), 0x3FB5AF, "Glyphe open")
        // Wolke 1 über sky dunkel #16303D: Weiß mit 0,18 ergibt etwa #40555F.
        let landscape = StartLandscape().frame(width: 358, height: 318)
        try expect(pixel(of: landscape, scheme: .dark, at: CGPoint(x: 88, y: 79)), 0x40555F, "Wolke dunkel", tolerance: 5)
        try expect(pixel(of: landscape, scheme: .light, at: CGPoint(x: 88, y: 79)), 0xFFFFFF, "Wolke hell")
    }

    // MARK: - Hilfen

    private typealias RGB = (r: UInt8, g: UInt8, b: UInt8)

    private func expect(_ actual: RGB, _ hex: UInt32, _ label: String, tolerance: Int = 4,
                        sourceLocation: SourceLocation = #_sourceLocation) {
        let expected = (Int(hex >> 16 & 0xFF), Int(hex >> 8 & 0xFF), Int(hex & 0xFF))
        let ok = abs(Int(actual.r) - expected.0) <= tolerance && abs(Int(actual.g) - expected.1) <= tolerance
            && abs(Int(actual.b) - expected.2) <= tolerance
        #expect(ok, "\(label): \(actual), erwartet #\(String(hex, radix: 16, uppercase: true))",
                sourceLocation: sourceLocation)
    }

    /// Farbe an `point` (in Punkten der View), gezeichnet mit Faktor 4, damit Kanten die Probe nicht verfälschen.
    private func pixel<V: View>(of view: V, scheme: ColorScheme, at point: CGPoint) throws -> RGB {
        let scale: CGFloat = 4
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, scheme))
        renderer.scale = scale
        let cgImage = try #require(renderer.cgImage)
        var data = [UInt8](repeating: 0, count: 4)
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(
            data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let px = (point.x * scale).rounded(.down)
        let py = (point.y * scale).rounded(.down)
        context.draw(cgImage, in: CGRect(x: -px, y: -(CGFloat(cgImage.height) - py - 1),
                                         width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
        return (data[0], data[1], data[2])
    }
}

// MARK: - Bogen je Illustration

/// Eine Illustration (bzw. eine Gruppe gleichartiger Piktogramme) auf ihrem vorgesehenen Untergrund.
private enum RenderItem: String, CaseIterable {
    case startLandscape = "D01-StartLandscape"
    case conversation = "D01-ConversationScene"
    case companion = "D02-CompassCompanion"
    case progress = "D03-PathProgressScene"
    case station = "D04-StationIcon"
    case answer = "D05-AnswerPictogram"
    case organ = "D06-OrganPictogram"
    case trialHeader = "D07-TrialHeaderScene"
    case symbols = "D08-D11-Symbole"
    case cta = "D12-CTAScene"
    case logo = "D13-AppLogo"
    case tab = "D14-TabSymbol"
    case empty = "D15-EmptyScene"
    case stationDone = "D16-StationDoneScene"

    @MainActor var sheet: some View {
        content
            .padding(12)
            .background(Palette.page)
    }

    @MainActor @ViewBuilder private var content: some View {
        switch self {
        case .startLandscape:
            StartLandscape().frame(width: 358, height: 318)
        case .conversation:
            ConversationScene().frame(width: 188, height: 170)
        case .companion:
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .bottom, spacing: 16) {
                    CompassCompanion(size: .large).frame(width: 54, height: 62)
                    CompassCompanion(size: .small).frame(width: 24, height: 34)
                    CompassCompanion(size: .tiny).frame(width: 16, height: 25)
                }
                HStack(alignment: .bottom, spacing: 16) {
                    CompassCompanion(size: .large).frame(width: 108, height: 124)
                    CompassCompanion(size: .small).frame(width: 72, height: 102)
                    CompassCompanion(size: .tiny).frame(width: 64, height: 100)
                }
            }
        case .progress:
            // In `ProgressCard` liegt die Szene auf sky (Karte mit Radius 24); darunter die Karte selbst.
            VStack(alignment: .leading, spacing: 12) {
                PathProgressScene()
                    .frame(width: PathProgressScene.size.width, height: PathProgressScene.size.height)
                    .background(Palette.sky, in: RoundedRectangle(cornerRadius: 24))
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                ProgressCard(title: "3 von 5 Stationen", text: "Je mehr Sie angeben, desto weniger bleibt offen.")
                    .frame(width: 370)
            }
        case .station:
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach([StationIcon.State.done, .current, .open], id: \.self) { state in
                        HStack(spacing: 8) {
                            ForEach([StationIcon.Glyph.person, .clipboard, .findings, .therapies, .home, .goal],
                                    id: \.self) { glyph in
                                StationIcon(glyph, state: state).frame(width: 56, height: 56)
                            }
                        }
                    }
                    HStack(spacing: 12) {
                        StationStatusIcon(.done).frame(width: 14, height: 14)
                        Text(verbatim: "Erledigt").font(.caption).foregroundStyle(Palette.doneText)
                        StationStatusIcon(.open).frame(width: 14, height: 14)
                        Text(verbatim: "Offen").font(.caption).foregroundStyle(Palette.inkSecondary)
                    }
                }
                VStack(spacing: 0) {
                    PathColumnSegment(position: .first, isDone: true).frame(height: 84)
                    PathColumnSegment(position: .middle, isDone: true).frame(height: 84)
                    PathColumnSegment(position: .middle, isDone: false).frame(height: 84)
                    PathColumnSegment(position: .last, isDone: false).frame(height: 84)
                }
            }
        case .answer:
            labeledGrid(AnswerPictogram.Kind.allCases.map { ($0.rawValue, AnyView(AnswerPictogram($0))) },
                        size: 68, perRow: 6)
        case .organ:
            labeledGrid(TrialTopic.allCases.map { ($0.rawValue, AnyView(OrganPictogram($0))) }, size: 52, perRow: 5)
        case .trialHeader:
            VStack(alignment: .leading, spacing: 8) {
                ForEach(TrialTopic.allCases, id: \.self) { topic in
                    TrialHeaderScene(topic: topic).frame(width: 358, height: 104)
                }
            }
        case .symbols:
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    ForEach(ResultSection.allCases, id: \.self) { section in
                        SectionStatusSymbol(section).frame(width: 36, height: 36)
                        SectionStatusSymbol(section, small: true).frame(width: 20, height: 20)
                    }
                }
                HStack(spacing: 10) {
                    ForEach(CriterionTileKind.allCases, id: \.self) { CriteriaTileSymbol($0).frame(width: 24, height: 24) }
                    CenterBadge()
                }
                HStack(spacing: 10) {
                    ForEach([RowSymbol.Kind.question, .clipboard, .info, .sites, .more], id: \.self) {
                        RowSymbol($0).frame(width: 40, height: 40)
                    }
                }
            }
            .padding(12)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
        case .cta:
            HStack(alignment: .bottom, spacing: 16) {
                CTAScene().frame(width: 64, height: 52)
                CTAScene().frame(width: 192, height: 156)
            }
        case .logo:
            HStack(alignment: .bottom, spacing: 16) {
                AppLogo().frame(width: 30, height: 30)
                AppLogo().frame(width: 90, height: 90)
            }
        case .tab:
            VStack(alignment: .leading, spacing: 12) {
                ForEach([Palette.accent, Palette.inkSecondary], id: \.self) { color in
                    HStack(spacing: 16) {
                        tabImage("tab-path", size: 24, color: color)
                        tabImage("tab-path-fill", size: 24, color: color)
                        tabImage("tab-path", size: 72, color: color)
                        tabImage("tab-path-fill", size: 72, color: color)
                    }
                }
            }
        case .empty:
            VStack(alignment: .leading, spacing: 8) {
                EmptyScene(.discover).frame(width: 160, height: 110)
                EmptyScene(.saved).frame(width: 160, height: 110)
                EmptyScene(.path).frame(width: 160, height: 110)
            }
        case .stationDone:
            StationDoneScene().frame(width: 200, height: 120)
        }
    }

    @MainActor private func labeledGrid(_ items: [(String, AnyView)], size: CGFloat, perRow: Int) -> some View {
        let rows = stride(from: 0, to: items.count, by: perRow).map { Array(items[$0..<min($0 + perRow, items.count)]) }
        return VStack(alignment: .leading, spacing: 8) {
            ForEach(rows.indices, id: \.self) { index in
                HStack(alignment: .top, spacing: 8) {
                    ForEach(rows[index], id: \.0) { item in
                        VStack(spacing: 2) {
                            item.1.frame(width: size, height: size)
                            Text(verbatim: item.0)
                                .font(.system(size: 9))
                                .foregroundStyle(Palette.inkSecondary)
                                .lineLimit(1)
                        }
                        .frame(width: size + 8)
                    }
                }
            }
        }
    }

    @MainActor private func tabImage(_ name: String, size: CGFloat, color: Color) -> some View {
        Image(name)
            .resizable()
            .renderingMode(.template)
            .foregroundStyle(color)
            .frame(width: size, height: size)
    }
}
