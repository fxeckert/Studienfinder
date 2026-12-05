//  WordingTests.swift
//  StudienfinderTests
//
//  Texte aus P0 (Bauplan 4.2, 4.3, 6.1, 6.9, 7.3, 2.4) gegen die Leitplanken (docs/ui-leitplanken.md) und die
//  Pflichtinhalte prüfen.

import Testing
import StudienfinderCore
@testable import Studienfinder

@Suite("Wording: P0-Texte")
struct WordingTests {
    private let dataAsOf = CalendarDate(year: 2026, month: 12, day: 4)

    // MARK: 7.3 Datenumfang

    @Test("Lösch-, Import- und Wechseltexte nennen Merkliste und Notizen (7.3)", arguments: [
        Wording.Settings.deleteAllMessage,
        Wording.Settings.deleteAllFooter,
        Wording.Settings.importReplaceWarning,
        Wording.StartOwnProfile.message,
    ])
    func dataScopeTexts(text: String) {
        #expect(text.contains("Merkliste") || text.contains("gemerkte Studien"), "\(text)")
        #expect(text.contains("Notizen"), "\(text)")
    }

    @Test("Lösch- und Importtexte nennen auch den Fortschritt")
    func progressIsNamed() {
        #expect(Wording.Settings.deleteAllMessage.contains("Fortschritt"))
        #expect(Wording.Settings.deleteAllFooter.contains("Fortschritt"))
        #expect(Wording.Settings.importReplaceWarning.contains("Fortschritt"))
        #expect(Wording.Settings.deleteAllMessage.contains("Merkliste"))
        #expect(Wording.Settings.deleteAllFooter.contains("Merkliste"))
        #expect(Wording.Settings.importReplaceWarning.contains("Merkliste"))
    }

    // MARK: 4.2 Onboarding

    @Test("Onboarding nennt „Wahrscheinlich nicht passend“ wörtlich und „Profil exportieren“")
    func onboardingMandatoryContent() {
        #expect(Wording.Onboarding.knowAI.contains("„Wahrscheinlich nicht passend“"))
        #expect(Wording.Onboarding.knowAI.contains("rund 2 %"))
        #expect(Wording.Onboarding.dataBackup.contains("„Profil exportieren“"))
        #expect(Wording.Onboarding.dataBackup.contains(Wording.Settings.export))
        #expect(Wording.Onboarding.dataBackup.contains("kein automatisches Backup"))
        #expect(Wording.Onboarding.knowNoMedicalDevice.contains("Kein Medizinprodukt"))
        #expect(Wording.Onboarding.knowNoMedicalDevice.contains("112"))
        #expect(Wording.Onboarding.dataText.contains("keine Nutzungsanalyse"))
        #expect(Wording.Onboarding.dataText.contains("nicht übertragen"))
        #expect(Wording.Onboarding.confirm == "Ich habe verstanden")
    }

    @Test("Onboarding-Texte mit Werten")
    func onboardingFormattedTexts() {
        #expect(Wording.Onboarding.knowSource(dataAsOf) == "Studien aus ClinicalTrials.gov · Stand: 04.12.2026")
        #expect(Wording.Onboarding.exampleOptionTitle("Lungenkrebs mit EGFR-Mutation")
            == "Beispiel: Lungenkrebs mit EGFR-Mutation")
        #expect(Wording.Onboarding.step(1, of: 3) == "Schritt 1 von 3")
    }

    // MARK: 6.9 Status

    @Test("Statusnamen genau so (Leitplanken)")
    func statusNames() {
        #expect(Wording.Status.possible == "Möglicherweise passend")
        #expect(Wording.Status.unlikely == "Wahrscheinlich nicht passend")
        #expect(Wording.Status.otherArea == "Anderer Krankheitsbereich")
    }

    @Test("Kurze Status-Erklärungen (6.9)")
    func statusExplanations() {
        #expect(Wording.Status.possibleExplanation
            == "Laut Ihren Angaben ist kein automatisch ausgewertetes Kriterium sicher nicht erfüllt. Offenes klärt das Studienzentrum.")
        #expect(Wording.Status.unlikelyExplanation.contains("Grunderkrankung"))
        #expect(Wording.Status.unlikelyExplanation.contains("sichtbar"))
        #expect(Wording.Status.otherAreaExplanation
            == "Gehört laut Register zu einem anderen Krankheitsbereich als Ihre Diagnosen.")
        #expect(!Wording.Status.possibleExplanation.contains("geprüft"), "Kollidiert mit „fachlich geprüft“")
    }

    // MARK: 2.4 / 6.1 Pflicht-Banner

    @Test("Pflicht-Banner: Titel und Unterzeile in voller Form")
    func mandatoryNotice() {
        #expect(Wording.Notice.title == "Die Eignung prüft nur das Studienzentrum")
        #expect(Wording.Notice.subtitle(dataAsOf)
            == "Stand: 04.12.2026 · Von KI aufbereitet – maßgeblich ist der Originaltext")
        #expect(Wording.Notice.accessibilityLabel(dataAsOf)
            == "Die Eignung prüft nur das Studienzentrum. Stand: 04.12.2026 · Von KI aufbereitet – maßgeblich ist der Originaltext")
        #expect(Wording.Notice.subtitle(nil).hasPrefix("Stand: unbekannt"))
        #expect(Wording.Notice.eligibility.hasPrefix(Wording.eligibilityOnlyByCenter + "."))
        #expect(Wording.Notice.ai.contains("Kurztitel und Einzeiler"))
        #expect(Wording.Notice.source(dataAsOf) == "Stand: 04.12.2026 · Studien aus ClinicalTrials.gov")
        #expect(Wording.Notice.reportProblem == "Fehler melden")
        #expect(Wording.Notice.methodology == "Wie die App vorgeht")
    }

    // MARK: 4.3 Tabs, Stationen, FIKTIV-Leiste

    @Test("Tabs und Stationen")
    func tabsAndStations() {
        #expect([Wording.Tabs.path, Wording.Tabs.discover, Wording.Tabs.saved, Wording.Tabs.info]
            == ["Mein Weg", "Entdecken", "Merkliste", "Info"])
        #expect(PathStation.allCases.map(\.title) == ["Über Sie", "Erkrankung", "Befunde", "Therapien", "Wohnort"])
    }

    @Test("FIKTIV-Leiste: Personenzeile, Kurzform, Testdaten, VoiceOver")
    func exampleMarker() {
        #expect(Wording.Example.marker(personLine: "Frau A., 61, Lungenkrebs")
            == "Frau A., 61, Lungenkrebs – keine echten Patientendaten")
        #expect(Wording.Example.markerShort(shortName: "Frau A.") == "FIKTIV · Frau A.")
        #expect(Wording.Example.fixtureMarker == "Testdaten – keine echten Patientendaten")
        #expect(Wording.Example.badgeAccessibilityLabel(personLine: "Frau A., 61, Lungenkrebs")
            == "Fiktives Beispielprofil – keine echten Patientendaten. Frau A., 61, Lungenkrebs")
        #expect(Wording.Example.badgeAccessibilityLabel(personLine: nil) == Wording.exampleBanner)
    }

    @Test("Komponenten-Texte nach den VoiceOver-Mustern (11.3) mit Singular und Plural")
    func componentTexts() {
        #expect(Wording.Components.page(2, of: 3) == "Seite 2 von 3")
        #expect(Wording.Components.station("Erkrankung") == "Station Erkrankung")
        #expect(Wording.Components.remainingQuestions(3) == "Noch 3 Fragen")
        #expect(Wording.Components.remainingQuestions(1) == "Noch 1 Frage")
        #expect(Wording.Components.stationHereValue(remaining: 3) == "Sie sind hier, noch 3 Fragen")
        #expect(Wording.Components.stationOpenValue("zuerst Erkrankung angeben") == "Offen, zuerst Erkrankung angeben")
        #expect(Wording.Components.questionProgress(station: "Befunde", current: 1, total: 4)
            == "Station Befunde · Frage 2 von 4")
        #expect(Wording.Components.questionProgressAccessibility(station: "Befunde", current: 2, total: 14)
            == "Station Befunde, Frage 3 von 14")
        #expect(Wording.Components.sectionHeader("Möglicherweise passend", count: 3) == "Möglicherweise passend, 3 Studien")
        #expect(Wording.Components.sectionHeader("Möglicherweise passend", count: 1) == "Möglicherweise passend, 1 Studie")
        #expect(Wording.Components.status("Möglicherweise passend") == "Status: Möglicherweise passend")
        #expect(Wording.Components.criteriaOpen(6) == "6 Kriterien offen")
        #expect(Wording.Components.criteriaOpen(1) == "1 Kriterium offen")
        #expect(Wording.Components.save("COPERNICUS") == "COPERNICUS merken")
        #expect(Wording.Components.unsave("COPERNICUS") == "COPERNICUS von der Merkliste entfernen")
        #expect(Wording.Components.nearestSite(city: "Stuttgart", distance: "ca. 288 km") == "Stuttgart · ca. 288 km")
        #expect(Wording.Components.recruitingSites(1) == "1 Zentrum in Deutschland")
        #expect(Wording.Components.recruitingSites(4) == "4 Zentren in Deutschland")
    }

    // MARK: Leitplanken

    /// Alle neuen oder geänderten P0-Texte.
    private var p0Texts: [String] {
        [
            Wording.Onboarding.startTitle, Wording.Onboarding.startText, Wording.Onboarding.startChipOnDevice,
            Wording.Onboarding.startChipCenter, Wording.Onboarding.startButton, Wording.Onboarding.startExampleFirst,
            Wording.Onboarding.knowTitle, Wording.Onboarding.knowText, Wording.Onboarding.knowNoMedicalDevice,
            Wording.Onboarding.knowSource(dataAsOf), Wording.Onboarding.knowAI, Wording.Onboarding.knowMore,
            Wording.Onboarding.dataTitle, Wording.Onboarding.dataText, Wording.Onboarding.dataBackup,
            Wording.Onboarding.beginTitle, Wording.Onboarding.ownOptionTitle, Wording.Onboarding.ownOptionDetail,
            Wording.Onboarding.exampleOptionTitle("Lungenkrebs mit EGFR-Mutation"), Wording.Onboarding.exampleOptionDetail,
            Wording.Components.page(1, of: 3), Wording.Components.yes, Wording.Components.no, Wording.Components.unknown,
            Wording.Components.noteDeselectHint, Wording.Components.multipleChoiceHint, Wording.Components.station("Befunde"),
            Wording.Components.stationDone, Wording.Components.stationHere, Wording.Components.stationExample,
            Wording.Components.stationHint, Wording.Components.remainingQuestions(3),
            Wording.Components.stationHereValue(remaining: 3), Wording.Components.stationOpen("zuerst Erkrankung angeben"),
            Wording.Components.questionProgress(station: "Befunde", current: 1, total: 4),
            Wording.Components.sectionHeader(Wording.Status.possible, count: 3),
            Wording.Components.explanation(Wording.Status.possible), Wording.Components.status(Wording.Status.possible),
            Wording.Components.criteriaHeader, Wording.Components.criteriaOpen(6), Wording.Components.criteriaMet(5),
            Wording.Components.criteriaNotMet(0), Wording.Components.evaluating, Wording.Components.save("COPERNICUS"),
            Wording.Components.unsave("COPERNICUS"), Wording.Components.recruitingSites(3),
            Wording.Components.noRecruitingSite,
            Wording.StartOwnProfile.title, Wording.StartOwnProfile.confirmTitle, Wording.StartOwnProfile.message,
            Wording.Notice.title, Wording.Notice.subtitle(dataAsOf), Wording.Notice.accessibilityHint,
            Wording.Notice.sheetTitle, Wording.Notice.done, Wording.Notice.eligibility, Wording.Notice.ai,
            Wording.Notice.error, Wording.Notice.source(dataAsOf), Wording.Notice.noMedicalDevice,
            Wording.Notice.methodology, Wording.Notice.reportProblem,
            Wording.Status.possibleExplanation, Wording.Status.unlikelyExplanation, Wording.Status.otherAreaExplanation,
            Wording.Settings.deleteAllMessage, Wording.Settings.deleteAllFooter, Wording.Settings.importReplaceWarning,
            Wording.Tabs.path, Wording.Tabs.discover, Wording.Tabs.saved, Wording.Tabs.info,
            Wording.Stations.aboutYou, Wording.Stations.disease, Wording.Stations.findings, Wording.Stations.therapies,
            Wording.Stations.home,
            Wording.Example.marker(personLine: "Frau A., 61, Lungenkrebs"), Wording.Example.markerShort(shortName: "Frau A."),
            Wording.Example.fixtureMarker, Wording.Example.badgeAccessibilityLabel(personLine: "Frau A., 61, Lungenkrebs"),
        ]
    }

    @Test("Keine verbotenen Wörter, keine Scores, kein Emoji, keine Platzhalter")
    func guardrails() {
        let forbidden = [
            "geeignet", "passt zu Ihnen", "empfohlen", "empfehlen wir", "beste Studie", "Heilung", "wirksam", "Chance",
            "neue Therapie für Sie", "Top 3", "Score", "Punkte", "Belohnung", "Glückwunsch", "Streak", "eintragen]",
        ]
        for text in p0Texts {
            #expect(!text.isEmpty)
            for word in forbidden {
                #expect(!text.localizedCaseInsensitiveContains(word), "„\(word)“ in: \(text)")
            }
            #expect(!text.unicodeScalars.contains { $0.properties.isEmojiPresentation }, "Emoji in: \(text)")
            // Prozent nur für die Fehlerquote der KI-Aufbereitung, nie zur Eignung.
            if text.contains("%") {
                #expect(text == Wording.Onboarding.knowAI, "Prozentangabe in: \(text)")
            }
        }
    }

    @Test("Sie-Form: kein Du in den P0-Texten")
    func formalAddress() {
        let informal = [" du ", " dein", " dich ", " dir "]
        for text in p0Texts {
            let padded = " \(text.lowercased()) "
            for word in informal {
                #expect(!padded.contains(word), "„\(word)“ in: \(text)")
            }
        }
    }
}
