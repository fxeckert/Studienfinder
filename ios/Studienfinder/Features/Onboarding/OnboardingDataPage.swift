//  OnboardingDataPage.swift
//  Studienfinder
//
//  Onboarding-Seite 3 „Ihre Daten“ (Bauplan 4.2): verschlüsselt auf diesem iPhone, kein Konto, keine Werbung, keine
//  Nutzungsanalyse; kein automatisches Backup mit Verweis auf „Profil exportieren“. Darunter „So beginnen Sie“ mit
//  Auswahlkarten (`AnswerCard`, Einzelauswahl): eigenes Profil oder je fiktivem Beispiel eine Karte mit der Marke
//  „FIKTIV“ (`AnswerCard.Marker.fictional`) und dem Organ-Piktogramm zum Thema des Beispiels (dekorativ, wie auf den
//  Studienkarten). „Ich habe verstanden“ bestätigt; „Sicherung wiederherstellen“ startet den Import wie bisher.

import SwiftUI
import Catalog
import StudienfinderCore

struct OnboardingDataPage: View {
    let examples: [ExampleProfile]
    @Binding var choice: OnboardingChoice
    let isStarting: Bool
    let focusesTitle: Bool
    let onBack: () -> Void
    let onConfirm: () -> Void
    let onRestore: () -> Void

    var body: some View {
        OnboardingPageScaffold {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                OnboardingBackRow(onBack: onBack)

                OnboardingPageDots(page: .data)

                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    OnboardingTitle(Wording.Onboarding.dataTitle, focusesOnAppear: focusesTitle)
                    OnboardingLead(Wording.Onboarding.dataText)
                    Text(Wording.Onboarding.dataBackup)
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Text(Wording.Onboarding.beginTitle)
                    .font(Typo.answerTitle)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, Theme.Spacing.s)
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: Theme.Spacing.m) {
                    AnswerCard(
                        title: Wording.Onboarding.ownOptionTitle,
                        subtitle: Wording.Onboarding.ownOptionDetail,
                        pictogram: .housePin,
                        isSelected: choice == .ownProfile
                    ) {
                        choice = .ownProfile
                    }
                    .accessibilityIdentifier("onboarding.option.own")

                    // Die Marke „FIKTIV“ ist für VoiceOver ausgeblendet; die Unterzeile sagt „Erfundene Person – keine
                    // echten Patientendaten“.
                    ForEach(examples) { example in
                        AnswerCard(
                            title: Wording.Onboarding.exampleOptionTitle(example.title),
                            subtitle: Wording.Onboarding.exampleOptionDetail,
                            pictogram: Self.pictogram(for: example),
                            isSelected: choice == .example(id: example.id),
                            marker: .fictional
                        ) {
                            choice = .example(id: example.id)
                        }
                        .accessibilityIdentifier("onboarding.example.\(example.id)")
                    }
                }
                .gentleFeedback(.selection, trigger: choice)
            }
        } buttons: {
            Button(action: onConfirm) {
                if isStarting {
                    ProgressView()
                } else {
                    Text(Wording.Onboarding.confirm)
                }
            }
            .buttonStyle(.primary)
            .disabled(isStarting || !choice.isAvailable(in: examples))
            .accessibilityLabel(Wording.Onboarding.confirm)
            .accessibilityHint(Wording.Onboarding.confirmSummary)
            .accessibilityIdentifier("onboarding.confirm")

            // Hochkant ab AX5 steht die Zweitaktion am Ende des Inhalts; die feste Leiste deckt sonst fast die halbe
            // Seite ab (Bauplan 11.2, `actionBarSecondary()`).
            Button(Wording.Onboarding.restoreBackup, action: onRestore)
                .buttonStyle(.textLink)
                .accessibilityIdentifier("onboarding.restore")
                .actionBarSecondary()
        }
    }

    /// Piktogramm zum Thema eines Beispiels: Bereich der Grunderkrankung (erster ICD-10-GM-Code, `TrialTopic.forICD`,
    /// dieselbe Zuordnung wie die Studienkarten) → Organ-Glyphe aus D6 in der Antwortkarten-Größe. P1 Lungenkrebs →
    /// `lungs` (D6 `lunge`), P2 Brustkrebs → `breast` (D6 `brust`, neu gezeichnet in K-ds-10), P3 ALS → `brain` (Kopf;
    /// `AnswerCard` zeigt nur `AnswerPictogram`, D6 `kopfNerven` gibt es dort nicht). Ohne passenden Bereich `search`.
    static func pictogram(for example: ExampleProfile) -> AnswerPictogram.Kind {
        let topic = example.profile.conditions
            .first { $0.primary == true && $0.verification != "refuted" }?
            .codes.lazy
            .filter { $0.system == "ICD-10-GM" }
            .compactMap { TrialTopic.forICD($0.code) }
            .first
        switch topic {
        case .lunge: return .lungs
        case .brust: return .breast
        case .kopfNerven: return .brain
        default: return .search
        }
    }
}
