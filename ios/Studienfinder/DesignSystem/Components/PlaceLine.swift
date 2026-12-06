//  PlaceLine.swift
//  Studienfinder
//
//  Ortszeile einer Studie (Bauplan 2.4): gefüllte Ortsmarke (`PlacePin`, Tropfen aus `housePin`; nicht
//  `location.fill`, das GPS suggeriert) + Text.
//  Mit Aktion ein Button mit mindestens 44 pt Höhe. `text(trial:match:)` ist die einzige Ortslogik für Karte und
//  Studie (P3, P4; eingefroren). `compact`: kleinere Schrift (`Typo.metaCompact`) für den Kopf der Studie.
//  Passt „Ort · Entfernung“ nicht in eine Zeile, stehen Ort und Entfernung untereinander und ohne Trennpunkt – sonst
//  hinge der Punkt am Zeilenende („Frankfurt am Main ·“ / „ca. 152 km“). VoiceOver liest „Ort, Entfernung“.

import SwiftUI
import StudienfinderCore

struct PlaceLine: View {
    let text: String
    let compact: Bool
    let action: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Trenner zwischen Ort und Entfernung in `text(trial:match:)` (`Wording.Components.nearestSite`).
    static let separator = " · "

    init(text: String, compact: Bool = false, action: (() -> Void)? = nil) {
        self.text = text
        self.compact = compact
        self.action = action
    }

    private var font: Font { compact && !dynamicTypeSize.isAccessibilitySize ? Typo.metaCompact : Typo.meta }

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
            PlacePin(.place)
            placeText
                .font(font)
                .foregroundStyle(Palette.inkSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text.replacingOccurrences(of: Self.separator, with: ", "))
    }

    /// Eine Zeile „Ort · Entfernung“; passt sie nicht, Ort und Entfernung untereinander (ohne Trennpunkt).
    @ViewBuilder private var placeText: some View {
        let parts = text.components(separatedBy: Self.separator)
        if parts.count == 2 {
            // Ohne `lineLimit`: ViewThatFits wählt die Zeile nur, wenn sie in ihrer idealen (einzeiligen) Breite passt.
            // Eine Zeilengrenze meldete das Audit als „Text clipped“ bei großer Schrift.
            ViewThatFits(in: .horizontal) {
                Text(text)
                VStack(alignment: .leading, spacing: 0) {
                    Text(parts[0])
                        .fixedSize(horizontal: false, vertical: true)
                    Text(parts[1])
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        }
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
