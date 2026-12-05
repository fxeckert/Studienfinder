//  TrialMoreView.swift
//  Studienfinder
//
//  „Mehr erfahren“ (Bauplan 6.6): alle Details einer Studie einen Tipp hinter der Studie.
//  1. Pflicht-Banner (Rahmen `TrialPage`)
//  2. „Warum diese Einordnung“: Status und alle entscheidenden Gründe, dazu die ausgewertete Teilgruppe
//  3. „Alle Kriterien“
//  4. „Über die Studie“: Studienart, Phase, Status im Register, Sponsor (gleich gewichtet), Erkrankungen, offizieller
//     Titel, Kurzbeschreibung als Disclosure
//  5. „Quelle“: Register, NCT, „Zuletzt im Register aktualisiert“, Abrufdatum, KI-Aufbereitung, Registerknopf mit
//     Hinweis, KI-Anmerkungen als Disclosure
//  6. „Zentren“; 7. nur mit eigenem Profil „Kontakt aufnehmen“
//  ID `trialMore.view`.

import StudienfinderCore
import SwiftUI

struct TrialMoreView: View {
    let model: AppModel
    let nctId: String

    var body: some View {
        TrialPage(model: model, nctId: nctId, title: ResultsWording.moreTitle, viewID: "trialMore.view") { trial, match in
            let criteria = match.results.map(CriterionPresentation.init)
            reasonsSection(trial: trial, match: match, criteria: criteria)

            NavigationLink {
                CriteriaListView(model: model, nctId: nctId, filter: nil)
            } label: {
                ListRowLabel(
                    title: ResultsWording.allCriteria, count: criteria.count,
                    countLabel: ResultsWording.criteriaCount(criteria.count), systemImage: "list.bullet")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("trialMore.criteria")

            TrialAboutSection(trial: trial)
            TrialSourceSection(trial: trial, dataAsOf: model.dataAsOf)

            NavigationLink {
                SitesView(model: model, nctId: nctId)
            } label: {
                ListRowLabel(title: ResultsWording.sitesTitle, symbol: .sites)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("trialMore.sites")

            if !model.isExampleProfile {
                NavigationLink {
                    ContactSitePickerView(model: model, nctId: nctId)
                } label: {
                    ListRowLabel(title: ResultsWording.contactAction, systemImage: "envelope")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("trialMore.contact")
            }
        }
    }

    private func reasonsSection(trial: TrialEntry, match: TrialMatch, criteria: [CriterionPresentation]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            ResultsSectionHeader(title: ResultsWording.whyThisClassification)
            ResultsCard {
                StatusChip(section: ResultSection(match.status))
                ForEach(Array(DecisiveReasons.lines(for: match, criteria: criteria, trial: trial).enumerated()),
                        id: \.offset) { _, line in
                    ResultsBulletText(text: line)
                        .font(Typo.body)
                        .foregroundStyle(Palette.ink)
                }
                if let cohort = CohortDisplay(match: match, trial: trial) {
                    Divider()
                    CohortText(cohort: cohort)
                        .font(Typo.cardTitle)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    ResultsNote(text: ResultsWording.cohortExplanation)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("trialMore.reasons")
    }
}

// MARK: - Über die Studie

private struct TrialAboutSection: View {
    let trial: TrialEntry

    @State private var isSummaryExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            ResultsSectionHeader(title: ResultsWording.aboutTitle, subtitle: ResultsWording.aboutSubtitle)
            ResultsCard {
                if let studyType = ResultsFormat.studyType(trial.studyType) {
                    ResultsFactRow(label: ResultsWording.studyTypeLabel, value: studyType)
                }
                if let phases = ResultsFormat.phases(trial.phases) {
                    ResultsFactRow(label: ResultsWording.phaseLabel, value: phases)
                }
                if let status = ResultsFormat.registryStatus(trial.overallStatus) {
                    ResultsFactRow(label: ResultsWording.registryStatusLabel, value: status)
                }
                if let sponsor = ResultsFormat.nonEmpty(trial.sponsor) {
                    ResultsFactRow(label: ResultsWording.sponsorLabel, value: sponsor, isEnglish: true)
                }
                if !trial.conditions.isEmpty {
                    ResultsFactRow(
                        label: ResultsWording.conditionsLabel, value: trial.conditions.joined(separator: ", "),
                        isEnglish: true)
                }
                if let officialTitle = ResultsFormat.nonEmpty(trial.officialTitle), officialTitle != trial.title {
                    ResultsFactRow(label: ResultsWording.officialTitleLabel, value: officialTitle, isEnglish: true)
                }
                if let summary = ResultsFormat.nonEmpty(trial.briefSummary) {
                    DisclosureGroup(isExpanded: $isSummaryExpanded.animation(Motion.standard(reduceMotion))) {
                        Text(registryEnglish: summary)
                            .font(Typo.body)
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, Theme.Spacing.xs)
                    } label: {
                        ResultsDisclosureLabel(title: ResultsWording.briefSummaryTitle)
                    }
                    .tint(Palette.inkSecondary)
                    .accessibilityIdentifier("trialMore.briefSummary")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("trialMore.about")
    }
}

// MARK: - Quelle

/// Register, NCT-Nummer, „Zuletzt im Register aktualisiert“, Abrufdatum und Registerlink (öffnet Safari).
private struct TrialSourceSection: View {
    let trial: TrialEntry
    let dataAsOf: CalendarDate?

    @State private var areNotesExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            ResultsSectionHeader(title: ResultsWording.sourceTitle)
            ResultsCard {
                ResultsFactRow(label: ResultsWording.registryLabel, value: ResultsWording.sourceRegistry)
                ResultsFactRow(label: ResultsWording.nctLabel, value: trial.nctId)
                if let lastUpdate = ResultsFormat.nonEmpty(trial.lastUpdate) {
                    ResultsFactRow(label: ResultsWording.lastUpdatePosted, value: Wording.formattedISO(lastUpdate))
                }
                ResultsFactRow(label: ResultsWording.dataRetrieved, value: Wording.formatted(dataAsOf))
                ResultsNote(text: ResultsWording.sourceProcessing)

                if let url = ExternalLinks.registry(nctId: trial.nctId) {
                    RegistryButton(url: url)
                }

                if let notes = ResultsFormat.nonEmpty(trial.rules.trialNotes) {
                    DisclosureGroup(isExpanded: $areNotesExpanded.animation(Motion.standard(reduceMotion))) {
                        Text(registryEnglish: notes)
                            .font(Typo.body)
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, Theme.Spacing.xs)
                    } label: {
                        ResultsDisclosureLabel(title: ResultsWording.trialNotesTitle)
                    }
                    .tint(Palette.inkSecondary)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("trialMore.source")
    }
}

/// „Im Register öffnen“ mit dem Hinweis direkt darunter (der Registerbetreiber in den USA sieht den Aufruf).
struct RegistryButton: View {
    let url: URL

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Button {
                openURL(url)
            } label: {
                Label(ResultsWording.openInRegistry, systemImage: "safari")
            }
            .buttonStyle(.secondaryFullWidth)
            .accessibilityHint(ResultsWording.openInRegistryHint)
            .accessibilityIdentifier("trial.openRegistry")
            ResultsNote(text: ResultsWording.openInRegistryNote)
        }
    }
}
