import StudienfinderCore
import SwiftUI

/// Selbstauskunft-Checkliste: Fragen (`patientQuestionDe`) zu offenen Kriterien mit Ja / Nein / Weiß nicht.
///
/// Die Antworten sind eine persönliche Notiz. Sie werden über `AppModel.setSelfAssessment` verschlüsselt lokal
/// gespeichert und verändern den Status der Engine nicht.
struct SelfAssessmentView: View {
    let model: AppModel
    let nctId: String
    let criteria: [CriterionPresentation]

    var body: some View {
        let questions = criteria.filter { criterion in
            criterion.patientQuestion != nil
                && (criterion.met == .unknown || answer(for: criterion) != nil)
        }
        if !questions.isEmpty {
            ResultsSectionHeader(
                title: ResultsWording.selfAssessmentTitle, subtitle: ResultsWording.selfAssessmentSubtitle)
            ResultsCard {
                Text(ResultsWording.selfAssessmentIntro)
                    .font(.subheadline)
                ForEach(Array(questions.enumerated()), id: \.element.id) { index, criterion in
                    if index > 0 { Divider() }
                    SelfAssessmentQuestionRow(
                        question: criterion.patientQuestion ?? criterion.summary,
                        answer: answer(for: criterion)
                    ) { answer in
                        Task { await model.setSelfAssessment(nctId: nctId, criterionId: criterion.id, answer: answer) }
                    }
                }
            }
        }
    }

    private func answer(for criterion: CriterionPresentation) -> Bool? {
        model.selfAssessment(nctId: nctId, criterionId: criterion.id)
    }
}

/// Eine Frage mit drei Antwortknöpfen; bei großer Schrift untereinander statt nebeneinander.
struct SelfAssessmentQuestionRow: View {
    let question: String
    let answer: Bool?
    let onSelect: (Bool?) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Text(question)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Spacing.s) { choices }
                VStack(alignment: .leading, spacing: Theme.Spacing.s) { choices }
            }
            Text("Ihre Notiz: \(SelfAssessmentChoice(answer).title)")
                .font(.footnote)
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
    }

    /// Wirkt einzeilig wie eine Kapsel, bleibt bei mehrzeiligem Text (große Schrift) ein Rechteck.
    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Theme.minTapTarget / 2, style: .continuous)
    }

    @ViewBuilder private var choices: some View {
        ForEach(SelfAssessmentChoice.allCases, id: \.self) { choice in
            let isSelected = SelfAssessmentChoice(answer) == choice
            Button {
                onSelect(choice.answer)
            } label: {
                Label(choice.title, systemImage: isSelected ? "largecircle.fill.circle" : "circle")
                    .padding(.horizontal, Theme.Spacing.l)
                    .frame(minWidth: Theme.minTapTarget, minHeight: Theme.minTapTarget)
                    .background(shape.fill(isSelected ? Theme.Colors.info.opacity(0.15) : Color.clear))
                    .overlay(
                        shape.strokeBorder(
                            isSelected ? Theme.Colors.info : Theme.Colors.secondaryText, lineWidth: isSelected ? 2 : 1))
                    .contentShape(shape)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(choice.title)
            // Mehrere Fragen pro Seite: Der Hinweis sagt beim Wechsel zwischen den Knöpfen, worauf sich „Ja“ bezieht
            // (wie `ProfileAnswerPicker`).
            .accessibilityHint(question)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }
}

/// Antwortmöglichkeiten; „Weiß nicht“ entspricht keiner gespeicherten Antwort.
enum SelfAssessmentChoice: CaseIterable, Hashable {
    case yes, no, unknown

    init(_ answer: Bool?) {
        switch answer {
        case true?: self = .yes
        case false?: self = .no
        case nil: self = .unknown
        }
    }

    var answer: Bool? {
        switch self {
        case .yes: true
        case .no: false
        case .unknown: nil
        }
    }

    var title: String {
        switch self {
        case .yes: ResultsWording.answerYes
        case .no: ResultsWording.answerNo
        case .unknown: ResultsWording.answerUnknown
        }
    }
}
