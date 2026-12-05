//  OnboardingStartPage.swift
//  Studienfinder
//
//  Onboarding-Seite 1 „Start“ (Bauplan 4.2, Mockup S1): Markenkopf, Hero `StartLandscape` (beide ab AX ausgeblendet;
//  Hero höchstens 40 % der Höhe), Titel, ein Satz, zwei Chips. „Los geht’s“ merkt sich das eigene Profil, „Erst ein
//  fiktives Beispiel ansehen“ das Beispiel P1; beide führen zu Seite 2.

import SwiftUI

struct OnboardingStartPage: View {
    /// Höhe der ganzen Onboarding-Fläche; deckelt den Hero (Querformat, kleine iPhones).
    let availableHeight: CGFloat
    let showsExampleLink: Bool
    let focusesTitle: Bool
    let onStart: () -> Void
    let onExampleFirst: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        OnboardingPageScaffold {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                // Ab AX-Größen ohne Markenkopf und Hero: „Studienfinder“ bräche im Markenkopf mitten im Wort um, und
                // der Titel soll ohne Scrollen sichtbar sein (11.2).
                if !dynamicTypeSize.isAccessibilitySize {
                    BrandHeader()
                    StartLandscape()
                        .frame(maxWidth: .infinity, maxHeight: heroMaxHeight)
                }

                OnboardingPageDots(page: .start)

                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    OnboardingTitle(Wording.Onboarding.startTitle, focusesOnAppear: focusesTitle)
                    OnboardingLead(Wording.Onboarding.startText)
                }

                FlowLayout(spacing: Theme.Spacing.s) {
                    InfoChip(systemImage: "lock.fill", text: Wording.Onboarding.startChipOnDevice)
                    InfoChip(systemImage: "building.2.fill", text: Wording.Onboarding.startChipCenter)
                }
            }
        } buttons: {
            Button(Wording.Onboarding.startButton, action: onStart)
                .buttonStyle(.primary)
                .accessibilityIdentifier("onboarding.next")
            if showsExampleLink {
                Button(Wording.Onboarding.startExampleFirst, action: onExampleFirst)
                    .buttonStyle(.textLink)
                    .accessibilityIdentifier("onboarding.exampleFirst")
            }
        }
    }

    /// Höchstens 40 % der verfügbaren Höhe (Bauplan 4.2); vor der ersten Messung ohne Deckel.
    private var heroMaxHeight: CGFloat {
        availableHeight > 0 ? availableHeight * 0.4 : .infinity
    }
}
