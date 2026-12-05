//  IllustrationRenderTests.swift
//  StudienfinderTests
//
//  Zeichnet alle Illustrationen D1–D16 (ohne das Tab-Symbol D14) in Hell und Dunkel mit `ImageRenderer`
//  (Bauplan 3.2): Jede Zeichnung läuft ohne ungültige SVG-Pfaddaten durch (sonst DEBUG-Assertion), und `Canvas`
//  löst die dynamischen `Palette`-Farben gegen die Umgebung auf (Pixelprobe am App-Logo).
//  Die Bogen werden zusätzlich als PNG in den temporären Ordner geschrieben (Sichtprüfung).

import SwiftUI
import Testing
import UIKit
import Catalog
@testable import Studienfinder

@MainActor
@Suite("Illustrationen: zeichnen in Hell und Dunkel")
struct IllustrationRenderTests {
    @Test("Alle Szenen und Piktogramme zeichnen", arguments: [ColorScheme.light, .dark])
    func renderAll(scheme: ColorScheme) throws {
        let sheet = IllustrationSheet()
            .environment(\.colorScheme, scheme)
        let renderer = ImageRenderer(content: sheet)
        renderer.scale = 2
        let image = try #require(renderer.uiImage, "Bogen lässt sich nicht zeichnen")
        #expect(image.size.width > 300 && image.size.height > 1000)
        if let data = image.pngData() {
            let url = FileManager.default.temporaryDirectory
                .appending(path: "IllustrationSheet-\(scheme == .dark ? "dark" : "light").png")
            try? data.write(to: url)
        }
    }

    @Test("Canvas löst Palette-Farben gegen die Umgebung auf (App-Logo hell #0A5C86, dunkel #7CC4F0)")
    func canvasColorsFollowColorScheme() throws {
        let light = try pixel(of: AppLogo().frame(width: 30, height: 30), scheme: .light, at: CGPoint(x: 6, y: 15))
        let dark = try pixel(of: AppLogo().frame(width: 30, height: 30), scheme: .dark, at: CGPoint(x: 6, y: 15))
        #expect(abs(Int(light.r) - 0x0A) <= 3 && abs(Int(light.g) - 0x5C) <= 3 && abs(Int(light.b) - 0x86) <= 3,
                "hell: \(light)")
        #expect(abs(Int(dark.r) - 0x7C) <= 3 && abs(Int(dark.g) - 0xC4) <= 3 && abs(Int(dark.b) - 0xF0) <= 3,
                "dunkel: \(dark)")
    }

    private func pixel<V: View>(of view: V, scheme: ColorScheme, at point: CGPoint) throws
        -> (r: UInt8, g: UInt8, b: UInt8) {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, scheme))
        renderer.scale = 1
        let cgImage = try #require(renderer.cgImage)
        var data = [UInt8](repeating: 0, count: 4)
        let context = try #require(CGContext(
            data: &data, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.draw(cgImage, in: CGRect(x: -point.x, y: -(CGFloat(cgImage.height) - point.y - 1),
                                         width: CGFloat(cgImage.width), height: CGFloat(cgImage.height)))
        return (data[0], data[1], data[2])
    }
}

/// Alle Illustrationen untereinander (ohne ScrollView, damit `ImageRenderer` alles zeichnet).
private struct IllustrationSheet: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            StartLandscape().frame(width: 358)
            ConversationScene().frame(width: 188)
            HStack(alignment: .bottom, spacing: 12) {
                CompassCompanion(size: .large).frame(width: 54, height: 62)
                CompassCompanion(size: .small).frame(width: 24, height: 34)
                CompassCompanion(size: .tiny).frame(width: 16, height: 25)
                CenterBadge()
                CTAScene().frame(width: 64, height: 52)
                AppLogo().frame(width: 30, height: 30)
            }
            PathProgressScene().frame(width: 358)
            ForEach([StationIcon.State.done, .current, .open], id: \.self) { state in
                HStack(spacing: 6) {
                    ForEach([StationIcon.Glyph.person, .clipboard, .findings, .therapies, .home, .goal], id: \.self) {
                        StationIcon($0, state: state).frame(width: 44, height: 44)
                    }
                    StationStatusIcon(.done).frame(width: 14, height: 14)
                    StationStatusIcon(.open).frame(width: 14, height: 14)
                }
            }
            HStack(spacing: 0) {
                PathColumnSegment(position: .first, isDone: true).frame(height: 84)
                PathColumnSegment(position: .middle, isDone: false).frame(height: 84)
                PathColumnSegment(position: .last, isDone: false).frame(height: 84)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(40), spacing: 4), count: 8), spacing: 4) {
                ForEach(AnswerPictogram.Kind.allCases, id: \.self) { AnswerPictogram($0).frame(width: 40, height: 40) }
            }
            HStack(spacing: 4) {
                ForEach(TrialTopic.allCases, id: \.self) { OrganPictogram($0).frame(width: 30, height: 30) }
            }
            TrialHeaderScene(topic: .lunge).frame(width: 358)
            HStack(spacing: 8) {
                ForEach(ResultSection.allCases, id: \.self) { section in
                    SectionStatusSymbol(section).frame(width: 36, height: 36)
                    SectionStatusSymbol(section, small: true).frame(width: 20, height: 20)
                }
                ForEach(CriterionTileKind.allCases, id: \.self) { CriteriaTileSymbol($0).frame(width: 24, height: 24) }
            }
            HStack(spacing: 8) {
                ForEach([RowSymbol.Kind.question, .clipboard, .info, .sites, .more], id: \.self) {
                    RowSymbol($0).frame(width: 40, height: 40)
                }
            }
            HStack(spacing: 8) {
                EmptyScene(.discover).frame(width: 110)
                EmptyScene(.saved).frame(width: 110)
                EmptyScene(.path).frame(width: 110)
            }
            StationDoneScene().frame(width: 200)
        }
        .padding(16)
        .frame(width: 390, alignment: .leading)
        .background(Palette.page)
    }
}
