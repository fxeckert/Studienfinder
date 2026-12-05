//  DiscoverInfoSheet.swift
//  Studienfinder
//
//  Erklärungen hinter den (i)-Knöpfen auf „Entdecken“ (Bauplan 6.2): Reihenfolge und die drei Abschnitte.
//  Halbe Höhe (`.medium`), bei großer Schrift auf volle Höhe ziehbar; der Text scrollt. Keine Profil- oder
//  Studiendaten, deshalb ohne FIKTIV-Leiste.

import SwiftUI

/// Thema eines Info-Sheets.
enum DiscoverInfoTopic: Identifiable, Hashable {
    case ordering
    case section(ResultSection)

    var id: String {
        switch self {
        case .ordering: "ordering"
        case .section(let section): "section.\(section.discoverIdentifier)"
        }
    }

    var title: String {
        switch self {
        case .ordering: DiscoverWording.orderingInfoTitle
        case .section(let section): section.title
        }
    }

    var text: String {
        switch self {
        case .ordering: DiscoverOrdering.current.info
        case .section(let section): section.explanation
        }
    }
}

struct DiscoverInfoSheet: View {
    let topic: DiscoverInfoTopic

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(topic.text)
                    .font(Typo.body)
                    .lineSpacing(Typo.bodyLineSpacing)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Theme.Spacing.l)
                    .readableContentWidth()
            }
            .background(Palette.page)
            .navigationTitle(topic.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(DiscoverWording.done) { dismiss() }
                        .accessibilityIdentifier("discover.infoSheet.done")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("discover.infoSheet")
    }
}

extension ResultSection {
    /// Stabile ID-Bestandteile der Abschnitte (`results.section.possible|unlikely|otherArea`).
    var discoverIdentifier: String {
        switch self {
        case .possible: "possible"
        case .unlikely: "unlikely"
        case .otherArea: "otherArea"
        }
    }
}
