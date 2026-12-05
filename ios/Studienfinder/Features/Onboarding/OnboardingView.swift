//  OnboardingView.swift
//  Studienfinder
//
//  Full-screen onboarding (spec 5.1): four information pages (purpose, limits, doctor, privacy) and the choice
//  "Eigenes Profil anlegen" / "Fiktives Beispielprofil ansehen", confirmed with "Ich habe verstanden".
//  Navigation only with visible buttons (no swipe-only gestures, spec section 7).
//
//  UI-test identifiers: "onboarding.next", "onboarding.back", "onboarding.option.own",
//  "onboarding.example.<profile id>" (e.g. "onboarding.example.P1-nsclc-egfr"), "onboarding.confirm",
//  "onboarding.restore".

import SwiftUI

struct OnboardingView: View {
    let model: AppModel

    enum Step: Int, CaseIterable, Hashable {
        case purpose
        case limits
        case doctor
        case privacy
        case choice
    }

    @State private var step: Step = .purpose
    @State private var choice: OnboardingChoice = .ownProfile
    @State private var isStarting = false
    @State private var isImportPresented = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            OnboardingProgressHeader(step: step, onBack: goBack)

            ScrollViewReader { proxy in
                ScrollView {
                    page
                        .id(step)
                        .padding(.horizontal, Theme.Spacing.xl)
                        .padding(.vertical, Theme.Spacing.l)
                        .readableContentWidth()
                        .transition(pageTransition)
                }
                .scrollBounceBehavior(.basedOnSize)
                .onChange(of: step) { _, newStep in
                    proxy.scrollTo(newStep, anchor: .top)
                }
            }
        }
        .background(Theme.Colors.groupedBackground)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
        .profileImport(isPresented: $isImportPresented, model: model)
    }

    // MARK: Pages

    @ViewBuilder private var page: some View {
        switch step {
        case .purpose:
            OnboardingInfoPage(
                systemImage: "magnifyingglass",
                title: Wording.Onboarding.purposeTitle,
                lead: Wording.Onboarding.purposeBody,
                points: [
                    .init(systemImage: "list.bullet.clipboard", text: "Sie geben Ihre Angaben selbst ein: Diagnosen, Befunde, Therapien."),
                    .init(systemImage: "checklist", text: "Die App zeigt für jede Studie, welche Kriterien nach Ihren Angaben erfüllt, nicht erfüllt oder offen sind – immer mit Begründung."),
                    .init(systemImage: "building.2", text: "\(Wording.eligibilityOnlyByCenter)."),
                ],
                callout: .init(title: "Zweckbestimmung", text: Wording.purpose),
                note: Wording.Onboarding.purposeNote
            )
        case .limits:
            OnboardingInfoPage(
                systemImage: "info.circle",
                title: Wording.Onboarding.limitsTitle,
                lead: nil,
                points: [
                    .init(systemImage: "globe", text: Wording.Onboarding.limitsSource),
                    .init(systemImage: "calendar", text: Wording.Onboarding.limitsDataAsOf(model.dataAsOf)),
                    .init(systemImage: "doc.text.magnifyingglass", text: Wording.Onboarding.limitsAI),
                    .init(systemImage: "eye", text: Wording.Onboarding.limitsVisible),
                ],
                callout: .init(title: "Wichtig", text: Wording.errorHint),
                note: nil
            )
        case .doctor:
            OnboardingInfoPage(
                systemImage: "stethoscope",
                title: Wording.Onboarding.doctorTitle,
                lead: Wording.Onboarding.doctorBody,
                points: [],
                callout: nil,
                note: Wording.Onboarding.doctorNote
            )
        case .privacy:
            OnboardingInfoPage(
                systemImage: "lock.shield",
                title: Wording.Onboarding.privacyTitle,
                lead: nil,
                points: [
                    .init(systemImage: "iphone", text: Wording.Onboarding.privacyPromise),
                    .init(systemImage: "person.crop.circle.badge.xmark", text: Wording.Onboarding.privacyNoAccount),
                    .init(systemImage: "square.and.arrow.up", text: "Den Export finden Sie später unter Einstellungen → „\(Wording.Settings.export)“. Die Sicherung ist nur mit Ihrem Wiederherstellungscode lesbar."),
                ],
                callout: nil,
                note: nil
            )
        case .choice:
            OnboardingChoiceView(
                examples: model.examples,
                choice: $choice,
                onRestore: { isImportPresented = true }
            )
        }
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        VStack(spacing: Theme.Spacing.s) {
            if step == .choice {
                Button(action: start) {
                    if isStarting {
                        ProgressView()
                    } else {
                        Text(Wording.Onboarding.confirm)
                    }
                }
                .buttonStyle(.primaryAction)
                .disabled(isStarting || !choice.isAvailable(in: model.examples))
                .accessibilityHint(Wording.Onboarding.confirmSummary)
                .accessibilityIdentifier("onboarding.confirm")
            } else {
                Button(Wording.Onboarding.next, action: goForward)
                    .buttonStyle(.primaryAction)
                    .accessibilityIdentifier("onboarding.next")
            }
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.vertical, Theme.Spacing.m)
        .readableContentWidth()
        .background(.bar)
    }

    // MARK: Actions

    /// The old page leaves at once (no overlapping text); the new one fades in, sliding only without Reduce Motion.
    private var pageTransition: AnyTransition {
        .asymmetric(
            insertion: reduceMotion ? .opacity : .move(edge: .trailing).combined(with: .opacity),
            removal: .identity
        )
    }

    private func goForward() {
        guard let next = Step(rawValue: step.rawValue + 1) else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { step = next }
    }

    private func goBack() {
        guard let previous = Step(rawValue: step.rawValue - 1) else { return }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { step = previous }
    }

    private func start() {
        isStarting = true
        let example = choice.example(in: model.examples)
        Task {
            await model.completeOnboarding(example: example)
            isStarting = false
        }
    }
}

// MARK: - Progress header

private struct OnboardingProgressHeader: View {
    let step: OnboardingView.Step
    let onBack: () -> Void

    private var index: Int { step.rawValue + 1 }
    private var total: Int { OnboardingView.Step.allCases.count }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack {
                if step != .purpose {
                    Button(action: onBack) {
                        Label(Wording.Onboarding.back, systemImage: "chevron.backward")
                    }
                    .minimumTapTarget()
                    .accessibilityIdentifier("onboarding.back")
                }
                Spacer(minLength: Theme.Spacing.m)
                Text(Wording.Onboarding.step(index, of: total))
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .minimumTapTarget()
            }
            ProgressView(value: Double(index), total: Double(total))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.top, Theme.Spacing.s)
        .padding(.bottom, Theme.Spacing.s)
        .readableContentWidth()
    }
}
