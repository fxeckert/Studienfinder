//  ContactSitePickerView.swift
//  Studienfinder
//
//  „Kontakt aufnehmen“ (Bauplan 6.6): Wahl des Empfängers vor der Kontakt-Vorlage. Rekrutierende Zentren nach
//  Entfernung (Logik `SiteItem`), zuletzt die allgemeine Anfrage an die zentralen Kontakte aus dem Register. Tippen
//  öffnet `ContactView` (allgemein: `site == nil`). Nur mit eigenem Profil erreichbar; wird die Seite trotzdem mit
//  dem Beispielprofil geöffnet, steht dort wie in `ContactView` nur der Hinweis statt einer Auswahl.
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
                    ContactTargetCard(
                        title: ResultsFormat.nonEmpty(item.site.facility) ?? ResultsWording.siteWithoutName,
                        subtitle: ResultsWording.siteSubtitle(
                            city: ResultsFormat.nonEmpty(item.site.city),
                            distance: item.km.map { ResultsFormat.distance(km: $0) }),
                        showsCenterBadge: true)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("contactPicker.site.\(index)")
            }
            NavigationLink {
                ContactView(model: model, nctId: nctId, site: nil)
            } label: {
                ContactTargetCard(
                    title: ResultsWording.contactGeneralTitle, subtitle: ResultsWording.contactGeneralSubtitle,
                    showsCenterBadge: false)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("contactPicker.general")
        }
    }
}

/// Kompakte Antwortkarte ohne Piktogramm, links das Zentrums-Symbol (`CenterBadge`) bzw. ein Brief, rechts ein
/// Chevron. Lokale Variante von `AnswerCard` (Bauplan 6.6 „AnswerCard, kompakt“): Die Komponente im Design-System
/// kennt weder ein eigenes Symbol links noch einen Navigationspfeil statt der Auswahlmarke.
struct ContactTargetCard: View {
    let title: String
    let subtitle: String?
    let showsCenterBadge: Bool

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card)
        HStack(spacing: Theme.Spacing.s14) {
            if showsCenterBadge {
                CenterBadge()
            } else {
                Image(systemName: "envelope.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Palette.onAccent)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(Palette.accent))
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let subtitle {
                    Text(subtitle)
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityHidden(true)
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.cta, alignment: .leading)
        .background(shape.fill(Palette.card))
        .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.answer))
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(subtitle.map { "\(title). \($0)" } ?? title)
    }
}
