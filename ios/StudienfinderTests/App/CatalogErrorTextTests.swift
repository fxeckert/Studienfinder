//  CatalogErrorTextTests.swift
//  StudienfinderTests
//
//  Fehlertexte zum Studienkatalog (Korrektur leitplanken-katalogfehler-text): ohne Fachbegriffe, mit nächstem Schritt;
//  beim Start mit Entwarnung zum Profil auf der Fehlerseite, bei der Aktualisierung mit „bisheriger Stand“. Nie ein Rat
//  zur Neuinstallation (löscht das lokale Profil ohne Sicherung). Dazu die kurzen Bannerzeilen (Korrektur
//  gestaltung-katalogbanner-abgeschnitten).

import Testing
import Catalog
import ProfileStore
@testable import Studienfinder

@MainActor
@Suite("Katalogfehler: verständliche Texte, Start und Aktualisierung getrennt")
struct CatalogErrorTextTests {
    static let allErrors: [CatalogError] = [
        .signatureInvalid, .hashMismatch("abc.json.gz"), .rollback(current: 5, offered: 4),
        .expired(expiresAt: "2026-01-01T00:00:00Z"), .unsupportedFormat("format 9"), .appTooOld(required: "2.0"),
        .network("offline"), .corrupt("manifest.json"),
    ]

    static let technicalTerms = ["Signatur", "Prüfsumme", "abgelehnt", "beschädigt", "Hash", "Manifest", "Rollback"]

    @Test("Keine Fachbegriffe und kein Rat zur Neuinstallation", arguments: [AppModel.CatalogErrorContext.start, .refresh])
    func plainTexts(context: AppModel.CatalogErrorContext) {
        for error in Self.allErrors {
            let text = AppModel.describe(error, context: context)
            for term in Self.technicalTerms {
                #expect(!text.localizedCaseInsensitiveContains(term), "„\(term)“ in: \(text)")
            }
            #expect(!text.localizedCaseInsensitiveContains("installieren"), "Neuinstallation in: \(text)")
            #expect(!text.contains("abc.json.gz") && !text.contains("manifest.json"), "Technischer Grund in: \(text)")
        }
    }

    @Test("Start: nicht sicher geladen → App aktualisieren; Server nicht erreichbar → später erneut")
    func startTexts() {
        for error in [CatalogError.signatureInvalid, .hashMismatch("x"), .corrupt("y")] {
            #expect(AppModel.describe(error, context: .start)
                == "Der Studienkatalog konnte nicht sicher geladen werden. Bitte aktualisieren Sie die App.")
        }
        #expect(AppModel.describe(CatalogError.network("offline"), context: .start)
            == "Der Katalog-Server ist gerade nicht erreichbar. Bitte versuchen Sie es später erneut.")
        #expect(Wording.App.catalogFailedFooter == "Ihre Angaben auf diesem iPhone bleiben erhalten.")
    }

    @Test("Aktualisierung: neue Version nicht übernommen, bisheriger Stand bleibt")
    func refreshTexts() {
        for error in [CatalogError.signatureInvalid, .rollback(current: 5, offered: 4), .expired(expiresAt: "x")] {
            #expect(AppModel.describe(error, context: .refresh)
                == "Die neue Version des Studienkatalogs wurde nicht übernommen. Die App nutzt weiter den bisherigen Stand.")
        }
        for error in Self.allErrors {
            #expect(AppModel.describe(error, context: .refresh).contains("bisherigen Stand"))
        }
    }

    @Test("Profilfehler bleiben unverändert")
    func profileErrorsUnchanged() {
        #expect(AppModel.describe(ProfileStoreError.wrongRecoveryCode) == Wording.Errors.wrongRecoveryCode)
    }

    @Test("Kurze Bannerzeilen: ohne Datum, Einzahl und Mehrzahl")
    func shortBannerLines() {
        #expect(Wording.App.expiredBannerShort == "Einige Studien suchen vielleicht keine Teilnehmenden mehr.")
        #expect(!Wording.App.expiredBannerShort.contains("Stand"))
        #expect(Wording.App.incompleteBannerShort(missingTrials: 0) == "Einige Studien fehlen in den Ergebnissen.")
        #expect(Wording.App.incompleteBannerShort(missingTrials: 1) == "1 Studie fehlt in den Ergebnissen.")
        #expect(Wording.App.incompleteBannerShort(missingTrials: 3) == "3 Studien fehlen in den Ergebnissen.")
    }
}
