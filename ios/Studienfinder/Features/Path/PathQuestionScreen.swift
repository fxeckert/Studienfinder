//  PathQuestionScreen.swift
//  Studienfinder
//
//  Eine Frage pro Screen (Bauplan 5.3, R1). Von oben nach unten: Kopfzeile („Zurück“, „Später weiter“),
//  Fortschritt der Station, Begleitsatz, Fragetitel, Hinweis, Antworten, Hinweiskasten; unten „Weiter“ bzw. „Fertig“.
//  Nach jedem Wechsel geht der VoiceOver-Fokus auf den Begleitsatz. Mit „Bewegung reduzieren“ überblendet der
//  Wechsel nur. IDs: `question.view`, `question.back`, `question.later`, `question.progress`, `question.title`,
//  `question.next`, Antworten `answer.<frage-id>.<option-id>`.

import SwiftUI
import StudienfinderCore

struct PathQuestionScreen: View {
    let model: AppModel
    @Bindable var controller: PathFlowController

    @AccessibilityFocusState private var companionFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isConfirmingDiseaseChange = false
    @State private var isConfirmingTreatedNo = false
    @State private var saveFailures = 0

    var body: some View {
        if let context = PathFlowController.context(of: model), let question = controller.currentQuestion {
            screen(question, context: context)
        }
    }

    private func screen(_ question: PathQuestion, context: PathContext) -> some View {
        ActionBarScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                header
                progress(question, context: context)
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    CompanionBubble(question.companion(context))
                        .accessibilityFocused($companionFocused)
                    titleBlock(question, context: context)
                    answers(question, context: context)
                    notices(question, context: context)
                }
                .id(controller.transition)
                .transition(Motion.questionTransition(reduceMotion))
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .readableContentWidth()
            .animation(Motion.standard(reduceMotion), value: controller.transition)
        } bar: {
            Button(controller.isLastStep(context) ? PathWording.Question.finish : PathWording.Question.next) {
                tapNext(question, context: context)
            }
            .buttonStyle(.primary)
            .disabled(controller.pendingWrite(context) == nil || controller.isSaving)
            .accessibilityIdentifier("question.next")
        }
        .background(Palette.page)
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("question.view")
        .sensoryFeedback(.error, trigger: saveFailures)
        .onChange(of: controller.transition, initial: true) {
            focusCompanion()
        }
        .onChange(of: model.profile) {
            controller.refreshIfUntouched(model: model)
        }
        .alert(PathWording.Dialogs.changeDiseaseTitle, isPresented: $isConfirmingDiseaseChange) {
            Button(PathWording.Dialogs.changeDisease, role: .destructive) { save() }
            Button(PathWording.Dialogs.cancel, role: .cancel) {}
        } message: {
            Text(PathWording.Dialogs.changeDiseaseMessage)
        }
        .alert(PathWording.Dialogs.treatedNoMessage, isPresented: $isConfirmingTreatedNo) {
            Button(PathWording.Dialogs.understood) { save() }
            Button(PathWording.Dialogs.view) { save(override: .question("therapies.list")) }
        }
    }

    // MARK: Kopf

    private var header: some View {
        HStack(spacing: Theme.Spacing.s) {
            if controller.canGoBack {
                RoundIconButton(systemImage: "chevron.left", accessibilityLabel: PathWording.Question.back) {
                    controller.back(model: model)
                }
                .accessibilityHint(PathWording.Question.backHint)
                .accessibilityIdentifier("question.back")
            }
            Spacer(minLength: Theme.Spacing.s)
            Button(PathWording.Question.later) {
                Task { await controller.later(model: model) }
            }
            .buttonStyle(.textLink)
            .disabled(controller.isSaving)
            .accessibilityHint(PathWording.Question.laterHint)
            .accessibilityIdentifier("question.later")
        }
        .frame(minHeight: Theme.MinHeight.tap)
    }

    @ViewBuilder private func progress(_ question: PathQuestion, context: PathContext) -> some View {
        if let position = controller.stationPosition(context) {
            QuestionProgressBar(
                total: position.total,
                current: position.current,
                label: Wording.Components.questionProgress(station: question.station.title, current: position.current,
                                                           total: position.total)
            )
            .accessibilityIdentifier("question.progress")
        }
    }

    @ViewBuilder private func titleBlock(_ question: PathQuestion, context: PathContext) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(question.title(context))
                .font(Typo.question)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("question.title")
            if let hint = question.hint(context) {
                Text(hint)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: Antworten

    @ViewBuilder private func answers(_ question: PathQuestion, context: PathContext) -> some View {
        switch question.form {
        case .single, .multiple:
            PathChoiceAnswers(question: question, context: context, input: $controller.input)
        case .matrix:
            PathMatrixAnswers(question: question, context: context, input: $controller.input)
        case .list:
            switch question.id {
            case "disease.otherConditions":
                PathConditionsAnswers(question: question, context: context, input: $controller.input)
            case "findings.labs":
                PathLabsAnswers(question: question, context: context, input: $controller.input)
            case "therapies.list":
                PathTherapyAnswers(model: model, context: context)
            default:
                PathPlaceAnswers(question: question, context: context, places: model.places, input: $controller.input)
            }
        }
    }

    /// Mischstand (R6) mit Link auf den Detail-Editor und Löschhinweise (R8).
    @ViewBuilder private func notices(_ question: PathQuestion, context: PathContext) -> some View {
        if let mixed = question.mixedState(context) {
            PathNoticeBox(PathWording.Notices.mixed(mixed)) {
                NavigationLink {
                    ProfileSectionEditor(model: model, section: question.editorSection)
                        .toolbar(.visible, for: .navigationBar)
                } label: {
                    Text(PathWording.Question.mixedEditorLink)
                }
                .buttonStyle(.textLink)
                .accessibilityIdentifier("question.mixedEditor")
            }
        }
        if let notice = question.notice(controller.input, context) {
            PathNoticeBox(notice)
        }
    }

    // MARK: Weiter

    private func tapNext(_ question: PathQuestion, context: PathContext) {
        if question.id == "disease.primary",
           PathQuestionCatalog.requiresDiseaseChangeConfirmation(controller.input, context) {
            isConfirmingDiseaseChange = true
            return
        }
        if question.id == "therapies.treated", controller.input.choice == PathOption.no,
           !context.profile.therapies.isEmpty {
            isConfirmingTreatedNo = true
            return
        }
        save()
    }

    private func save(override: PathNavigator.Step? = nil) {
        Task {
            let saved = await controller.next(model: model, override: override)
            if !saved, model.alertMessage != nil { saveFailures += 1 }
        }
    }

    private func focusCompanion() {
        Task {
            // Kurz warten, bis der neue Screen steht; sonst landet VoiceOver auf dem alten Element.
            try? await Task.sleep(for: .milliseconds(400))
            companionFocused = true
        }
    }
}
