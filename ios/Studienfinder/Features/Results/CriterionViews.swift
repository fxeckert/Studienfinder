import StudienfinderCore
import SwiftUI

// Kriterien der Studiendetailseite: gruppiert nach nicht erfüllt / offen / erfüllt, jeweils mit Begründung,
// aufklappbarem Originaltext und „Angabe ergänzen“ für fehlende Profilangaben.

/// Kriterien in drei Gruppen. „Nicht erfüllt“ und „Offen“ sind aufgeklappt, „Erfüllt“ ist eingeklappt.
struct CriteriaGroupsView: View {
    let model: AppModel
    let criteria: [CriterionPresentation]

    @State private var isMetExpanded = false

    var body: some View {
        ResultsSectionHeader(
            title: "Kriterien",
            subtitle: criteria.count == 1
                ? "1 Kriterium aus dem Register, von KI aufbereitet"
                : "\(criteria.count) Kriterien aus dem Register, von KI aufbereitet")
        if criteria.isEmpty {
            ResultsCard {
                Text(ResultsWording.noCriteria)
                    .font(.subheadline)
            }
        }
        ForEach(CriterionGroup.order, id: \.self) { met in
            let group = criteria.filter { $0.met == met }
            if !group.isEmpty {
                ResultsCard {
                    if met == .true {
                        DisclosureGroup(isExpanded: $isMetExpanded) {
                            rows(group)
                                .padding(.top, Theme.Spacing.s)
                        } label: {
                            groupHeader(met, count: group.count)
                        }
                    } else {
                        groupHeader(met, count: group.count)
                        rows(group)
                    }
                }
            }
        }
    }

    private func groupHeader(_ met: TV, count: Int) -> some View {
        Label {
            Text("\(CriterionGroup.title(met)) (\(count))")
                .font(.headline)
                .foregroundStyle(.primary)
        } icon: {
            Image(systemName: CriterionBadge.systemImage(for: met))
                .foregroundStyle(CriterionBadge.color(for: met))
        }
        .frame(minHeight: Theme.minTapTarget, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(CriterionGroup.title(met)): \(count == 1 ? "1 Kriterium" : "\(count) Kriterien")")
        .accessibilityAddTraits(.isHeader)
    }

    private func rows(_ group: [CriterionPresentation]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(Array(group.enumerated()), id: \.element.id) { index, criterion in
                if index > 0 { Divider() }
                CriterionRowView(model: model, criterion: criterion)
            }
        }
    }
}

/// Ein Kriterium: Ergebnis (Symbol + Text), Art (Ein-/Ausschluss), Zusammenfassung und Begründung.
struct CriterionRowView: View {
    let model: AppModel
    let criterion: CriterionPresentation

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                CriterionBadge(met: criterion.met)
                Text(criterion.kindTitle)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.Colors.secondaryText)
                Text(criterion.summary)
                if let explanation = criterion.outcomeExplanation {
                    Text(explanation)
                        .font(.subheadline)
                }
                Text("Begründung: \(criterion.reasonText)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.Colors.secondaryText)
                if criterion.openReason == .unreviewed {
                    Text(ResultsWording.unreviewedDetail)
                        .font(.footnote)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            // Das Beispielprofil ist nur lesbar; „Angabe fehlt: …“ steht schon in der Begründung.
            if !model.isExampleProfile {
                ForEach(criterion.missingLabels, id: \.self) { label in
                    AddInformationLink(model: model, label: label)
                }
            }

            DisclosureGroup {
                details
                    .padding(.top, Theme.Spacing.xs)
            } label: {
                ResultsDisclosureLabel(title: ResultsWording.detailsDisclosure)
                    .font(.subheadline)
            }
        }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(ResultsWording.originalTextHeading)
                    .font(.footnote.weight(.semibold))
                Text(registryEnglish: criterion.originalText)
                    .font(.callout)
            }
            .accessibilityElement(children: .combine)

            if !criterion.conditions.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text("Geprüfte Bedingungen")
                        .font(.footnote.weight(.semibold))
                    ForEach(criterion.conditions) { line in
                        ResultsBulletText(text: line.displayText)
                            .font(.footnote)
                            .accessibilityElement(children: .combine)
                    }
                }
            }

            if criterion.isLowConfidence {
                Label(ResultsWording.lowConfidence, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Fehlende Angaben der ganzen Studie auf einen Blick. Im Beispielprofil (nur lesbar) als Liste mit dem Weg zum
/// eigenen Profil statt „Angabe ergänzen“.
struct MissingInformationCard: View {
    let model: AppModel
    let labels: [String]

    var body: some View {
        ResultsCard {
            Label {
                Text(ResultsWording.missingInfoTitle)
                    .font(.headline)
            } icon: {
                Image(systemName: "square.and.pencil")
                    .foregroundStyle(Theme.Colors.open)
                    .accessibilityHidden(true)
            }
            .accessibilityAddTraits(.isHeader)
            if model.isExampleProfile {
                Text(ResultsWording.exampleMissingInfoIntro)
                    .font(.subheadline)
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    ForEach(labels, id: \.self) { label in
                        ResultsBulletText(text: label)
                    }
                }
                StartOwnProfileButton(model: model)
            } else {
                Text(ResultsWording.missingInfoIntro)
                    .font(.subheadline)
                ForEach(labels, id: \.self) { label in
                    AddInformationLink(model: model, label: label)
                }
            }
        }
    }
}

/// „Angabe ergänzen“: öffnet das passende Profilformular im selben Navigationsstapel; nach dem Speichern führt
/// „Zurück“ zur Studie, deren Auswertung die Engine inzwischen neu berechnet hat.
struct AddInformationLink: View {
    let model: AppModel
    /// `CriterionResult.missing`-Text der Engine, z. B. „Geburtsdatum“ oder „Biomarker EGFR“.
    let label: String

    var body: some View {
        NavigationLink {
            // Mit Profil wird „Details zu …“ dem gemeinten Profileintrag zugeordnet.
            ProfileSectionEditor(model: model, section: ProfileSection.forMissingLabel(label, profile: model.profile))
        } label: {
            Label("\(Wording.Criterion.addInformation): \(label)", systemImage: "plus.circle")
                .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget, alignment: .leading)
        }
        .buttonStyle(.bordered)
        // Rechteck statt Kapsel: Bei großer Schrift und mehrzeiligem Text bliebe sonst nur ein Oval.
        .buttonBorderShape(.roundedRectangle)
    }
}
