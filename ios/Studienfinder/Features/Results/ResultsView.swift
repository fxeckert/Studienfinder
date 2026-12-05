import StudienfinderCore
import SwiftUI

/// Ergebnisliste in drei Abschnitten (Spezifikation 5.3).
///
/// RootView bettet die Ansicht in den `NavigationStack` des Tabs ein, registriert das Ziel für `TrialRoute` und zeigt
/// Beispielprofil-Hinweis und Katalog-Banner darüber; diese Ansicht wiederholt sie deshalb nicht.
struct ResultsView: View {
    let model: AppModel
    @State private var isOtherAreaExpanded = false

    var body: some View {
        content
            .navigationTitle(ResultsWording.title)
    }

    @ViewBuilder private var content: some View {
        if !hasProfile {
            ContentUnavailableView {
                Label(ResultsWording.noProfileTitle, systemImage: "person.crop.circle.badge.plus")
            } description: {
                Text(ResultsWording.noProfileText)
            } actions: {
                Button(ResultsWording.noProfileAction) { model.openProfile() }
                    .buttonStyle(.borderedProminent)
                    .minimumTapTarget()
            }
        } else if model.matches.isEmpty {
            if model.isMatching || model.catalog == nil {
                ProgressView(ResultsWording.matching)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView {
                    Label(ResultsWording.noTrialsTitle, systemImage: "tray")
                } description: {
                    Text(ResultsWording.noTrialsText)
                }
            }
        } else {
            list
        }
    }

    /// Ohne Diagnose (verneinte Pflichtfragen zählen nicht) gäbe es nur eine ungefilterte Liste ohne Aussage.
    private var hasProfile: Bool {
        model.profile?.conditions.contains { $0.verification != "refuted" } ?? false
    }

    private var list: some View {
        let sections = model.sections
        return List {
            Section {
                DisclaimerFooter(dataAsOf: model.dataAsOf, showsErrorHint: false)
                if model.profile?.home == nil {
                    Label(ResultsWording.choosePlaceHint, systemImage: "mappin.slash")
                        .font(.footnote)
                }
            }

            Section {
                rows(sections.possible, emptyText: ResultsWording.emptyPossible(hasUnlikely: !sections.unlikely.isEmpty))
            } header: {
                sectionHeader(.possible, count: sections.possible.count)
            } footer: {
                Text(ResultSection.possible.explanation)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            Section {
                rows(sections.unlikely, emptyText: ResultsWording.emptySection)
            } header: {
                sectionHeader(.unlikely, count: sections.unlikely.count)
            } footer: {
                Text(ResultSection.unlikely.explanation)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }

            if !sections.otherArea.isEmpty {
                Section {
                    DisclosureGroup(isExpanded: $isOtherAreaExpanded) {
                        rows(sections.otherArea, emptyText: ResultsWording.emptySection)
                    } label: {
                        sectionHeader(.otherArea, count: sections.otherArea.count)
                            .minimumTapTarget()
                    }
                } footer: {
                    Text(ResultSection.otherArea.explanation)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            }
        }
        .listStyle(.insetGrouped)
        .accessibilityIdentifier("results.list")
    }

    @ViewBuilder
    private func rows(_ matches: [TrialMatch], emptyText: String) -> some View {
        if matches.isEmpty {
            Text(emptyText)
                .font(.subheadline)
        } else {
            ForEach(matches) { match in
                NavigationLink(value: TrialRoute(nctId: match.nctId)) {
                    TrialResultRow(match: match, recruitingSiteCount: recruitingSiteCount(match.nctId))
                }
                .accessibilityIdentifier("results.row")
            }
        }
    }

    private func recruitingSiteCount(_ nctId: String) -> Int? {
        model.trial(for: nctId).map { $0.sitesDe.filter(RuleCodes.isRecruiting).count }
    }

    /// Abschnittstitel mit Symbol, Text und Zahl (VoiceOver: Überschrift).
    private func sectionHeader(_ section: ResultSection, count: Int) -> some View {
        Label {
            Text("\(section.title) (\(count))")
                .font(.headline)
                .foregroundStyle(Color.primary)
        } icon: {
            Image(systemName: section.systemImage)
                .foregroundStyle(section.color)
        }
        .textCase(nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(section.title), \(count == 1 ? "1 Studie" : "\(count) Studien")")
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("results.section.\(Self.identifier(section))")
    }

    /// Stable UI-test identifier per section.
    private static func identifier(_ section: ResultSection) -> String {
        switch section {
        case .possible: "possible"
        case .unlikely: "unlikely"
        case .otherArea: "otherArea"
        }
    }
}

/// Eine Zeile der Ergebnisliste: Titel (Originalsprache), Status, Grund, Kriterienzähler, nächstes Zentrum, NCT-Nummer.
struct TrialResultRow: View {
    let match: TrialMatch
    /// Zahl der rekrutierenden deutschen Zentren (Anzeige, solange kein Wohnort gewählt ist).
    let recruitingSiteCount: Int?

    var body: some View {
        let summary = TrialMatchSummary(match)
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(registryEnglish: match.title)
                .font(.headline)
            StatusBadge(section: summary.section)
            if summary.section == .unlikely, let reason = summary.reason {
                Text(reason)
                    .font(.subheadline)
            }
            Text(summary.countsText)
                .font(.subheadline)
            siteLine
            Text(match.nctId)
                .font(.footnote.monospaced())
                .foregroundStyle(Theme.Colors.secondaryText)
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var siteLine: some View {
        if let site = match.nearestSite {
            Label(Self.nearestSiteText(site), systemImage: "mappin.and.ellipse")
                .font(.subheadline)
        } else if let recruitingSiteCount {
            Label(
                recruitingSiteCount == 1
                    ? "1 rekrutierendes Zentrum in Deutschland"
                    : "\(recruitingSiteCount) rekrutierende Zentren in Deutschland",
                systemImage: "building.2"
            )
            .font(.subheadline)
        }
    }

    /// „Nächstes Zentrum: Uniklinik Köln, Köln – ca. 3 km“
    static func nearestSiteText(_ site: NearestSite) -> String {
        let place = [ResultsFormat.nonEmpty(site.facility), ResultsFormat.nonEmpty(site.city)]
            .compactMap(\.self)
            .joined(separator: ", ")
        let distance = ResultsFormat.distance(km: site.km)
        return place.isEmpty ? "Nächstes Zentrum: \(distance)" : "Nächstes Zentrum: \(place) – \(distance)"
    }
}
