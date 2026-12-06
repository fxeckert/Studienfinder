//  ComponentRenderTests.swift
//  StudienfinderTests
//
//  Zeichnet die Komponenten mit AX-Varianten und die aus Feature-Paketen übernommenen Komponenten
//  (Korrekturrunde Design-System) mit `ImageRenderer` in drei Fassungen: hell, dunkel und AX5 (hell).
//  • `rendersEveryComponent`: Jede Komponente lässt sich in allen Fassungen zeichnen.
//  • `writesRenderings` (Sichtprüfung): Mit `SF_RENDER_DIR` (über xcodebuild `TEST_RUNNER_SF_RENDER_DIR=…`) als PNG
//    mit Faktor 2 in diesen Ordner; ohne Variable übersprungen.
//  • `actionBarRule`: Schwelle der kompakten Leiste.
//  Nur fiktive Inhalte (Studientitel aus dem Snapshot, kein Profil).

import Foundation
import SwiftUI
import Testing
import UIKit
import Catalog
import StudienfinderCore
@testable import Studienfinder

@MainActor
@Suite("Komponenten: zeichnen hell, dunkel und AX5")
struct ComponentRenderTests {
    enum Variant: String, CaseIterable {
        case light, dark, ax5

        var scheme: ColorScheme { self == .dark ? .dark : .light }
        var typeSize: DynamicTypeSize { self == .ax5 ? .accessibility5 : .large }
    }

    @Test("Jede Komponente zeichnet hell, dunkel und AX5")
    func rendersEveryComponent() throws {
        for item in ComponentSheet.allCases {
            for variant in Variant.allCases {
                let image = try #require(render(item, variant, scale: 1), "\(item.rawValue) \(variant.rawValue)")
                #expect(image.size.width >= 100 && image.size.height >= 40, "\(item.rawValue): \(image.size)")
            }
        }
    }

    @Test("Sichtprüfung: Komponenten als PNG nach SF_RENDER_DIR",
          .enabled(if: IllustrationRenderTests.renderDirectory != nil))
    func writesRenderings() throws {
        let directory = try #require(IllustrationRenderTests.renderDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for item in ComponentSheet.allCases {
            for variant in Variant.allCases {
                let image = try #require(render(item, variant, scale: 2))
                let data = try #require(image.pngData())
                try data.write(to: directory.appending(path: "\(item.rawValue)-\(variant.rawValue).png"))
            }
        }
    }

    @Test("Sichtprüfung im Fenster (UIHostingController): Komponenten als PNG nach SF_RENDER_DIR",
          .enabled(if: IllustrationRenderTests.renderDirectory != nil))
    func writesHostedRenderings() async throws {
        let directory = try #require(IllustrationRenderTests.renderDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for item in ComponentSheet.allCases {
            for variant in Variant.allCases {
                let root = ScrollView { item.sheet }
                    .background(Palette.page)
                    .environment(\.colorScheme, variant.scheme)
                    .environment(\.dynamicTypeSize, variant.typeSize)
                let host = UIHostingController(rootView: root)
                let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
                let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow()
                window.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
                window.windowLevel = .alert + 1
                window.rootViewController = host
                window.makeKeyAndVisible()
                host.view.setNeedsLayout()
                host.view.layoutIfNeeded()
                // SwiftUI zeichnet im nächsten Durchlauf der Run-Loop.
                try await Task.sleep(for: .milliseconds(400))
                let renderer = UIGraphicsImageRenderer(bounds: window.bounds)
                let image = renderer.image { _ in
                    window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
                }
                let data = try #require(image.pngData())
                try data.write(to: directory.appending(path: "H-\(item.rawValue)-\(variant.rawValue).png"))
                window.isHidden = true
            }
        }
    }

    @Test("Kompakte Leiste erst ab AX5")
    func actionBarRule() {
        #expect(ActionBarLayoutRule.compactBarSize == .accessibility5)
        #expect(DynamicTypeSize.accessibility4 < ActionBarLayoutRule.compactBarSize)
    }

    private func render(_ item: ComponentSheet, _ variant: Variant, scale: CGFloat) -> UIImage? {
        let content = item.sheet
            .environment(\.colorScheme, variant.scheme)
            .environment(\.dynamicTypeSize, variant.typeSize)
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        return renderer.uiImage
    }
}

/// Ein Bogen je Komponentengruppe, 370 pt breit (Inhaltsbreite iPhone 17 Pro).
private enum ComponentSheet: String, CaseIterable {
    case notice = "C01-MandatoryNoticeBanner"
    case trialCard = "C02-TrialCard"
    case brand = "C03-BrandHeader"
    case listRow = "C04-ListRowLabel"
    case answer = "C05-AnswerCard-Varianten"
    case station = "C06-StationRow"
    case banners = "C07-NoticeBanner"
    case taken = "C08-uebernommen"
    case progress = "C09-ProgressCard"
    case actionBar = "C10-ActionBarScrollView"

    @MainActor var sheet: some View {
        content
            .frame(width: 370, alignment: .leading)
            .padding(16)
            .background(Palette.page)
    }

    @MainActor @ViewBuilder private var content: some View {
        switch self {
        case .notice:
            MandatoryNoticeBanner(dataAsOf: CalendarDate(year: 2026, month: 12, day: 4))
        case .trialCard:
            VStack(spacing: 12) {
                TrialCard(model: Self.card(footer: .openCount(1, partial: false), isAI: true),
                          save: TrialCard.SaveControl(isSaved: false, toggle: {}))
                TrialCard(model: Self.card(footer: .reason("Erkrankung passt nicht"), isAI: false),
                          showsStatusChip: true, save: TrialCard.SaveControl(isSaved: true, toggle: {}))
                // Langer Kurzgrund (Vorlage aus Bauplan 6.3 mit einer Zusammenfassung von gut 100 Zeichen): ohne „…“.
                TrialCard(model: Self.card(footer: .reason(Self.longReason), isAI: false),
                          save: TrialCard.SaveControl(isSaved: false, toggle: {}))
            }
        case .brand:
            BrandHeader()
        case .listRow:
            VStack(spacing: 8) {
                ListRowLabel(title: "Profil importieren", subtitle: "Sicherung mit Wiederherstellungscode",
                             systemImage: "square.and.arrow.down")
                ListRowLabel(title: "Können Sie beantworten", count: 2, countLabel: "2 Kriterien", symbol: .question)
                ListRowLabel(title: "Über Sie", subtitle: "Geburtsjahr, Geschlecht", isDone: true)
                ListRowLabel(title: "Liste teilen oder drucken", subtitle: "Mit dem Beispielprofil nicht möglich",
                             systemImage: "square.and.arrow.up", isLocked: true)
                ListRowLabel(title: "Geburtsdatum", subtitle: "Möchte ich nicht angeben", showsChevron: false)
            }
        case .answer:
            VStack(spacing: 12) {
                AnswerCard(title: "Beispiel ansehen", subtitle: "Erfundene Person – keine echten Patientendaten",
                           pictogram: .personNeutral, isSelected: true, marker: .fictional) {}
                AnswerCard(title: "Ja", pictogram: .yes, isSelected: false, marker: .text("NEU")) {}
                AnswerLinkCard(title: "Universitätsklinikum Heidelberg", subtitle: "Heidelberg · ca. 12 km",
                               leading: .centerBadge)
                AnswerLinkCard(title: "Allgemeine Anfrage", subtitle: "An die zentralen Kontakte der Studie",
                               leading: .systemImage("envelope.fill"))
                AnswerLinkCard(title: "Selbst eintragen", leading: .pictogram(.numberCard))
            }
        case .station:
            VStack(spacing: 0) {
                StationRow(title: "Über Sie", glyph: .person, state: .done, position: .first) {}
                StationRow(title: "Erkrankung", glyph: .clipboard, state: .current(remaining: 1), position: .middle) {}
                StationRow(title: "Befunde", glyph: .findings, state: .locked(detail: "zuerst Erkrankung angeben"),
                           position: .middle) {}
                StationRow(title: "Therapien", glyph: .therapies, state: .open(detail: "2 Fragen"), position: .middle) {}
                StationRow(title: "Wohnort", glyph: .home, state: .example, position: .last) {}
            }
        case .banners:
            VStack(spacing: 12) {
                MandatoryNoticeBanner(dataAsOf: CalendarDate(year: 2026, month: 12, day: 4))
                NoticeBanner(item: BannerItem(
                    id: "expired", title: "Datenstand veraltet",
                    message: "Stand: 04.12.2026. Dieser Datenstand ist älter als vorgesehen. Einzelne Studien suchen möglicherweise nicht mehr.",
                    kind: .warning))
                    .padding(12)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
                NoticeBanner(item: BannerItem(id: "info", title: "Hinweis", message: "Neue Studien sind hinzugekommen.",
                                              kind: .info))
                    .padding(12)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
                // Kompaktes Katalog-Banner: kurze Zeile ohne Datum, nichts abgeschnitten.
                NoticeBanner(item: BannerItem(
                    id: "expired", title: Wording.App.expiredBannerTitle,
                    message: "Stand: 04.12.2026. \(Wording.Settings.expiredWarning)",
                    shortMessage: Wording.App.expiredBannerShort, kind: .warning), compact: true)
                    .padding(12)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 16))
            }
        case .taken:
            VStack(alignment: .leading, spacing: 12) {
                FlowLayout(spacing: 8) {
                    ChoiceChip(title: "IIIA", isSelected: true) {}
                    ChoiceChip(title: "IIIB", isSelected: false) {}
                    ChoiceChip(title: "IIIC", isSelected: false) {}
                }
                SummaryRow(title: "Erkrankung", detail: "Nicht-kleinzelliger Lungenkrebs")
                NoticeBox("Wenn Sie die Erkrankung ändern, werden die Angaben zu Befunden gelöscht.")
                NoticeBox("Mischstand: Einige Angaben stammen aus einer älteren Version.") {
                    Button("Mehr erfahren") {}
                        .buttonStyle(.textLinkSmall)
                }
            }
        case .progress:
            VStack(spacing: 12) {
                ProgressCard(title: "3 von 5 Stationen", text: "Je mehr Sie angeben, desto weniger bleibt offen.")
                PathProgressScene()
                    .frame(width: PathProgressScene.size.width, height: PathProgressScene.size.height)
                    .background(Palette.sky, in: RoundedRectangle(cornerRadius: 24))
                    .clipShape(RoundedRectangle(cornerRadius: 24))
            }
        case .actionBar:
            ActionBarScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(0..<3, id: \.self) { index in
                        Text(verbatim: "Inhalt \(index + 1)")
                            .font(Typo.body)
                            .foregroundStyle(Palette.ink)
                            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
                            .sfCard()
                    }
                }
                .padding(16)
            } bar: {
                Button("Fürs Arztgespräch merken") {}
                    .buttonStyle(.primaryBar)
                Button("Kontakt aufnehmen") {}
                    .buttonStyle(.secondaryFullWidth)
                    .actionBarSecondary()
            }
            .frame(height: 700)
            .environment(\.verticalSizeClass, .regular)
        }
    }

    static let longReason = "Sucht „Erwachsene mit lokal fortgeschrittenem oder metastasiertem nicht-kleinzelligem Lungenkrebs mit ALK-Umlagerung“ – passt laut Ihren Angaben wahrscheinlich nicht zu Ihrer Grunderkrankung."

    private static func card(footer: TrialCardModel.Footer, isAI: Bool) -> TrialCardModel {
        TrialCardModel(
            nctId: "NCT06302777", topic: isAI ? .herz : .lunge,
            title: isAI ? "Bildgebungsregister bei koronarer Herzkrankheit" : "Amivantamab-Kombinationen bei Lungenkrebs",
            titleIsEnglish: false, identifier: "MAIN-IMAGE", identifierLine: "MAIN-IMAGE · NCT06302777",
            isAIText: isAI, section: isAI ? .possible : .unlikely, footer: footer,
            place: isAI ? "Frankfurt am Main · ca. 152 km" : nil)
    }
}
