//  CriterionDetailView.swift
//  Studienfinder
//
//  Ein Kriterium mit allen Details (Bauplan 6.6): Ergebnis, Ein-/Ausschluss, Zusammenfassung, Erklärung bei
//  Ausschlusskriterien, Begründung, Hinweise zu ungeprüften oder unsicheren Regeln, „Angabe ergänzen“, Originaltext
//  (englisch) und geprüfte Bedingungen. Originaltext und Bedingungen sind sichtbar, nicht eingeklappt: Diese Seite ist
//  der Ort für Details. ID `criterion.view`.
//
//  - „Geprüfte Bedingungen“ nur, wenn sie mehr sagen als die Begründung: ab zwei Bedingungen, bei einem anderen Text
//    (z. B. offener Grund) oder bei einer Annahme. Eine einzelne Bedingung mit demselben Satz wie die Begründung
//    stünde sonst zweimal untereinander.
//  - Kriterien aus den Registerfeldern (Alter, Geschlecht; `RegistryField`) haben keinen Satz im Kriterientext. Statt
//    „Originaltext“ mit einem Platzhalter („Registry: …“) steht dort „Angabe im Register“ mit dem lesbaren Wert.

import StudienfinderCore
import SwiftUI

struct CriterionDetailView: View {
    let model: AppModel
    let nctId: String
    let criterionId: String

    var body: some View {
        TrialPage(model: model, nctId: nctId, title: ResultsWording.criterionTitle, viewID: "criterion.view") { _, match in
            if let result = match.results.first(where: { $0.criterion.id == criterionId }) {
                CriterionDetailContent(model: model, criterion: CriterionPresentation(result))
            } else {
                TrialGoneView(title: ResultsWording.criterionGoneTitle, text: ResultsWording.criterionGoneText)
            }
        }
    }
}

private struct CriterionDetailContent: View {
    let model: AppModel
    let criterion: CriterionPresentation

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            CriterionBadge(met: criterion.met)
            Text(criterion.kindTitle)
                .font(Typo.meta)
                .foregroundStyle(Palette.inkSecondary)
            Text(criterion.summary)
                .font(Typo.trialTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let explanation = criterion.outcomeExplanation {
                bodyText(explanation)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        ResultsCard {
            heading(ResultsWording.reasonHeading)
            bodyText(criterion.reasonText)
            if criterion.openReason == .unreviewed {
                note(ResultsWording.unreviewedDetail)
            }
            if criterion.isLowConfidence {
                Label {
                    Text(ResultsWording.lowConfidence)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle")
                        .accessibilityHidden(true)
                }
                .font(Typo.secondary)
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityElement(children: .combine)
            }
        }
        .accessibilityElement(children: .contain)

        if !criterion.missingLabels.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                ForEach(Array(criterion.missingLabels.enumerated()), id: \.offset) { index, label in
                    Button {
                        model.openPath(.missingLabel(label), singleQuestion: true)
                    } label: {
                        ListRowLabel(
                            title: ResultsWording.addInformation(label),
                            subtitle: model.isExampleProfile ? ResultsWording.availableWithOwnProfile : nil,
                            systemImage: "plus.circle",
                            isLocked: model.isExampleProfile)
                    }
                    .buttonStyle(.plain)
                    // Im Beispiel gesperrt: deaktiviert, die Unterzeile sagt warum (Kontrast bleibt AA).
                    .disabled(model.isExampleProfile)
                    .accessibilityIdentifier("criterion.addInformation.\(index)")
                }
            }
        }

        ResultsCard {
            if let field = criterion.registryField {
                heading(ResultsWording.registryFieldHeading)
                Group {
                    if field.isEnglish {
                        Text(registryEnglish: field.text)
                    } else {
                        Text(field.text)
                    }
                }
                .font(Typo.body)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            } else {
                heading(ResultsWording.originalTextHeading)
                Text(registryEnglish: criterion.originalText)
                    .font(Typo.body)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("criterion.originalText")

        if criterion.showsConditionDetails {
            ResultsCard {
                heading(ResultsWording.conditionsHeading)
                ForEach(criterion.conditions) { line in
                    ResultsBulletText(text: line.displayText)
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.ink)
                        .accessibilityElement(children: .combine)
                }
            }
            .accessibilityElement(children: .contain)
        }
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(Typo.cardTitle)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func bodyText(_ text: String) -> some View {
        Text(text)
            .font(Typo.body)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(Typo.secondary)
            .foregroundStyle(Palette.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
