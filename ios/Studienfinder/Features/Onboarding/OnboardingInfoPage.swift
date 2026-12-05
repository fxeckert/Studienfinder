//  OnboardingInfoPage.swift
//  Studienfinder
//
//  Layout of one onboarding information page: symbol, title, lead text, bullet points with symbols,
//  an optional highlighted box and a closing note. Scales with Dynamic Type; no fixed sizes.

import SwiftUI

struct OnboardingInfoPage: View {
    struct Point: Identifiable {
        let systemImage: String
        let text: String

        var id: String { text }
    }

    struct Callout {
        let title: String
        let text: String
    }

    let systemImage: String
    let title: String
    let lead: String?
    let points: [Point]
    let callout: Callout?
    let note: String?

    @ScaledMetric(relativeTo: .largeTitle) private var heroSize: CGFloat = 44
    @ScaledMetric(relativeTo: .body) private var pointIconWidth: CGFloat = 28

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            Image(systemName: systemImage)
                .font(.system(size: heroSize, weight: .regular))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)

            Text(title)
                .font(.largeTitle.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let lead {
                Text(lead)
                    .font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !points.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    ForEach(points) { point in
                        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
                            Image(systemName: point.systemImage)
                                .foregroundStyle(.tint)
                                .frame(width: pointIconWidth)
                                .accessibilityHidden(true)
                            Text(point.text)
                                .font(.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }

            if let callout {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                    Text(callout.title)
                        .font(.headline)
                    Text(callout.text)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .cardStyle()
                .accessibilityElement(children: .combine)
            }

            if let note {
                Text(note)
                    .font(.callout)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
