//  OnboardingView.swift
//  Studienfinder
//
//  Onboarding in drei Seiten (Bauplan 4.2, A12): „Start“, „Gut zu wissen“, „Ihre Daten“. Gewechselt wird nur über
//  die Knöpfe, nicht durch Wischen, damit sich die Pflichtinhalte von Seite 2 und 3 nicht überspringen lassen.
//  Beide Wege von Seite 1 („Los geht’s“ und „Erst ein fiktives Beispiel ansehen“) führen über Seite 2 und 3; die Wahl
//  von Seite 1 ist auf Seite 3 vorausgewählt. „Ich habe verstanden“ ruft `model.completeOnboarding(example:)` auf:
//  eigenes Profil → „Mein Weg“, Beispiel → „Entdecken“ (AppModel).
//
//  DEBUG-Screenshots: `-uiTestingOnboardingPage <1|2|3>` wählt die Startseite (`LaunchArgument.onboardingPage`).
//
//  UI-Test-IDs: `onboarding.next` („Los geht’s“, „Weiter“), `onboarding.exampleFirst`, `onboarding.back`,
//  `onboarding.more`, `onboarding.option.own`, `onboarding.example.<Profil-ID>` (z. B. `onboarding.example.P1-nsclc-egfr`),
//  `onboarding.confirm`, `onboarding.restore`.

import SwiftUI

/// What the user wants to start with.
enum OnboardingChoice: Hashable {
    case ownProfile
    case example(id: String)

    /// The selected example, or nil for the own profile.
    func example(in examples: [ExampleProfile]) -> ExampleProfile? {
        guard case .example(let id) = self else { return nil }
        return examples.first { $0.id == id }
    }

    /// False if an example is selected that is not available (defensive; examples ship with the app).
    func isAvailable(in examples: [ExampleProfile]) -> Bool {
        switch self {
        case .ownProfile: true
        case .example: example(in: examples) != nil
        }
    }
}

struct OnboardingView: View {
    let model: AppModel

    /// Die drei Seiten; `rawValue` ist die Seitennummer wie im Launch-Argument.
    enum Page: Int, CaseIterable, Hashable {
        case start = 1
        case know
        case data

        /// 0-basierte Stelle für `PageDots`.
        var index: Int { rawValue - 1 }
    }

    /// Das fiktive Beispiel P1, vorausgewählt nach „Erst ein fiktives Beispiel ansehen“ (Bauplan 4.2).
    static let firstExampleID = "P1-nsclc-egfr"

    @State private var page: Page
    @State private var choice: OnboardingChoice = .ownProfile
    @State private var isMovingForward = true
    /// Erst nach einem Seitenwechsel springt der VoiceOver-Fokus auf den Titel der neuen Seite.
    @State private var hasNavigated = false
    @State private var isStarting = false
    @State private var isImportPresented = false
    @State private var availableHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: AppModel) {
        self.model = model
        _page = State(initialValue: LaunchArgument.onboardingPage.flatMap(Page.init(rawValue:)) ?? .start)
    }

    var body: some View {
        ZStack {
            currentPage
                .id(page)
                .transition(pageTransition)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { availableHeight = $0 }
        .background(OnboardingBackground())
        .profileImport(isPresented: $isImportPresented, model: model)
    }

    // MARK: Pages

    @ViewBuilder private var currentPage: some View {
        switch page {
        case .start:
            OnboardingStartPage(
                availableHeight: availableHeight,
                showsExampleLink: exampleFirstID != nil,
                focusesTitle: hasNavigated,
                onStart: {
                    choice = .ownProfile
                    go(to: .know)
                },
                onExampleFirst: {
                    if let id = exampleFirstID { choice = .example(id: id) }
                    go(to: .know)
                }
            )
        case .know:
            OnboardingKnowPage(
                dataAsOf: model.dataAsOf,
                focusesTitle: hasNavigated,
                onBack: { go(to: .start) },
                onNext: { go(to: .data) }
            )
        case .data:
            OnboardingDataPage(
                examples: model.examples,
                choice: $choice,
                isStarting: isStarting,
                focusesTitle: hasNavigated,
                onBack: { go(to: .know) },
                onConfirm: start,
                onRestore: { isImportPresented = true }
            )
        }
    }

    /// P1, sonst das erste mitgelieferte Beispiel; nil ohne Beispiele.
    private var exampleFirstID: String? {
        (model.examples.first { $0.id == Self.firstExampleID } ?? model.examples.first)?.id
    }

    // MARK: Actions

    /// Die alte Seite verschwindet sofort (kein überlappender Text); die neue blendet ein und gleitet nur ohne
    /// „Bewegung reduzieren“ aus der Richtung des Wechsels herein.
    private var pageTransition: AnyTransition {
        let insertion: AnyTransition = reduceMotion
            ? .opacity
            : .move(edge: isMovingForward ? .trailing : .leading).combined(with: .opacity)
        return .asymmetric(insertion: insertion, removal: .identity)
    }

    private func go(to next: Page) {
        isMovingForward = next.rawValue > page.rawValue
        hasNavigated = true
        withAnimation(Motion.standard(reduceMotion)) { page = next }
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
