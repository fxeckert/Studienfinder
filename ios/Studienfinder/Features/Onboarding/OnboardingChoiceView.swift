//  OnboardingChoiceView.swift
//  Studienfinder
//
//  Last onboarding page: own profile or one of the three FICTIONAL example profiles; optional restore of a
//  backup. The start button ("Ich habe verstanden") lives in the bottom bar of OnboardingView.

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

struct OnboardingChoiceView: View {
    let examples: [ExampleProfile]
    @Binding var choice: OnboardingChoice
    let onRestore: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            Text(Wording.Onboarding.choiceTitle)
                .font(.largeTitle.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            // What "Ich habe verstanden" (bottom bar) confirms.
            Label {
                Text(Wording.Onboarding.confirmSummary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "building.2")
                    .foregroundStyle(.tint)
                    .accessibilityHidden(true)
            }
            .font(.callout)
            .cardStyle()

            ChoiceRow(
                title: Wording.Onboarding.ownProfile,
                detail: Wording.Onboarding.ownProfileDetail,
                systemImage: "person.crop.circle.badge.plus",
                badge: nil,
                isSelected: choice == .ownProfile
            ) {
                choice = .ownProfile
            }
            .accessibilityIdentifier("onboarding.option.own")

            if !examples.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(Wording.Onboarding.exampleProfile)
                            .font(.title3.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                        Text(Wording.Onboarding.exampleProfileDetail)
                            .font(.subheadline)
                            .foregroundStyle(Theme.Colors.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    ForEach(examples) { example in
                        ChoiceRow(
                            title: example.title,
                            detail: example.summary,
                            systemImage: example.systemImage,
                            badge: Wording.Onboarding.fictionalMarker,
                            isSelected: choice == .example(id: example.id)
                        ) {
                            choice = .example(id: example.id)
                        }
                        .accessibilityIdentifier("onboarding.example.\(example.id)")
                    }
                }
            }

            Button(action: onRestore) {
                Label(Wording.Onboarding.restoreBackup, systemImage: "arrow.down.doc")
            }
            .minimumTapTarget()
            .accessibilityIdentifier("onboarding.restore")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Selectable card with a radio symbol (selection is shown by symbol, outline and the VoiceOver trait).
private struct ChoiceRow: View {
    let title: String
    let detail: String
    let systemImage: String
    let badge: String?
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.Colors.secondaryText))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Label {
                        Text(title)
                            .font(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: systemImage)
                            .accessibilityHidden(true)
                    }
                    // At accessibility sizes the decorative symbol would squeeze the title into single words.
                    .labelStyle(ChoiceTitleLabelStyle(showsIcon: !dynamicTypeSize.isAccessibilitySize))
                    if let badge {
                        Text(badge)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, Theme.Spacing.s)
                            .padding(.vertical, Theme.Spacing.xxs)
                            .background(Theme.Colors.info.opacity(0.18), in: Capsule())
                    }
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(.primary)
            .multilineTextAlignment(.leading)
            .cardStyle()
            .overlay {
                RoundedRectangle(cornerRadius: Theme.cornerRadius)
                    .strokeBorder(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), lineWidth: 2)
            }
            .contentShape(RoundedRectangle(cornerRadius: Theme.cornerRadius))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Title with or without its decorative symbol.
private struct ChoiceTitleLabelStyle: LabelStyle {
    let showsIcon: Bool

    @ViewBuilder
    func makeBody(configuration: Configuration) -> some View {
        if showsIcon {
            Label(configuration)
        } else {
            configuration.title
        }
    }
}
