//  DoctorQuestionsView.swift
//  Studienfinder
//
//  „Fragen fürs Arztgespräch“ (Bauplan 6.7), ID `doctorQuestions.view`. Pflicht-Banner in voller Form (6.0) und
//  FIKTIV-Leiste (4.5). Je gemerkter Studie im Datenstand: Kurztitel, Kennung und KI-Merkmal, der Status mit Grund
//  (nie ohne Grund, Spec §1 Z. 19; ohne Auswertung „Wird ausgewertet …“ ohne Status), die offenen Kriterien und
//  eigene Notizen. Die offenen Kriterien stehen als kurze Liste unter zwei Unterüberschriften, „Einschlusskriterien –
//  bei mir erfüllt?“ und „Ausschlusskriterien – trifft das auf mich zu?“, alle sichtbar (`OpenCriteriaSummaries`:
//  dieselbe Auswahl und Zahl wie `ContactComposer.openCriterionQuestions`; Teilen, Drucken und Kontakt-Vorlage
//  behalten den vollen Fragewortlaut). So steht keine Wand aus gleich gebauten Fragen da (Leitplanken: wenig Text).
//  Ohne offene Kriterien „Laut Ihren Angaben sind keine Kriterien offen.“ – keine Entwarnung. Kein Freitext, keine
//  Erinnerung.

import SwiftUI
import StudienfinderCore
import Catalog

struct DoctorQuestionsView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Spacing.m) {
                MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                let items = model.savedItems.filter { $0.trial != nil }
                if items.isEmpty {
                    EmptyStateView(
                        title: SavedWording.emptyTitle,
                        text: SavedWording.emptyText,
                        actionTitle: SavedWording.discover
                    ) {
                        model.selectedTab = .discover
                    } illustration: {
                        EmptyScene(.saved)
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("doctorQuestions.empty")
                } else {
                    Text(SavedWording.questionsIntro)
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(items) { item in
                        DoctorQuestionsCard(model: model, item: item)
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .readableContentWidth()
        }
        .background(Palette.page)
        .navigationTitle(SavedWording.questions)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("doctorQuestions.view")
        .exampleProfileMarker(model.showsFictionalMarker)
    }
}

/// Eine gemerkte Studie mit Status, Grund, Fragen und Notizen.
private struct DoctorQuestionsCard: View {
    let model: AppModel
    let item: SavedTrialItem

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let card = TrialCardModel(trial: item.trial, match: item.match)
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card)
        VStack(alignment: .leading, spacing: Theme.Spacing.s10) {
            head(card)
            status(card)
            if let match = item.match {
                questions(match)
            }
            notes
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(Palette.card))
        .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("doctorQuestions.card.\(item.nctId)")
    }

    /// Kopf als Link zur Studie. VoiceOver: „{Titel}. {Kennung}.“ + „Kurztext von KI erstellt.“ bei KI-Kurztext.
    private func head(_ card: TrialCardModel) -> some View {
        NavigationLink(value: TrialRoute(nctId: card.nctId)) {
            HStack(alignment: .top, spacing: Theme.Spacing.s) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    card.titleText
                        .font(Typo.cardTitle)
                        .foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    // Ab AX-Größen steht „KI“ unter der Kennung, sonst bräche die NCT-Nummer mitten im Wort um.
                    let identifierLayout = dynamicTypeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.xxs))
                        : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Spacing.s6))
                    identifierLayout {
                        Text(card.identifierLine)
                            .font(Typo.footnote)
                            .foregroundStyle(Palette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if card.isAIText {
                            AITag()
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.inkSecondary)
                    .padding(.top, Theme.Spacing.xs)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(headAccessibilityText(card))
        .accessibilityAddTraits(.isLink)
    }

    private func headAccessibilityText(_ card: TrialCardModel) -> Text {
        var suffix = ". \(card.identifier)."
        if card.isAIText { suffix += " \(TrialDisplay.aiMarker)." }
        return Text("\(card.titleText)\(Text(verbatim: suffix))")
    }

    /// Status-Chip; bei „Wahrscheinlich nicht passend“/„Anderer Krankheitsbereich“ darunter der Kurzgrund.
    @ViewBuilder private func status(_ card: TrialCardModel) -> some View {
        if let section = card.section {
            StatusChip(section: section)
            if case .reason(let reason) = card.footer {
                Text(reason)
                    .font(Typo.meta)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            Text(Wording.Components.evaluating)
                .font(Typo.meta)
                .foregroundStyle(Palette.inkSecondary)
        }
    }

    /// Offene Kriterien als Kurztexte unter „Einschlusskriterien – bei mir erfüllt?“ und „Ausschlusskriterien – trifft
    /// das auf mich zu?“; eine Gruppe ohne Einträge entfällt.
    @ViewBuilder private func questions(_ match: TrialMatch) -> some View {
        let summaries = OpenCriteriaSummaries(match)
        if !summaries.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                criteriaGroup(SavedWording.inclusionHeading, summaries.inclusion, identifier: "inclusion")
                criteriaGroup(SavedWording.exclusionHeading, summaries.exclusion, identifier: "exclusion")
            }
        } else if match.count(.unknown) == 0 {
            Text(SavedWording.noOpenCriteria)
                .font(Typo.secondary)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private func criteriaGroup(_ heading: String, _ summaries: [String], identifier: String) -> some View {
        if !summaries.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Spacing.s6) {
                Text(heading)
                    .font(Typo.bannerTitle)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(summaries.enumerated()), id: \.offset) { _, summary in
                    bullet(summary)
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("doctorQuestions.\(identifier).\(item.nctId)")
        }
    }

    @ViewBuilder private var notes: some View {
        let notes = SavedNotes.notes(model: model, item: item)
        if !notes.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Spacing.s6) {
                Text(SavedWording.notesHeading)
                    .font(Typo.bannerTitle)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                ForEach(Array(notes.enumerated()), id: \.offset) { _, entry in
                    bullet(SavedWording.note(SavedWording.answer(entry.note), question: entry.question))
                }
            }
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
            Text(verbatim: "•")
                .font(Typo.secondary)
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityHidden(true)
            Text(text)
                .font(Typo.secondary)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
