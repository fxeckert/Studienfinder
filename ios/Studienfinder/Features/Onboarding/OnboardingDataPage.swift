//  OnboardingDataPage.swift
//  Studienfinder
//
//  Onboarding-Seite 3 „Ihre Daten“ (Bauplan 4.2): verschlüsselt auf diesem iPhone, kein Konto, keine Werbung, keine
//  Nutzungsanalyse; kein automatisches Backup mit Verweis auf „Profil exportieren“. Darunter „So beginnen Sie“ mit
//  Auswahlkarten (`AnswerCard`, Einzelauswahl): eigenes Profil oder je fiktivem Beispiel eine Karte mit „FIKTIV“.
//  „Ich habe verstanden“ bestätigt; „Sicherung wiederherstellen“ startet den Import wie bisher.

import SwiftUI

struct OnboardingDataPage: View {
    let examples: [ExampleProfile]
    @Binding var choice: OnboardingChoice
    let isStarting: Bool
    let focusesTitle: Bool
    let onBack: () -> Void
    let onConfirm: () -> Void
    let onRestore: () -> Void

    /// Platz über einer Beispielkarte für die „FIKTIV“-Marke, die auf ihrer oberen Kante sitzt.
    @ScaledMetric(relativeTo: .caption) private var badgeClearance: CGFloat = 10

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

                    ForEach(examples) { example in
                        AnswerCard(
                            title: Wording.Onboarding.exampleOptionTitle(example.title),
                            subtitle: Wording.Onboarding.exampleOptionDetail,
                            pictogram: .personNeutral,
                            isSelected: choice == .example(id: example.id)
                        ) {
                            choice = .example(id: example.id)
                        }
                        .accessibilityIdentifier("onboarding.example.\(example.id)")
                        .overlay(alignment: .topLeading) { fictionalBadge }
                        .padding(.top, badgeClearance)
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

            Button(Wording.Onboarding.restoreBackup, action: onRestore)
                .buttonStyle(.textLink)
                .accessibilityIdentifier("onboarding.restore")
        }
    }

    /// „FIKTIV“ auf der oberen Kante der Beispielkarte. Für VoiceOver ausgeblendet: Das Label der Karte sagt schon
    /// „Erfundene Person – keine echten Patientendaten“. Fängt keine Tipps ab.
    private var fictionalBadge: some View {
        FictionalBadge()
            .background(RoundedRectangle(cornerRadius: Theme.Radius.fictional).fill(Palette.card))
            .alignmentGuide(.top) { $0[VerticalAlignment.center] }
            .padding(.leading, Theme.Spacing.l)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}
