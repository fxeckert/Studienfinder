import Catalog
import StudienfinderCore
import SwiftUI

/// Studie (Bauplan 6.4): Kopfszene, deutscher Kurztitel (KI-markiert), Einzeiler, Kennungszeile mit „Originaltext“,
/// Status und Ort, Pflicht-Banner, Grund (bei „Wahrscheinlich nicht passend“ und „Anderer Krankheitsbereich“),
/// Kacheln, „Können Sie beantworten“, „Klärt das Studienzentrum“, Teilgruppe und „Mehr erfahren“. Untere Leiste:
/// eigenes Profil „Fürs Arztgespräch merken“ und „Kontakt aufnehmen“; Beispiel nur „Eigenes Profil anlegen“ (Merken
/// dann über das Lesezeichen in der Werkzeugleiste, kein Kontakt-Einstieg).
///
/// Kompakter Kopf, damit Kacheln und „Können Sie beantworten“ auf dem ersten Bildschirm stehen (Mockup B-5, Korrektur
/// K17): Kopfszene höchstens 56 hoch, Titel im Token „Studientitel“ (`Typo.trialTitle`), Kennung und KI-Merkmal als
/// zwei kurze Zeilen mit „Originaltext“ daneben (das KI-Merkmal bricht so nicht mitten im Satz um), Status und Ort in
/// einer Zeile in kleinerer Schrift (`compact`), Abstand 10 statt 14. Ab AX-Größen steht das Pflicht-Banner direkt
/// unter der Kopfszene, damit es auf dem ersten Bildschirm beginnt, und der Titel bekommt weiche Trennstellen
/// (`TitleHyphenation`), damit kein Bindestrich allein in einer Zeile steht.
///
/// Signatur unverändert (`TrialDetailView(model:nctId:)`, Ziel von `TrialRoute` in allen Stacks).
struct TrialDetailView: View {
    let model: AppModel
    let nctId: String

    @State private var route: TrialDetailRoute?
    @State private var isOriginalTextPresented = false
    @State private var isCohortInfoPresented = false

    var body: some View {
        Group {
            if let match = model.match(for: nctId), let trial = model.trial(for: nctId) {
                TrialDetailContent(
                    model: model, trial: trial, match: match,
                    navigate: { route = $0 },
                    showOriginalText: { isOriginalTextPresented = true },
                    showCohortInfo: { isCohortInfoPresented = true })
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Spacing.s14) {
                        MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                        TrialGoneView()
                    }
                    .padding(.horizontal, Theme.Spacing.l)
                    .padding(.vertical, Theme.Spacing.m)
                    .readableContentWidth()
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("trialDetail.view")
                }
            }
        }
        .background(Palette.page)
        .navigationTitle(ResultsWording.trialTitle)
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $route) { route in
            destination(route)
        }
        .exampleProfileMarker(model.showsFictionalMarker)
        // Solange ein Sheet offen ist, gehört die Studie darunter nicht zum Bildschirm: VoiceOver und UI-Tests sehen
        // dann genau eine FIKTIV-Leiste und ein Pflicht-Banner, die des Sheets (Bauplan 4.5). Die Sheets hängen
        // deshalb außerhalb dieses Modifiers. Alle Sheets öffnen `.large`: Bei `.medium` blieb die FIKTIV-Leiste der
        // Studie über dem Sheet sichtbar, also zwei Leisten auf einem Bildschirm.
        .accessibilityHidden(isOriginalTextPresented || isCohortInfoPresented)
        .sheet(isPresented: $isOriginalTextPresented) {
            if let trial = model.trial(for: nctId) {
                OriginalTextSheet(trial: trial, isAIText: TrialDisplay.isAIText(trial))
            } else {
                OriginalTextGoneSheet(model: model)
            }
        }
        .sheet(isPresented: $isCohortInfoPresented) {
            CohortInfoSheet(model: model)
        }
    }

    @ViewBuilder
    private func destination(_ route: TrialDetailRoute) -> some View {
        switch route {
        case .criteria(let filter):
            CriteriaListView(model: model, nctId: nctId, filter: filter)
        case .sites:
            SitesView(model: model, nctId: nctId)
        case .answerable:
            AnswerableView(model: model, nctId: nctId)
        case .centerClarifies:
            CenterClarifiesView(model: model, nctId: nctId)
        case .more:
            TrialMoreView(model: model, nctId: nctId)
        case .contact:
            ContactSitePickerView(model: model, nctId: nctId)
        }
    }
}

/// Ziele der Studie, die nicht über eine Listenzeile, sondern über Komponenten mit Aktion erreicht werden
/// (Kacheln, Ortszeile, untere Leiste).
enum TrialDetailRoute: Hashable {
    case criteria(CriterionTileKind?)
    case sites
    case answerable
    case centerClarifies
    case more
    case contact
}

// MARK: - Inhalt

private struct TrialDetailContent: View {
    let model: AppModel
    let trial: TrialEntry
    let match: TrialMatch
    let navigate: (TrialDetailRoute) -> Void
    let showOriginalText: () -> Void
    let showCohortInfo: () -> Void

    @State private var viewportHeight: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ScaledMetric(relativeTo: .callout) private var infoSize: CGFloat = 18

    var body: some View {
        let criteria = match.results.map(CriterionPresentation.init)
        let split = TrialCriteriaSplit(criteria: criteria)
        let summary = TrialMatchSummary(match)
        ActionBarScrollView {
            VStack(alignment: .leading, spacing: Self.blockSpacing) {
                headerScene
                if dynamicTypeSize.isAccessibilitySize {
                    MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                }
                titleBlock
                statusRow(summary.section)
                if !dynamicTypeSize.isAccessibilitySize {
                    MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                }
                if summary.section != .possible {
                    reasonBox(criteria: criteria)
                }
                coverageLine(summary.coverage)
                if summary.coverage != .none {
                    CriteriaTiles(
                        counts: CriteriaCounts(open: match.count(.unknown), met: match.count(.true),
                                               notMet: match.count(.false))
                    ) { kind in
                        navigate(.criteria(kind))
                    }
                }
                criteriaRows(split)
                cohortLine
                Button {
                    navigate(.more)
                } label: {
                    ListRowLabel(title: ResultsWording.moreTitle, symbol: .more)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("trial.more")
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.top, Theme.Spacing.s)
            .padding(.bottom, Theme.Spacing.m)
            .readableContentWidth()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("trialDetail.view")
        } bar: {
            actionBar
        }
        .background(Palette.page)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            viewportHeight = height
        }
        .toolbar {
            if model.isExampleProfile {
                ToolbarItem(placement: .topBarTrailing) {
                    toolbarSaveButton
                }
            }
        }
    }

    /// Lesezeichen in der Werkzeugleiste (nur Beispiel). Ein schlichter Knopf mit Symbol: Die Werkzeugleiste legt
    /// selbst eine Fläche darunter; `RoundIconButton` brächte einen zweiten Ring mit (doppelter Kreis).
    private var toolbarSaveButton: some View {
        let isSaved = model.isSaved(trial.nctId)
        let label = isSaved ? ResultsWording.removeFromSaved : ResultsWording.saveForDoctor
        let symbol = isSaved ? "bookmark.fill" : "bookmark"
        return Button {
            Task { await model.toggleSaved(trial.nctId) }
        } label: {
            Image(systemName: symbol)
                .foregroundStyle(Palette.accent)
                .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
        }
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSaved ? .isSelected : [])
        .accessibilityShowsLargeContentViewer {
            Image(systemName: symbol)
            Text(label)
        }
        .gentleFeedback(.impact(weight: .light), trigger: isSaved)
        .accessibilityIdentifier("trial.save")
    }

    // MARK: Kopf

    /// Kopfszene höchstens 56 hoch (kompakter Kopf), im Querformat höchstens 25 % der Höhe. Ab AX-Größen begrenzt
    /// die Szene sich selbst auf 72; hier bleibt es bei 56.
    @ViewBuilder private var headerScene: some View {
        if verticalSizeClass == .compact, viewportHeight > 0 {
            TrialHeaderScene(topic: TrialTopic.forTrial(trial))
                .frame(maxWidth: .infinity, maxHeight: min(viewportHeight * 0.25, Self.sceneMaxHeight))
        } else {
            TrialHeaderScene(topic: TrialTopic.forTrial(trial))
                .frame(maxWidth: .infinity, maxHeight: Self.sceneMaxHeight)
        }
    }

    private static let sceneMaxHeight: CGFloat = 56
    /// Abstand zwischen den Blöcken (Bauplan 6.4: 10 statt 14, Korrektur K17).
    private static let blockSpacing: CGFloat = Theme.Spacing.s10

    private var titleBlock: some View {
        let heading = TrialDisplay.title(trial)
        let isAIText = TrialDisplay.isAIText(trial)
        // Ab AX-Größen weiche Trennstellen, damit lange Wortteile („Amivantamab-“) nicht zeichenweise umbrechen.
        let titleText = dynamicTypeSize.isAccessibilitySize
            ? TitleHyphenation.hyphenated(heading.text, isEnglish: heading.isEnglish)
            : heading.text
        return VStack(alignment: .leading, spacing: Theme.Spacing.s6) {
            Group {
                if heading.isEnglish {
                    Text(registryEnglish: titleText)
                } else {
                    Text(titleText)
                }
            }
            .font(Typo.trialTitle)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)

            if let oneLiner = TrialDisplay.oneLiner(trial) {
                Text(oneLiner)
                    .font(Typo.body)
                    .lineSpacing(Typo.bodyLineSpacing)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            let link = Button(ResultsWording.originalTextLink, action: showOriginalText)
                .buttonStyle(.textLinkSmall)
                .accessibilityIdentifier("trial.originalText")
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    identifierBlock(isAIText: isAIText)
                    link
                }
            } else {
                HStack(alignment: .center, spacing: Theme.Spacing.s) {
                    identifierBlock(isAIText: isAIText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    link
                }
            }
        }
    }

    /// „COPERNICUS · NCT06667076“ und darunter „KI Kurztext von KI erstellt“ (nur bei KI-Text) als eigene Zeile.
    /// VoiceOver liest beides als eine Zeile (`ResultsWording.identifierLine`).
    private func identifierBlock(isAIText: Bool) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(TrialDisplay.identifierLine(trial))
                .fixedSize(horizontal: false, vertical: true)
            if isAIText {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s6) {
                    AITag()
                    Text(TrialDisplay.aiMarker)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(Typo.footnote)
        .foregroundStyle(Palette.inkSecondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(ResultsWording.identifierLine(
            TrialDisplay.identifierLine(trial), aiMarker: isAIText ? TrialDisplay.aiMarker : nil))
    }

    /// Status und Ort in einer Zeile (kleinere Schrift); passt das nicht, untereinander.
    @ViewBuilder
    private func statusRow(_ section: ResultSection) -> some View {
        let chip = StatusChip(section: section, compact: true)
        let place = PlaceLine(text: PlaceLine.text(trial: trial, match: match), compact: true) {
            navigate(.sites)
        }
        .accessibilityHint(ResultsWording.sitesHint)
        .accessibilityIdentifier("trial.sites")
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                chip
                place
            }
        } else {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Spacing.s10) {
                    chip
                    place
                    Spacer(minLength: 0)
                }
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    chip
                    place
                }
            }
        }
    }

    // MARK: Grund und Abdeckung

    /// Neutrale Grundbox (Fläche tile wie die Kacheln, kein Sand und kein Gelb: das wäre bei negativem Status eine
    /// Ampel). Die ersten zwei Gründe; bei mehr führt „Warum diese Einordnung“ zu „Mehr erfahren“.
    @ViewBuilder
    private func reasonBox(criteria: [CriterionPresentation]) -> some View {
        let lines = DecisiveReasons.lines(for: match, criteria: criteria, trial: trial)
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                ForEach(Array(lines.prefix(2).enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(Typo.body)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if lines.count > 2 {
                    Button(ResultsWording.whyThisClassification) {
                        navigate(.more)
                    }
                    .buttonStyle(.textLink)
                    .accessibilityIdentifier("trial.allReasons")
                }
            }
            .padding(Theme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.bar).fill(Palette.tile))
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("trial.reasons")
        }
    }

    @ViewBuilder
    private func coverageLine(_ coverage: CriteriaCheckCoverage) -> some View {
        switch coverage {
        case .full:
            EmptyView()
        case .partial:
            ResultsNote(text: ResultsWording.criteriaPartlyNotCheckable)
        case .none:
            ResultsNote(text: ResultsWording.criteriaNotCheckable)
        }
    }

    // MARK: Offene Kriterien

    @ViewBuilder
    private func criteriaRows(_ split: TrialCriteriaSplit) -> some View {
        let answerable = split.answerableCount
        let center = split.centerCount
        if answerable > 0 || center > 0 {
            VStack(spacing: Theme.Spacing.s) {
                if answerable > 0 {
                    Button {
                        navigate(.answerable)
                    } label: {
                        ListRowLabel(
                            title: ResultsWording.answerableTitle, count: answerable,
                            countLabel: ResultsWording.criteriaCount(answerable), symbol: .question)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("trial.answerable")
                }
                if center > 0 {
                    Button {
                        navigate(.centerClarifies)
                    } label: {
                        ListRowLabel(
                            title: ResultsWording.centerClarifiesTitle, count: center,
                            countLabel: ResultsWording.criteriaCount(center), symbol: .clipboard)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("trial.centerClarifies")
                }
            }
        }
    }

    /// „Ausgewertet: Teilgruppe …“ mit (i) zur Erklärung; nur wenn sich die Kohorten-ID auflösen lässt.
    @ViewBuilder private var cohortLine: some View {
        if let cohort = CohortDisplay(match: match, trial: trial) {
            HStack(alignment: .center, spacing: Theme.Spacing.s) {
                CohortText(cohort: cohort)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(action: showCohortInfo) {
                    Image(systemName: "info.circle")
                        .font(.system(size: infoSize, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(width: Theme.MinHeight.tap, height: Theme.MinHeight.tap)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(ResultsWording.cohortInfoLabel)
                .accessibilityIdentifier("trial.cohortInfo")
            }
        }
    }

    // MARK: Untere Leiste

    @ViewBuilder private var actionBar: some View {
        if model.isExampleProfile {
            StartOwnProfileButton(model: model, style: .primaryBar)
        } else {
            let isSaved = model.isSaved(trial.nctId)
            Button {
                Task { await model.toggleSaved(trial.nctId) }
            } label: {
                HStack(spacing: Theme.Spacing.s6) {
                    if isSaved {
                        Image(systemName: "bookmark.fill")
                            .accessibilityHidden(true)
                        Text(ResultsWording.saved)
                    } else {
                        // Die längste Fassung, die in eine Zeile passt; VoiceOver liest immer die lange.
                        ViewThatFits(in: .horizontal) {
                            Text(ResultsWording.saveForDoctor)
                            Text(ResultsWording.saveForDoctorShort)
                            Text(ResultsWording.saveShortest)
                        }
                    }
                }
            }
            .buttonStyle(.primaryBar)
            .accessibilityLabel(isSaved ? ResultsWording.saved : ResultsWording.saveForDoctor)
            .accessibilityInputLabels(isSaved
                ? [ResultsWording.saved]
                : [ResultsWording.saveForDoctor, ResultsWording.saveForDoctorShort, ResultsWording.saveShortest])
            .accessibilityAddTraits(isSaved ? .isSelected : [])
            .accessibilityHint(isSaved ? ResultsWording.savedHint : "")
            .accessibilityIdentifier("trial.save")
            .gentleFeedback(.impact(weight: .light), trigger: isSaved)

            Button(ResultsWording.contactAction) {
                navigate(.contact)
            }
            .buttonStyle(SecondaryButtonStyle(fullWidth: dynamicTypeSize.isAccessibilitySize))
            .accessibilityIdentifier("trial.contact")
            // Hochkant ab AX5 steht nur „Merken“ in der Leiste, „Kontakt aufnehmen“ am Ende des Inhalts (11.2).
            .actionBarSecondary()
        }
    }
}

// MARK: - Teilgruppe

/// „Ausgewertet: Teilgruppe …“; das englische Label aus dem Register mit Sprachkennung für VoiceOver.
struct CohortText: View {
    let cohort: CohortDisplay

    var body: some View {
        let value = cohort.isEnglish ? Text(registryEnglish: cohort.text) : Text(cohort.text)
        Text("\(Text(verbatim: ResultsWording.cohortLinePrefix))\(value)")
    }
}

/// Erklärung zur ausgewerteten Teilgruppe (Info-Sheet der Studie).
private struct CohortInfoSheet: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(ResultsWording.cohortExplanation)
                    .font(Typo.body)
                    .lineSpacing(Typo.bodyLineSpacing)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(Theme.Spacing.l)
                    .readableContentWidth()
            }
            .background(Palette.page)
            .navigationTitle(ResultsWording.cohortSheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(ResultsWording.done) { dismiss() }
                }
            }
            .exampleProfileMarker(model.showsFictionalMarker)
        }
        .presentationDetents([.large])
    }
}

/// Originaltext, wenn die Studie verschwindet, während das Sheet offen ist (neuer Datenstand): `TrialGoneView`.
private struct OriginalTextGoneSheet: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.s14) {
                    MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                    TrialGoneView()
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.vertical, Theme.Spacing.m)
                .readableContentWidth()
            }
            .accessibilityIdentifier("originalText.view")
            .background(Palette.page)
            .navigationTitle(ResultsWording.originalTextTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(ResultsWording.done) { dismiss() }
                        .accessibilityIdentifier("originalText.done")
                }
            }
            .exampleProfileMarker(model.showsFictionalMarker)
        }
        .presentationDetents([.large])
    }
}
