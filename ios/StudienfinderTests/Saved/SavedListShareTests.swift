//  SavedListShareTests.swift
//  StudienfinderTests
//
//  Merkliste ohne UI (Bauplan 6.7, 12.1):
//  • Teilen-Menü (`ShareSheet.makeController`) ohne „Kopieren“: Kopieren geht nur über `PrivatePasteboard.copy`
//    (lokal, Ablauf 10 Minuten), nie über die allgemeine Zwischenablage des Systems.
//  • Leere Merkliste nennt das Lesezeichen, nicht den Knopf „Fürs Arztgespräch merken“ (den gibt es im Beispiel nicht).
//  • Gesperrte Zeile: Der Knopfstil `.lockedRow` blendet einen deaktivierten Knopf nicht ab (mit `.plain` sänke der
//    Kontrast von `disabledLabel` auf `disabledFill` auf rund 2,1–2,4:1).

import SwiftUI
import Testing
import UIKit
@testable import Studienfinder

@MainActor
@Suite("Merkliste: Teilen, Leertext, gesperrte Zeile")
struct SavedListShareTests {
    @Test("Teilen-Menü schließt „Kopieren“ aus")
    func shareSheetExcludesCopy() throws {
        let controller = ShareSheet.makeController(text: "Studien zum Besprechen")
        let excluded = try #require(controller.excludedActivityTypes)
        #expect(excluded.contains(.copyToPasteboard))
    }

    @Test("Leere Merkliste: Hinweis auf das Lesezeichen, kein Knopfname aus dem eigenen Profil")
    func emptyTextNamesBookmark() {
        #expect(SavedWording.emptyText.contains("Lesezeichen"))
        #expect(!SavedWording.emptyText.contains("Fürs Arztgespräch merken"))
    }

    @Test("Deaktivierter Knopf im Stil .lockedRow wird nicht abgeblendet (Kontrollfall .plain wird abgeblendet)")
    func lockedRowIsNotDimmed() throws {
        let locked = try centerPixel(LockedProbe(locked: true))
        #expect(locked == Pixel(red: 0, green: 0, blue: 0), "Gesperrte Zeile abgeblendet: \(locked)")
        // Kontrollfall: Zeigt `.plain` keine Abblendung, misst der Test nichts.
        let plain = try centerPixel(LockedProbe(locked: false))
        #expect(plain.red > 40, "Kontrollfall .plain nicht abgeblendet: \(plain)")
    }

    // MARK: Hilfen

    struct Pixel: Equatable, CustomStringConvertible {
        let red: Int
        let green: Int
        let blue: Int
        var description: String { "rgb(\(red), \(green), \(blue))" }
    }

    /// Schwarzes Feld als Label eines deaktivierten Knopfs auf weißem Grund.
    private struct LockedProbe: View {
        let locked: Bool

        var body: some View {
            let button = Button {} label: {
                Rectangle().fill(Color.black).frame(width: 40, height: 40)
            }
            Group {
                if locked {
                    button.buttonStyle(.lockedRow)
                } else {
                    button.buttonStyle(.plain)
                }
            }
            .disabled(true)
            .padding(10)
            .background(Color.white)
            .environment(\.colorScheme, .light)
        }
    }

    private func centerPixel(_ view: some View) throws -> Pixel {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 1
        let image = try #require(renderer.cgImage)
        let width = image.width
        let height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        try #require(drawn)
        let offset = ((height / 2) * width + width / 2) * 4
        return Pixel(red: Int(bytes[offset]), green: Int(bytes[offset + 1]), blue: Int(bytes[offset + 2]))
    }
}
