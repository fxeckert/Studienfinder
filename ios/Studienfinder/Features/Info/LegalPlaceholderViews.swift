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
            viewID: "imprint.view",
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
            viewID: "privacy.view",
            sections: [
                .init(heading: "Verantwortlicher", body: "\(Wording.Info.legalEntityPlaceholder), E-Mail: \(Wording.Info.supportEmailPlaceholder)"),
                .init(heading: "Ihr Profil", body: "Ihre Angaben, Ihre Merkliste und Ihre Notizen speichert die App nur auf diesem iPhone, verschlüsselt. Es gibt kein Konto und keinen Server mit Ihren Daten, kein automatisches Backup und keine Synchronisierung. [Rechtsgrundlage und Details ergänzen]"),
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

/// Shared layout with a prominent placeholder marker; Optik der Richtung „Weg“ (Karten auf der Seitenfläche).
private struct LegalDocumentView: View {
    struct Entry: Identifiable {
        let heading: String
        let body: String

        var id: String { heading }
    }

    let title: String
    let viewID: String
    let sections: [Entry]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var markerLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.s))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Spacing.s))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                // Ab AX-Größen steht das Warnsymbol über dem Text, damit „PLATZHALTER“ nicht mitten im Wort bricht.
                markerLayout {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Palette.warning)
                        .accessibilityHidden(true)
                    Text(Wording.Info.placeholderMarker)
                        .font(Typo.cardTitle)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(Typo.cardTitle)
                .padding(Theme.Spacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: Theme.Radius.bar).fill(Palette.sand))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("legal.placeholderMarker")

                ForEach(sections) { section in
                    SectionCard(title: section.heading) {
                        InfoParagraph(section.body)
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Palette.page)
        .accessibilityIdentifier(viewID)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
