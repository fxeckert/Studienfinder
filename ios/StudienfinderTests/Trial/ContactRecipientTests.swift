//  ContactRecipientTests.swift
//  StudienfinderTests
//
//  Offengelegter Empfänger einer Anfrage (Befunde 15 und 16): Hat das gewählte Zentrum keine eigene Adresse, geht die
//  Vorlage an den zentralen Kontakt der Studie. Empfängerwahl, Zentren und Kontakt-Vorlage sagen das; der Kopf der
//  Vorlage nennt den tatsächlichen Empfänger, warnt bei Adressen außerhalb der EU und bei unplausiblen Eingaben.
//  Nur erfundene Adressen und Studien.

import Foundation
import Testing
import StudienfinderCore
@testable import Studienfinder

@Suite("ContactRecipient")
struct ContactRecipientTests {
    private let ownSite = Site(facility: "Klinik Nord", city: "Hamburg",
                               contacts: [Contact(name: "Studienbüro", email: "Studie@Klinik-Nord.de")])
    private let silentSite = Site(facility: "Klinik Süd", city: "München", contacts: [Contact(name: "Dr. A.")])
    private let centralUS = Contact(name: "Study Contact", email: "trials@sponsor.example.com")
    private let centralEU = Contact(name: "Studienkontakt", email: "studien@sponsor.de")

    private func trial(central: [Contact]) -> TrialEntry {
        TrialEntry(nctId: "NCT09999999", title: "Fictional", centralContacts: central)
    }

    @Test("Adresse des Zentrums: erste plausible eigene Adresse, ohne Rückfall auf den zentralen Kontakt")
    func siteAddress() {
        #expect(ContactRecipient.siteAddress(site: ownSite) == "Studie@Klinik-Nord.de")
        #expect(ContactRecipient.siteAddress(site: silentSite) == nil)
        #expect(ContactRecipient.siteAddress(site: nil) == nil)
        let broken = Site(facility: "Klinik", contacts: [Contact(email: "kein at"), Contact(email: " info@klinik.de ")])
        #expect(ContactRecipient.siteAddress(site: broken) == "info@klinik.de")
    }

    @Test("Weg der Anfrage: Zentrum, zentraler Kontakt oder keine Adresse")
    func route() {
        #expect(ContactRecipient.route(site: ownSite, trial: trial(central: [centralUS])) == .site)
        #expect(ContactRecipient.route(site: silentSite, trial: trial(central: [centralUS])) == .centralContact)
        #expect(ContactRecipient.route(site: silentSite, trial: trial(central: [])) == .noAddress)
    }

    @Test("Empfängerwahl: Unterzeile nennt den Umweg über den zentralen Kontakt")
    func pickerSubtitle() {
        let central = trial(central: [centralUS])
        #expect(ContactRecipient.pickerSubtitle(site: ownSite, trial: central, km: 12) == "Hamburg · ca.\u{00A0}12\u{00A0}km")
        #expect(ContactRecipient.pickerSubtitle(site: silentSite, trial: central, km: 288)
            == "München · ca.\u{00A0}288\u{00A0}km · über den zentralen Kontakt")
        #expect(ContactRecipient.pickerSubtitle(site: silentSite, trial: trial(central: []), km: nil)
            == "München · ohne E-Mail-Adresse im Register")
    }

    @Test("Kopf der Vorlage: Adresse des Zentrums → „An: {Zentrum}“")
    func summaryOwnSite() {
        let summary = ContactRecipient.summary(recipient: "studie@klinik-nord.de", site: ownSite,
                                               trial: trial(central: [centralUS]))
        #expect(summary.siteLine == nil)
        #expect(summary.recipientLine == "An: Klinik Nord")
        #expect(!summary.isOutsideEU)
        #expect(!summary.isImplausible)
    }

    @Test("Kopf der Vorlage: Zentrum ohne Adresse → Zentrum und zentraler Kontakt als tatsächlicher Empfänger")
    func summaryCentralFallback() throws {
        let summary = ContactRecipient.summary(recipient: "trials@sponsor.example.com", site: silentSite,
                                               trial: trial(central: [centralUS]))
        #expect(summary.siteLine == "Zentrum: Klinik Süd")
        let line = try #require(summary.recipientLine)
        #expect(line.replacingOccurrences(of: "\u{200B}", with: "")
            == "An: trials@sponsor.example.com – zentraler Kontakt der Studie")
        #expect(!line.contains("Klinik Süd"), "Der Kopf darf nicht so tun, als ginge die Anfrage an das Zentrum")
        #expect(summary.isOutsideEU)
    }

    @Test("Kopf der Vorlage: allgemeine Anfrage, EU-Adresse, eigene Eingabe, leeres Feld")
    func summaryOtherCases() {
        let general = ContactRecipient.summary(recipient: "studien@sponsor.de", site: nil,
                                               trial: trial(central: [centralEU]))
        #expect(general.siteLine == nil)
        #expect(general.recipientLine?.replacingOccurrences(of: "\u{200B}", with: "")
            == "An: studien@sponsor.de – zentraler Kontakt der Studie")
        #expect(!general.isOutsideEU)

        let typed = ContactRecipient.summary(recipient: "arzt@praxis.de", site: nil, trial: trial(central: [centralEU]))
        #expect(typed.recipientLine?.replacingOccurrences(of: "\u{200B}", with: "") == "An: arzt@praxis.de")

        let empty = ContactRecipient.summary(recipient: "  ", site: silentSite, trial: trial(central: []))
        #expect(empty.siteLine == "Zentrum: Klinik Süd")
        #expect(empty.recipientLine == nil)
        #expect(!empty.isOutsideEU && !empty.isImplausible)
    }

    @Test("Unplausible Eingabe: gemeldet, keine EU-Warnung")
    func implausible() {
        let summary = ContactRecipient.summary(recipient: "kontakt at klinik", site: nil, trial: trial(central: []))
        #expect(summary.isImplausible)
        #expect(!summary.isOutsideEU)
        #expect(!ContactRecipient.isPlausible("kontakt at klinik"))
        #expect(ContactRecipient.isPlausible("kontakt@klinik.de"))
    }

    @Test("Rückfrage vor dem Öffnen der Mail-App nennt die Adresse")
    func confirmMessage() {
        let message = ResultsWording.outsideEUConfirmMessage("trials@sponsor.example.com")
        #expect(message.hasSuffix("An: trials@sponsor.example.com"))
        #expect(message.hasPrefix(ResultsWording.outsideEUNotice))
    }
}
