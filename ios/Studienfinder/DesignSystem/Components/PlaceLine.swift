//  PlaceLine.swift
//  Studienfinder
//
//  Ortszeile einer Studie (Bauplan 2.4): Stecknadel (`mappin`, nicht `location.fill`, das GPS suggeriert) + Text.
//  Mit Aktion ein Button mit mindestens 44 pt Höhe. `text(trial:match:)` ist die einzige Ortslogik für Karte und
//  Studie (P3, P4; eingefroren).

import SwiftUI
import StudienfinderCore

struct PlaceLine: View {
    let text: String
    let action: (() -> Void)?

    @ScaledMetric(relativeTo: .subheadline) private var pinSize: CGFloat = 12

    init(text: String, action: (() -> Void)? = nil) {
        self.text = text
        self.action = action
    }

    var body: some View {
        if let action {
            Button(action: action) {
                label
                    .frame(minHeight: Theme.MinHeight.tap)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            label
        }
    }

    private var label: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
            Image(systemName: "mappin")
                .font(.system(size: pinSize, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .accessibilityHidden(true)
            Text(text)
                .font(Typo.meta)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

extension PlaceLine {
    /// „Stuttgart · ca. 288 km“ (nächstes rekrutierendes Zentrum, Luftlinie); ohne Entfernung „3 Zentren in
    /// Deutschland“ bzw. „1 Zentrum in Deutschland“; ohne rekrutierendes Zentrum „Kein rekrutierendes Zentrum in
    /// Deutschland“. Ohne Auswertung (`match == nil`) zählt nur der Katalogeintrag.
    static func text(trial: TrialEntry?, match: TrialMatch?) -> String {
        if let site = match?.nearestSite {
            let distance = ResultsFormat.distance(km: site.km)
            guard let city = ResultsFormat.nonEmpty(site.city) else { return distance }
            return Wording.Components.nearestSite(city: city, distance: distance)
        }
        let recruiting = trial?.sitesDe.filter(RuleCodes.isRecruiting).count ?? 0
        return recruiting == 0 ? Wording.Components.noRecruitingSite : Wording.Components.recruitingSites(recruiting)
    }
}
