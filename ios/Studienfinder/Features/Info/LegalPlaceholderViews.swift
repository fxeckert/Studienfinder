//  LegalPlaceholderViews.swift
//  Studienfinder
//
//  Imprint and privacy policy. Both are CLEARLY MARKED PLACEHOLDERS until the legal entity exists
//  (docs/app-aufbau.md, section 6). Replace every "[…]" before publishing; have the texts reviewed legally.

import SwiftUI

/// Impressum (§ 5 DDG, § 18 Abs. 2 MStV) – placeholder.
struct ImprintView: View {
    var body: some View {
        LegalDocumentView(
            title: Wording.Info.imprint,
            sections: [
                .init(heading: "Angaben gemäß § 5 DDG", body: """
                \(Wording.Info.legalEntityPlaceholder)
                [Straße und Hausnummer eintragen]
                [PLZ und Ort eintragen]
                """),
                .init(heading: "Vertreten durch", body: "[Geschäftsführung eintragen]"),
                .init(heading: "Kontakt", body: "E-Mail: \(Wording.Info.supportEmailPlaceholder)"),
                .init(heading: "Registereintrag", body: "[Registergericht und Registernummer eintragen]"),
                .init(heading: "Verantwortlich für den Inhalt nach § 18 Abs. 2 MStV", body: "[Name und Anschrift eintragen]"),
            ]
        )
    }
}

/// Datenschutzerklärung – placeholder with the topics required by docs/app-aufbau.md.
struct PrivacyPolicyView: View {
    var body: some View {
        LegalDocumentView(
            title: Wording.Info.privacyPolicy,
            sections: [
                .init(heading: "Verantwortlicher", body: "\(Wording.Info.legalEntityPlaceholder), E-Mail: \(Wording.Info.supportEmailPlaceholder)"),
                .init(heading: "Ihr Profil", body: "Ihre Angaben speichert die App nur auf diesem iPhone, verschlüsselt. Es gibt kein Konto und keinen Server mit Ihren Daten, kein automatisches Backup und keine Synchronisierung. [Rechtsgrundlage und Details ergänzen]"),
                .init(heading: "Abruf des Studienkatalogs", body: "Die App lädt den öffentlichen Studienkatalog von einem Server in der EU. Dabei wird technisch bedingt Ihre IP-Adresse übertragen, aber keine Angabe aus Ihrem Profil. [Anbieter, Speicherdauer der Server-Protokolle eintragen]"),
                .init(heading: "E-Mail", body: "Kontakt-Vorlagen und „Fehler melden“ öffnen Ihre Mail-App. Was Sie senden, entscheiden Sie selbst; der Versand läuft über Ihr eigenes Mailkonto. Bitte schicken Sie uns keine Gesundheitsdaten."),
                .init(heading: "Karten", body: "Die Karte der Studienzentren erscheint nur auf Ihren Wunsch. Die Kartenkacheln lädt Apple (MapKit). [Hinweis auf Apples Datenschutz ergänzen]"),
                .init(heading: "Links ins Register", body: "Links zu ClinicalTrials.gov öffnen eine Website der U.S. National Library of Medicine in den USA."),
                .init(heading: "Keine Analyse, kein Tracking", body: "Die App enthält keine Werbung, keine Nutzungsanalyse und keine SDKs von Drittanbietern."),
                .init(heading: "Ihre Rechte", body: "[Auskunft, Berichtigung, Löschung, Beschwerderecht bei der Aufsichtsbehörde ergänzen]"),
            ]
        )
    }
}

/// Shared layout with a prominent placeholder marker.
private struct LegalDocumentView: View {
    struct Entry: Identifiable {
        let heading: String
        let body: String

        var id: String { heading }
    }

    let title: String
    let sections: [Entry]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                Label {
                    Text(Wording.Info.placeholderMarker)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.Colors.warning)
                        .accessibilityHidden(true)
                }
                .padding(Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.Colors.warning.opacity(0.14), in: RoundedRectangle(cornerRadius: Theme.cornerRadius))
                .accessibilityIdentifier("legal.placeholderMarker")

                ForEach(sections) { section in
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        Text(section.heading)
                            .font(.headline)
                            .accessibilityAddTraits(.isHeader)
                        Text(section.body)
                            .font(.body)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
