import Foundation
import StudienfinderCore
import Testing
@testable import Catalog

@Suite("TrialDisplay: Kurztitel, Einzeiler, Kennung")
struct TrialDisplayTests {
    private let copernicusTexts = DisplayTexts(
        shortTitleDe: "Amivantamab-Kombinationen bei EGFR-Lungenkrebs",
        oneLinerDe: "Untersucht Amivantamab mit Lazertinib oder mit Chemotherapie bei EGFR-Lungenkrebs.",
        origin: "ai_generated", reviewStatus: "unreviewed",
        generator: Generator(model: "claude-opus-5-5", promptVersion: "texts-v1", generatedAt: "2026-12-05T10:00:00+00:00"))

    private func trial(title: String = "A Study of Amivantamab", officialTitle: String? = "An Open-label Phase 2 Study",
                       acronym: String? = "COPERNICUS", briefSummary: String? = "The purpose of this study is …",
                       texts: DisplayTexts? = nil) -> TrialEntry {
        TrialEntry(nctId: "NCT06667076", title: title, officialTitle: officialTitle, acronym: acronym, briefSummary: briefSummary,
                   displayTexts: texts)
    }

    @Test("KI-Merkmal heißt „Kurztext von KI erstellt“")
    func aiMarkerWording() {
        #expect(TrialDisplay.aiMarker == "Kurztext von KI erstellt")
    }

    @Test("Mit Kurztexten: deutscher Kurztitel, Einzeiler, KI-Merkmal")
    func germanTexts() {
        let t = trial(texts: copernicusTexts)
        #expect(TrialDisplay.title(t) == TrialDisplay.Heading(text: "Amivantamab-Kombinationen bei EGFR-Lungenkrebs",
                                                              isEnglish: false, isAIText: true))
        #expect(TrialDisplay.oneLiner(t) == "Untersucht Amivantamab mit Lazertinib oder mit Chemotherapie bei EGFR-Lungenkrebs.")
        #expect(TrialDisplay.isAIText(t))
    }

    @Test("Rückfall-Reihenfolge: Kurztitel → Registertitel → offizieller Titel → NCT")
    func fallbackOrder() {
        #expect(TrialDisplay.title(trial()) == TrialDisplay.Heading(text: "A Study of Amivantamab", isEnglish: true, isAIText: false))
        #expect(TrialDisplay.title(trial(title: "")).text == "An Open-label Phase 2 Study")
        #expect(TrialDisplay.title(trial(title: "")).isEnglish)
        let onlyNCT = TrialDisplay.title(trial(title: "", officialTitle: nil))
        #expect(onlyNCT == TrialDisplay.Heading(text: "NCT06667076", isEnglish: false, isAIText: false))
        #expect(TrialDisplay.title(trial(texts: DisplayTexts(oneLinerDe: "Untersucht etwas."))).text == "A Study of Amivantamab")
    }

    @Test("Texte aus Leerzeichen gelten als fehlend; vorhandene Texte werden getrimmt")
    func whitespaceCountsAsMissing() {
        let blank = DisplayTexts(shortTitleDe: "  \n\t", oneLinerDe: " ", origin: "ai_generated")
        let t = trial(texts: blank)
        #expect(TrialDisplay.title(t).text == "A Study of Amivantamab")
        #expect(TrialDisplay.title(t).isEnglish)
        #expect(TrialDisplay.oneLiner(t) == nil)
        #expect(!TrialDisplay.isAIText(t))

        #expect(TrialDisplay.title(trial(title: "   ", officialTitle: "\n")).text == "NCT06667076")
        #expect(TrialDisplay.title(trial(title: "  Padded title ")).text == "Padded title")
        let padded = trial(texts: DisplayTexts(shortTitleDe: "  Kurztitel  ", oneLinerDe: "\nUntersucht etwas.\n"))
        #expect(TrialDisplay.title(padded).text == "Kurztitel")
        #expect(TrialDisplay.oneLiner(padded) == "Untersucht etwas.")
    }

    @Test("Einzeiler nur aus displayTexts, kein Rückfall auf brief_summary")
    func oneLinerHasNoFallback() {
        #expect(TrialDisplay.oneLiner(trial()) == nil)
        #expect(TrialDisplay.oneLiner(trial(texts: DisplayTexts(shortTitleDe: "Kurztitel"))) == nil)
    }

    @Test("isAIText nur bei angezeigtem Text aus displayTexts, unabhängig von origin")
    func aiTextOnlyFromDisplayTexts() {
        #expect(!TrialDisplay.isAIText(trial()))
        #expect(!TrialDisplay.isAIText(trial(texts: DisplayTexts())))
        #expect(!TrialDisplay.isAIText(trial(texts: DisplayTexts(origin: "ai_generated", reviewStatus: "unreviewed"))))
        #expect(TrialDisplay.isAIText(trial(texts: DisplayTexts(shortTitleDe: "Kurztitel", origin: "human"))))
        #expect(TrialDisplay.isAIText(trial(texts: DisplayTexts(shortTitleDe: "Kurztitel"))))
        // nur Einzeiler: Studie zeigt ihn (KI-Merkmal), der Titel bleibt englisch
        let onlyOneLiner = trial(texts: DisplayTexts(oneLinerDe: "Untersucht etwas."))
        #expect(TrialDisplay.isAIText(onlyOneLiner))
        #expect(!TrialDisplay.title(onlyOneLiner).isAIText)
        #expect(TrialDisplay.title(onlyOneLiner).isEnglish)
    }

    @Test("Kennung: Akronym (getrimmt), sonst NCT; Kennungszeile mit Mittelpunkt")
    func identifier() {
        #expect(TrialDisplay.identifier(trial()) == "COPERNICUS")
        #expect(TrialDisplay.identifierLine(trial()) == "COPERNICUS · NCT06667076")
        #expect(TrialDisplay.identifier(trial(acronym: "  HARMONi-7 ")) == "HARMONi-7")
        #expect(TrialDisplay.identifierLine(trial(acronym: "  HARMONi-7 ")) == "HARMONi-7 · NCT06667076")
        for acronym in [nil, "", "   "] as [String?] {
            #expect(TrialDisplay.identifier(trial(acronym: acronym)) == "NCT06667076")
            #expect(TrialDisplay.identifierLine(trial(acronym: acronym)) == "NCT06667076")
        }
        #expect(TrialDisplay.identifierLine(trial(acronym: "NCT06667076")) == "NCT06667076")
        // die Kennung hängt nie von den Kurztexten ab
        #expect(TrialDisplay.identifierLine(trial(texts: copernicusTexts)) == "COPERNICUS · NCT06667076")
    }

    @Test("Alle 25 Studien des Snapshots: Kennung, Titel ohne Leertext, Rückfall ohne Kurztexte")
    func fixtureTrials() async throws {
        let cache = try TemporaryDirectory("display")
        defer { cache.remove() }
        let store = CatalogStore(configuration: testConfiguration(), snapshotDirectory: Fixture.releaseDirectory, cacheDirectory: cache.url)
        let trials = try await store.loadInitial().trials
        #expect(trials.count == 25)
        #expect(trials.filter { TrialDisplay.identifier($0) == $0.nctId }.count == 8)
        for t in trials {
            let heading = TrialDisplay.title(t)
            #expect(!heading.text.isEmpty, "\(t.nctId)")
            #expect(heading.text == heading.text.trimmingCharacters(in: .whitespacesAndNewlines), "\(t.nctId)")
            let hasShortTitle = !(t.displayTexts?.shortTitleDe?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
            #expect(heading.isAIText == hasShortTitle, "\(t.nctId)")
            #expect(heading.isEnglish == !hasShortTitle, "\(t.nctId)")
            if t.displayTexts == nil {
                #expect(TrialDisplay.oneLiner(t) == nil, "\(t.nctId)")
                #expect(!TrialDisplay.isAIText(t), "\(t.nctId)")
            }
            let line = TrialDisplay.identifierLine(t)
            #expect(line.hasSuffix(t.nctId), "\(t.nctId)")
            #expect(line == t.nctId || line == "\(TrialDisplay.identifier(t)) · \(t.nctId)", "\(t.nctId)")
        }
        let copernicus = try #require(trials.first { $0.nctId == "NCT06667076" })
        #expect(TrialDisplay.identifierLine(copernicus) == "COPERNICUS · NCT06667076")
        // Seit P6 trägt die Fixture (gleicher Release wie der Start-Snapshot) Kurztexte für alle 25 Studien.
        #expect(trials.filter { $0.displayTexts?.shortTitleDe != nil }.count == 25)
        #expect(TrialDisplay.title(copernicus).isAIText)
        #expect(!TrialDisplay.title(copernicus).isEnglish)
    }
}
