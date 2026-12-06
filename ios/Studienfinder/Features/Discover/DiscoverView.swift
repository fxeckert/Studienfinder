//  DiscoverView.swift
//  Studienfinder
//
//  Tab „Entdecken“ (Bauplan 6.2). Signatur `DiscoverView(model:)` eingefroren (13.4); RootView setzt den
//  `NavigationStack`, das Ziel `TrialRoute` und `pendingTrialRoute`.
//
//  Aufbau (ScrollView + `LazyVStack`, Seitenrand 16, Abstand 12, ID `results.list`):
//  1. Titel „Studien entdecken“ (groß; mit FIKTIV-Leiste klein, weil iOS 26 darüber keinen großen Titel zeichnet)
//  2. FIKTIV-Leiste bei Beispiel oder DEBUG-Fixture (`exampleProfileMarker`, genau ein `banner.exampleProfile`)
//  3. Pflicht-Banner in voller Form (Regel 6.0, ID `notice.mandatory`), darunter die Katalog-Banner (A9)
//  4. Reihenfolge-Zeile mit (i) (`DiscoverOrdering.current`, ID `discover.orderInfo`); sie gehört zum ersten
//     Abschnittskopf und steht ohne den sonst üblichen Abstand direkt darüber
//  5. eigenes Profil ohne Wohnort: „Wohnort angeben, um Entfernungen zu sehen“ (ID `discover.addPlace`)
//  6. drei Abschnitte mit neutralem Kopf (Symbol + Statusname + Zahl, IDs `results.section.<section>`); Karten mit
//     Organ-Piktogramm, Kurztitel, Kennung, Fuß bzw. Kurzgrund, Ort und Merken. „Wahrscheinlich nicht passend“ zeigt
//     alle Karten (A4), „Anderer Krankheitsbereich“ ist eingeklappt.
//  7. Beispiel: „Eigenes Profil anlegen“ als CTA-Karte am Ende
//  Querformat (kompakte Höhe): Die Navigationsleiste mit dem Titel entfällt (der Tab „Entdecken“ ist in der Tab-Leiste
//  markiert), damit unter FIKTIV-Leiste, Pflicht-Banner und erstem Abschnittskopf eine Karte vollständig über der
//  schwebenden Tab-Leiste steht. Das Pflicht-Banner bleibt in voller Form (6.0).
//  Leerzustände (ID `discover.empty`): keine Grunderkrankung, Auswertung läuft, keine Studien im Datenbestand.
//  Pull-to-Refresh lädt den Katalog neu, sobald ein Katalogserver eingerichtet ist (wie in den Einstellungen).
//  Keine Scores, keine Prozente, keine Ampel, keine Haptik bei Ergebnissen.

import SwiftUI
import StudienfinderCore
import Catalog

struct DiscoverView: View {
    let model: AppModel

    @State private var isOtherAreaExpanded = false
    @State private var infoTopic: DiscoverInfoTopic?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ScaledMetric(relativeTo: .largeTitle) private var companionHeight: CGFloat = 72

    /// Querformat auf dem iPhone.
    private var isCompactHeight: Bool { verticalSizeClass == .compact }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Spacing.m) {
                MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                // Die Katalog-Banner bringen ihren eigenen Seitenrand mit (gedacht für eine angeheftete Leiste).
                CatalogBanners(model: model)
                    .padding(.horizontal, -Theme.Spacing.l)
                content
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.xl)
            .readableContentWidth()
        }
        .accessibilityIdentifier("results.list")
        .background(Palette.page)
        .navigationTitle(DiscoverWording.title)
        // Über der FIKTIV-Leiste zeichnet iOS 26 keinen großen Titel (4.5), deshalb dann der kleine. Ab AX-Größen
        // kürzt iOS den großen Titel („Studien ent…“), der kleine passt.
        // Ohne Grunderkrankung (Leerzustand) ebenfalls klein, wie auf den übrigen Screens dieses Zustands.
        .navigationBarTitleDisplayMode(
            model.showsFictionalMarker || dynamicTypeSize.isAccessibilitySize || !model.hasPrimaryDisease
                ? .inline : .large
        )
        // Querformat: Ohne die Leiste mit dem Titel (rund 70 pt) passt unter Pflicht-Banner und Abschnittskopf eine
        // ganze Karte über die schwebende Tab-Leiste; der Titel bleibt für den Zurück-Knopf der Unterseiten gesetzt.
        .toolbar(isCompactHeight ? .hidden : .automatic, for: .navigationBar)
        .modifier(DiscoverRefreshable(model: model))
        .sheet(item: $infoTopic) { topic in
            DiscoverInfoSheet(topic: topic)
        }
        .exampleProfileMarker(model.showsFictionalMarker)
    }

    // MARK: Content

    @ViewBuilder private var content: some View {
        if !model.hasPrimaryDisease {
            EmptyStateView(
                title: DiscoverWording.noDiseaseTitle,
                text: DiscoverWording.noDiseaseText,
                actionTitle: DiscoverWording.noDiseaseAction
            ) {
                model.selectedTab = .path
                model.openPath(.question("disease.primary"))
            } illustration: {
                EmptyScene(.path)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("discover.empty")
        } else if model.matches.isEmpty {
            if model.isMatching || model.catalog == nil {
                evaluating
            } else {
                EmptyStateView(title: ResultsWording.noTrialsTitle, text: ResultsWording.noTrialsText) {
                    EmptyScene(.discover)
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("discover.empty")
            }
        } else {
            results
        }
    }

    /// Auswertung läuft (kurz nach dem Start oder nach einer Profiländerung).
    private var evaluating: some View {
        VStack(spacing: Theme.Spacing.l) {
            if !dynamicTypeSize.isAccessibilitySize {
                CompassCompanion(size: .large)
                    .frame(width: companionHeight * 54 / 62, height: companionHeight)
            }
            ProgressView()
                .accessibilityHidden(true)
            Text(ResultsWording.matching)
                .font(Typo.body)
                .foregroundStyle(Palette.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Spacing.xxl)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("discover.empty")
    }

    @ViewBuilder private var results: some View {
        let sections = model.sections
        let hasHome = model.profile?.home != nil

        if !model.isExampleProfile, !hasHome {
            orderingLine
            Button {
                model.openPath(.question("home.place"), singleQuestion: true)
            } label: {
                // Symbol der Station „Wohnort“ (Haus mit Ortsmarke) statt „mappin“, das wie ein Strich wirkt.
                ListRowLabel(title: DiscoverWording.addPlace, symbol: .station(.home))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("discover.addPlace")
            header(.possible, count: sections.possible.count)
        } else {
            // Die Reihenfolge-Zeile gehört zum ersten Abschnittskopf: kein Stapelabstand dazwischen, und der Kopf gibt
            // seinen oberen Rand (16, gedacht als Abstand zu Karten davor) zum größten Teil ab. Die Zeile ist wegen des
            // 44-pt-(i) höher als ihr Text; ab AX-Größen füllt der Text sie, dann bleibt ein Teil des Rands.
            VStack(alignment: .leading, spacing: 0) {
                orderingLine
                header(.possible, count: sections.possible.count)
                    .padding(.top, dynamicTypeSize.isAccessibilitySize ? -Theme.Spacing.s : -Theme.Spacing.l)
            }
        }

        // Möglicherweise passend
        if sections.possible.isEmpty {
            emptyPossible(hasUnlikely: !sections.unlikely.isEmpty)
        } else {
            cards(ordered(sections.possible, hasHome: hasHome))
        }

        // Wahrscheinlich nicht passend: alle Karten sichtbar, mit Grund (A4)
        header(.unlikely, count: sections.unlikely.count)
        if sections.unlikely.isEmpty {
            sectionNote(DiscoverWording.emptySection)
        } else {
            cards(ordered(sections.unlikely, hasHome: hasHome))
        }

        // Anderer Krankheitsbereich: nur mit Studien, eingeklappt
        if !sections.otherArea.isEmpty {
            header(.otherArea, count: sections.otherArea.count, collapsible: true)
            if isOtherAreaExpanded {
                cards(ordered(sections.otherArea, hasHome: hasHome))
            }
        }

        if model.isExampleProfile {
            StartOwnProfileButton(model: model, style: .ctaCard)
                .padding(.top, Theme.Spacing.l)
        }
    }

    /// „Nach Entfernung sortiert“ + (i) mit der Erklärung.
    private var orderingLine: some View {
        HStack(spacing: Theme.Spacing.xs) {
            Text(DiscoverOrdering.current.line)
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                infoTopic = .ordering
            } label: {
                Image(systemName: "info.circle")
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.accent)
                    .frame(width: Theme.MinHeight.tap, height: Theme.MinHeight.tap)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(DiscoverWording.orderingInfoButton)
            .accessibilityIdentifier("discover.orderInfo")
            Spacer(minLength: 0)
        }
    }

    private func header(_ section: ResultSection, count: Int, collapsible: Bool = false) -> some View {
        SectionHeader(
            section: section,
            count: count,
            style: collapsible ? .disclosure(isExpanded: $isOtherAreaExpanded) : .plain,
            onInfo: { infoTopic = .section(section) }
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("results.section.\(section.discoverIdentifier)")
    }

    private func emptyPossible(hasUnlikely: Bool) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            sectionNote(DiscoverWording.emptyPossibleText(hasUnlikely: hasUnlikely))
            Button(DiscoverWording.showAnswers) {
                model.selectedTab = .path
            }
            .buttonStyle(.textLink)
            .accessibilityIdentifier("discover.showAnswers")
        }
    }

    private func sectionNote(_ text: String) -> some View {
        Text(text)
            .font(Typo.secondary)
            .foregroundStyle(Palette.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func cards(_ matches: [TrialMatch]) -> some View {
        ForEach(matches) { match in
            TrialCardLink(
                model: model,
                card: TrialCardModel(trial: model.trial(for: match.nctId), match: match),
                linkIdentifier: "results.row",
                containerIdentifier: "trialCard.\(match.nctId)"
            )
        }
    }

    private func ordered(_ matches: [TrialMatch], hasHome: Bool) -> [TrialMatch] {
        DiscoverOrdering.current.ordered(matches, hasHome: hasHome) { match in
            model.trial(for: match.nctId).map { TrialDisplay.title($0).text } ?? match.title
        }
    }
}

/// Pull-to-Refresh nur, wenn ein Katalogserver eingerichtet ist (sonst gäbe es nichts zu laden).
private struct DiscoverRefreshable: ViewModifier {
    let model: AppModel

    func body(content: Content) -> some View {
        if model.canRefreshCatalog {
            content.refreshable { await model.refreshCatalog() }
        } else {
            content
        }
    }
}
