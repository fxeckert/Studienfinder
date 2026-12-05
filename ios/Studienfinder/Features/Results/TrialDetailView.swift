import StudienfinderCore
import SwiftUI

/// Studiendetail (Spezifikation 5.4): Status mit entscheidenden Gründen, Kohorte, Kriterien nach Ergebnis,
/// fehlende Angaben, Selbstauskunft, Zentren und Kontakt, Angaben zur Studie und Quelle.
struct TrialDetailView: View {
    let model: AppModel
    let nctId: String

    var body: some View {
        Group {
            if let match = model.match(for: nctId), let trial = model.trial(for: nctId) {
                content(match: match, trial: trial)
            } else {
                ContentUnavailableView {
                    Label(ResultsWording.trialGoneTitle, systemImage: "doc.questionmark")
                } description: {
                    Text(ResultsWording.trialGoneText)
                }
            }
        }
        .navigationTitle("Studiendetail")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("trialDetail.view")
        .exampleProfileMarker(model.isExampleProfile)
    }

    private func content(match: TrialMatch, trial: TrialEntry) -> some View {
        let criteria = match.results.map(CriterionPresentation.init)
        let missingLabels = Self.uniqueMissingLabels(criteria)
        return ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                TrialDetailHeader(match: match, trial: trial, criteria: criteria)

                DisclaimerFooter(dataAsOf: model.dataAsOf)
                    .cardStyle()

                if !missingLabels.isEmpty {
                    MissingInformationCard(model: model, labels: missingLabels)
                }

                CriteriaGroupsView(model: model, criteria: criteria)

                SelfAssessmentView(model: model, nctId: nctId, criteria: criteria)

                TrialSitesCard(model: model, match: match, trial: trial)

                TrialAboutCard(trial: trial)

                TrialSourceCard(trial: trial, dataAsOf: model.dataAsOf)
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Theme.Colors.groupedBackground)
    }

    /// Fehlende Angaben aller offenen Kriterien, in der Reihenfolge ihres ersten Auftretens.
    static func uniqueMissingLabels(_ criteria: [CriterionPresentation]) -> [String] {
        var seen = Set<String>()
        return criteria.flatMap(\.missingLabels).filter { seen.insert($0).inserted }
    }
}

// MARK: - Kopf

/// Titel, Status, entscheidende Gründe und ausgewertete Kohorte.
private struct TrialDetailHeader: View {
    let match: TrialMatch
    let trial: TrialEntry
    let criteria: [CriterionPresentation]

    var body: some View {
        ResultsCard {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(registryEnglish: trial.title)
                    .font(.title3.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Text(identifierLine)
                    .font(.footnote.monospaced())
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            StatusBadge(status: match.status)

            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                ForEach(Array(DecisiveReasons.lines(for: match, criteria: criteria, trial: trial).enumerated()), id: \.offset) {
                    ResultsBulletText(text: $0.element)
                        .font(.subheadline)
                }
            }
            .accessibilityElement(children: .combine)

            if let cohort {
                Divider()
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(ResultsWording.cohortTitle)
                        .font(.subheadline)
                        .foregroundStyle(Theme.Colors.secondaryText)
                    Text(registryEnglish: cohort.label)
                    if let description = ResultsFormat.nonEmpty(cohort.descriptionDe) {
                        Text(description)
                            .font(.subheadline)
                    }
                    Text(ResultsWording.cohortExplanation)
                        .font(.footnote)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var identifierLine: String {
        [trial.nctId, ResultsFormat.nonEmpty(trial.acronym)].compactMap(\.self).joined(separator: " · ")
    }

    /// Kohorten-Label aus dem Katalog (`trial.rules.cohorts`).
    private var cohort: Cohort? {
        guard let id = match.cohort else { return nil }
        return trial.rules.cohorts.first { $0.id == id }
    }
}

// MARK: - Zentren und Kontakt

/// Nächstes Zentrum, Link zur Zentrenliste und zur Kontakt-Vorlage.
private struct TrialSitesCard: View {
    let model: AppModel
    let match: TrialMatch
    let trial: TrialEntry

    var body: some View {
        let recruiting = trial.sitesDe.filter(RuleCodes.isRecruiting).count
        ResultsSectionHeader(title: ResultsWording.sitesAndContactTitle)
        ResultsCard {
            if let site = match.nearestSite {
                ResultsFactRow(
                    label: "Nächstes rekrutierendes Zentrum (Luftlinie)",
                    value: [ResultsFormat.nonEmpty(site.facility), ResultsFormat.nonEmpty(site.city),
                            ResultsFormat.distance(km: site.km)]
                        .compactMap(\.self)
                        .joined(separator: ", "))
            } else if recruiting == 0 {
                Text(ResultsWording.noRecruitingSite)
                    .font(.subheadline)
            }

            NavigationLink {
                SitesView(model: model, nctId: trial.nctId)
            } label: {
                ResultsLinkLabel(
                    title: recruiting == 1
                        ? "Zentren in Deutschland (1 rekrutierend)"
                        : "Zentren in Deutschland (\(recruiting) rekrutierend)",
                    systemImage: "building.2")
            }

            Divider()

            NavigationLink {
                ContactView(model: model, nctId: trial.nctId)
            } label: {
                ResultsLinkLabel(title: ResultsWording.createContact, systemImage: "envelope")
            }
        }
    }
}

// MARK: - Über die Studie

private struct TrialAboutCard: View {
    let trial: TrialEntry

    var body: some View {
        ResultsSectionHeader(title: ResultsWording.aboutTitle, subtitle: ResultsWording.aboutSubtitle)
        ResultsCard {
            if let studyType = ResultsFormat.studyType(trial.studyType) {
                ResultsFactRow(label: "Studienart", value: studyType)
            }
            if let phases = ResultsFormat.phases(trial.phases) {
                ResultsFactRow(label: "Phase", value: phases)
            }
            if let status = ResultsFormat.registryStatus(trial.overallStatus) {
                ResultsFactRow(label: "Status im Register", value: status)
            }
            if let sponsor = ResultsFormat.nonEmpty(trial.sponsor) {
                ResultsFactRow(label: "Sponsor", value: sponsor, isEnglish: true)
            }
            if !trial.conditions.isEmpty {
                ResultsFactRow(
                    label: "Erkrankungen laut Register (Englisch)",
                    value: trial.conditions.joined(separator: ", "),
                    isEnglish: true)
            }
            if let officialTitle = ResultsFormat.nonEmpty(trial.officialTitle), officialTitle != trial.title {
                ResultsFactRow(label: "Offizieller Titel (Englisch)", value: officialTitle, isEnglish: true)
            }
            if let summary = ResultsFormat.nonEmpty(trial.briefSummary) {
                DisclosureGroup {
                    Text(registryEnglish: summary)
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, Theme.Spacing.xs)
                } label: {
                    ResultsDisclosureLabel(title: ResultsWording.briefSummaryTitle)
                }
            }
        }
    }
}

// MARK: - Quelle

/// NCT-Nummer, „Last Update Posted“, Abrufdatum und Registerlink (öffnet Safari).
private struct TrialSourceCard: View {
    let trial: TrialEntry
    let dataAsOf: CalendarDate?
    @Environment(\.openURL) private var openURL

    var body: some View {
        ResultsSectionHeader(title: ResultsWording.sourceTitle)
        ResultsCard {
            ResultsFactRow(label: "Register", value: ResultsWording.sourceRegistry)
            ResultsFactRow(label: "NCT-Nummer", value: trial.nctId)
            if let lastUpdate = ResultsFormat.nonEmpty(trial.lastUpdate) {
                ResultsFactRow(label: ResultsWording.lastUpdatePosted, value: Wording.formattedISO(lastUpdate))
            }
            ResultsFactRow(label: ResultsWording.dataRetrieved, value: Wording.formatted(dataAsOf))
            Text(ResultsWording.sourceProcessing)
                .font(.footnote)

            if let url = ExternalLinks.registry(nctId: trial.nctId) {
                Button {
                    openURL(url)
                } label: {
                    Label(ResultsWording.openInRegistry, systemImage: "safari")
                }
                .buttonStyle(.secondaryAction)
                .accessibilityHint("Öffnet die Studie auf clinicaltrials.gov in Safari.")
                Text(ResultsWording.openInRegistryNote)
                    .font(.footnote)
            }

            if let notes = ResultsFormat.nonEmpty(trial.rules.trialNotes) {
                DisclosureGroup {
                    Text(registryEnglish: notes)
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, Theme.Spacing.xs)
                } label: {
                    ResultsDisclosureLabel(title: ResultsWording.trialNotesTitle)
                }
            }
        }
    }
}
