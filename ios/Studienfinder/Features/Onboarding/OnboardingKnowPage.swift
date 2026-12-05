//  OnboardingKnowPage.swift
//  Studienfinder
//
//  Onboarding-Seite 2 „Gut zu wissen“ (Bauplan 4.2): `ConversationScene` (höchstens 160 hoch, ab AX ausgeblendet),
//  Titel, ein Satz und drei Pflichtzeilen, die ohne Tippen sichtbar sind: kein Medizinprodukt mit 112, Herkunft mit
//  Datenstand, KI-Aufbereitung mit „rund 2 %“ und dem Statusnamen „Wahrscheinlich nicht passend“ (Spec §1, §5 Nr. 1).
//  „Mehr erfahren“ klappt die Volltexte auf.

import SwiftUI
import StudienfinderCore

struct OnboardingKnowPage: View {
    let dataAsOf: CalendarDate?
    let focusesTitle: Bool
    let onBack: () -> Void
    let onNext: () -> Void

    @State private var isMoreExpanded = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var iconSize: CGFloat = 28

    var body: some View {
        OnboardingPageScaffold {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                OnboardingBackRow(onBack: onBack)

                if !dynamicTypeSize.isAccessibilitySize {
                    ConversationScene()
                        .frame(maxWidth: .infinity, maxHeight: 160)
                }

                OnboardingPageDots(page: .know)

                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    OnboardingTitle(Wording.Onboarding.knowTitle, focusesOnAppear: focusesTitle)
                    OnboardingLead(Wording.Onboarding.knowText)
                }

                VStack(alignment: .leading, spacing: Theme.Spacing.s14) {
                    row(systemImage: "cross.case", text: Wording.Onboarding.knowNoMedicalDevice)
                    row(systemImage: "doc.text.magnifyingglass", text: Wording.Onboarding.knowSource(dataAsOf))
                    row(systemImage: "exclamationmark.bubble", text: Wording.Onboarding.knowAI)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .sfCard(padding: Theme.Spacing.s14)

                moreDisclosure
            }
        } buttons: {
            Button(Wording.Onboarding.next, action: onNext)
                .buttonStyle(.primary)
                .accessibilityIdentifier("onboarding.next")
        }
    }

    /// Icon 28 + `Typo.secondary` (Bauplan 4.2).
    private func row(systemImage: String, text: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Image(systemName: systemImage)
                .font(.system(size: min(iconSize, 44) * 0.68, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .frame(width: min(iconSize, 44), height: min(iconSize, 44))
                .accessibilityHidden(true)
            Text(text)
                .font(Typo.secondary)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    /// „Mehr erfahren“ mit den Volltexten von Herkunft, Datenstand, KI, Sichtbarkeit und Arzt (Wording.swift).
    @ViewBuilder private var moreDisclosure: some View {
        Button {
            withAnimation(Motion.standard(reduceMotion)) { isMoreExpanded.toggle() }
        } label: {
            HStack(spacing: Theme.Spacing.s6) {
                Text(Wording.Onboarding.knowMore)
                Image(systemName: "chevron.down")
                    .font(Typo.badge)
                    .rotationEffect(.degrees(isMoreExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.textLink)
        .accessibilityValue(isMoreExpanded ? Wording.Components.expanded : Wording.Components.collapsed)
        .accessibilityIdentifier("onboarding.more")

        if isMoreExpanded {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                ForEach(moreTexts, id: \.self) { text in
                    Text(text)
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .sfCard(padding: Theme.Spacing.s14)
            .transition(.opacity)
            .accessibilityIdentifier("onboarding.moreText")
        }
    }

    private var moreTexts: [String] {
        [
            Wording.Onboarding.limitsSource,
            Wording.Onboarding.limitsDataAsOf(dataAsOf),
            Wording.Onboarding.limitsAI,
            Wording.Onboarding.limitsVisible,
            Wording.Onboarding.doctorNote,
        ]
    }
}
