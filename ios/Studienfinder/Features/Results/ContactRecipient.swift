//  ContactRecipient.swift
//  Studienfinder
//
//  Wohin eine Anfrage tatsächlich geht (Bauplan 6.6, Schutzmechanismen 6 und 7). `ContactComposer.recipient` nimmt
//  zuerst eine Adresse des gewählten Zentrums und fällt sonst still auf die zentralen Kontakte der Studie zurück
//  (oft der Sponsor, häufig außerhalb der EU). Der Rückfall bleibt, wird hier aber offengelegt: Empfängerwahl, Zentren
//  und Kontakt-Vorlage nennen „über den zentralen Kontakt“ und den tatsächlichen Empfänger statt nur das Zentrum.
//  Reine Logik ohne SwiftUI (Tests: `ContactRecipientTests`).

import ContactComposer
import Foundation
import StudienfinderCore

enum ContactRecipient {
    /// Erste plausible E-Mail-Adresse des Zentrums selbst (ohne Rückfall auf die zentralen Kontakte).
    static func siteAddress(site: Site?) -> String? {
        (site?.contacts ?? []).lazy.compactMap { ResultsFormat.nonEmpty($0.email) }.first(where: isPlausible)
    }

    /// Wie eine Anfrage an dieses Zentrum ankommt.
    enum Route: Equatable {
        /// Das Zentrum hat eine eigene Adresse.
        case site
        /// Keine eigene Adresse: Die Vorlage geht an den zentralen Kontakt der Studie.
        case centralContact
        /// Weder Zentrum noch Studie haben eine Adresse im Register; die Person gibt sie selbst ein.
        case noAddress
    }

    static func route(site: Site, trial: TrialEntry) -> Route {
        if siteAddress(site: site) != nil { return .site }
        return ContactComposer.recipient(trial: trial, site: site) != nil ? .centralContact : .noAddress
    }

    /// Unterzeile eines Zentrums in der Empfängerwahl: „Stuttgart · ca. 288 km“, ohne eigene Adresse mit Zusatz.
    static func pickerSubtitle(site: Site, trial: TrialEntry, km: Double?) -> String? {
        let route: String? = switch route(site: site, trial: trial) {
        case .site: nil
        case .centralContact: ResultsWording.viaCentralContact
        case .noAddress: ResultsWording.withoutSiteAddress
        }
        return ResultsWording.siteSubtitle(
            city: ResultsFormat.nonEmpty(site.city), distance: km.map { ResultsFormat.distance(km: $0) }, route: route)
    }

    /// Kopf der Kontakt-Vorlage: aus dem aktuellen Inhalt des Empfängerfelds, nicht aus der ersten Vorlage, damit er
    /// jeder Änderung folgt.
    struct Summary: Equatable {
        /// „Zentrum: …“ – nur wenn ein Zentrum gewählt ist, die Adresse aber nicht zu ihm gehört.
        let siteLine: String?
        /// „An: Universitätsklinikum …“ (Adresse des Zentrums) bzw. „An: kontakt@… – zentraler Kontakt der Studie“;
        /// `nil` bei leerem Feld.
        let recipientLine: String?
        /// Adresse möglicherweise außerhalb der EU (`ContactComposer.isLikelyOutsideEU`).
        let isOutsideEU: Bool
        /// Eingabe sieht nicht wie eine E-Mail-Adresse aus (Senden gesperrt).
        let isImplausible: Bool
    }

    static func summary(recipient: String, site: Site?, trial: TrialEntry) -> Summary {
        let address = recipient.trimmingCharacters(in: .whitespacesAndNewlines)
        let facility = site.map { ResultsFormat.nonEmpty($0.facility) ?? ResultsWording.siteWithoutName }
        guard !address.isEmpty else {
            return Summary(
                siteLine: facility.map { ResultsWording.contactSitePrefix + $0 }, recipientLine: nil,
                isOutsideEU: false, isImplausible: false)
        }
        let isImplausible = !isPlausible(address)
        let isOutsideEU = !isImplausible && ContactComposer.isLikelyOutsideEU(email: address)
        let display = ResultsFormat.wrappableAddress(address)
        if let facility, siteAddresses(site: site).contains(address.lowercased()) {
            return Summary(
                siteLine: nil, recipientLine: ResultsWording.contactRecipientPrefix + facility,
                isOutsideEU: isOutsideEU, isImplausible: false)
        }
        let isCentral = addresses(trial.centralContacts).contains(address.lowercased())
        return Summary(
            siteLine: facility.map { ResultsWording.contactSitePrefix + $0 },
            recipientLine: ResultsWording.contactRecipientLine(display, isCentral: isCentral),
            isOutsideEU: isOutsideEU, isImplausible: isImplausible)
    }

    // MARK: Intern

    /// Plausible Adressen des Zentrums, kleingeschrieben, in der Reihenfolge des Registers.
    private static func siteAddresses(site: Site?) -> [String] {
        addresses(site?.contacts ?? [])
    }

    private static func addresses(_ contacts: [Contact]) -> [String] {
        contacts.compactMap { contact in
            guard let email = ResultsFormat.nonEmpty(contact.email), isPlausible(email) else { return nil }
            return email.lowercased()
        }
    }

    /// Dieselbe Formprüfung wie beim Senden: `mailto:` lässt sich nur aus einer plausiblen Adresse bauen.
    static func isPlausible(_ address: String) -> Bool {
        ContactComposer.mailtoURL(ContactDraft(recipient: address, subject: "", body: "")) != nil
    }
}
