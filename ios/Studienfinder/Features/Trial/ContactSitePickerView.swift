//  ContactSitePickerView.swift
//  Studienfinder
//
//  „Kontakt aufnehmen“ (Bauplan 6.6): Wahl des Empfängers vor der Kontakt-Vorlage. Rekrutierende Zentren nach
//  Entfernung (Logik `SiteItem`), zuletzt die allgemeine Anfrage an die zentralen Kontakte aus dem Register. Tippen
//  öffnet `ContactView` (allgemein: `site == nil`). Hat ein Zentrum keine eigene E-Mail-Adresse im Register, sagt die
//  Unterzeile „über den zentralen Kontakt“ (`ContactRecipient`): Die Vorlage geht dann an die zentrale Adresse der
//  Studie, nennt aber das Zentrum im Text. Nur mit eigenem Profil erreichbar; wird die Seite trotzdem mit dem
//  Beispielprofil geöffnet, steht dort wie in `ContactView` nur der Hinweis statt einer Auswahl.
//  IDs `contactPicker.view`, `contactPicker.site.<i>`, `contactPicker.general`.

import StudienfinderCore
import SwiftUI

struct ContactSitePickerView: View {
    let model: AppModel
    let nctId: String

    var body: some View {
        TrialPage(model: model, nctId: nctId, title: ResultsWording.contactAction, viewID: "contactPicker.view") { trial, _ in
            if model.isExampleProfile {
                ExampleContactNotice(model: model)
            } else {
                pickerContent(trial)
            }
        }
    }

    @ViewBuilder
    private func pickerContent(_ trial: TrialEntry) -> some View {
        let origin = DistanceOrigin.from(model)
        let recruiting = SiteItem.items(for: trial, origin: origin).filter { RuleCodes.isRecruiting($0.site) }
        Text(ResultsWording.contactPickerQuestion)
            .font(Typo.question)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        VStack(spacing: Theme.Spacing.m) {
            ForEach(Array(recruiting.enumerated()), id: \.element.id) { index, item in
                NavigationLink {
                    ContactView(model: model, nctId: nctId, site: item.site)
                } label: {
                    AnswerLinkCard(
                        title: ResultsFormat.nonEmpty(item.site.facility) ?? ResultsWording.siteWithoutName,
                        subtitle: ContactRecipient.pickerSubtitle(site: item.site, trial: trial, km: item.km),
                        leading: .centerBadge)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("contactPicker.site.\(index)")
            }
            NavigationLink {
                ContactView(model: model, nctId: nctId, site: nil)
            } label: {
                AnswerLinkCard(
                    title: ResultsWording.contactGeneralTitle, subtitle: ResultsWording.contactGeneralSubtitle,
                    leading: .systemImage("envelope.fill"))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("contactPicker.general")
        }
    }
}
