//  StationSummaryView.swift
//  Studienfinder
//
//  Steckbrief einer Station (Bauplan 5.2): Stationssymbol 72, Titel, ein Satz; je anwendbarer Frage eine Zeile mit
//  Kurzlabel und Antwort aus dem Profil (eigenes Profil: Tippen öffnet die Einzelfrage); Knopf „Fragen beantworten“
//  bzw. „Weiter mit Frage {k}“, bei erledigter Station „Noch einmal durchgehen“; gesperrt: Hinweis und
//  „Erkrankung angeben“. Abschnitt „Mehr angeben“ mit den Detail-Editoren, damit jedes Feld erreichbar bleibt (5.9).
//  Im Beispiel sind die Zeilen nicht tippbar und die Editoren schreibgeschützt; FIKTIV-Leiste (4.5).
//  IDs: `summary.view`, `summary.question.<frage-id>`, `summary.start`, `summary.review`, `summary.enterDisease`,
//  `summary.editor.<abschnitt>`.

import SwiftUI
import StudienfinderCore

struct StationSummaryView: View {
    let model: AppModel
    let station: PathStation

    @ScaledMetric(relativeTo: .title) private var iconSize: CGFloat = 72
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let context = PathFlowController.context(of: model)
        let progress = context.map { PathProgress(context: $0, isExample: model.isExampleProfile) }
        let info = progress?.station(station)
        PathBarScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                head(info)
                if let context, let info {
                    if info.isLocked {
                        PathNoticeBox(PathWording.Summary.lockedHint)
                    }
                    questionRows(info, context: context)
                }
                editors
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .readableContentWidth()
        } bar: {
            buttons(info)
        }
        .background(Palette.page)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("summary.view")
        .navigationTitle(station.title)
        .navigationBarTitleDisplayMode(.inline)
        .exampleProfileMarker(model.showsFictionalMarker)
    }

    // MARK: Kopf

    private func head(_ info: PathProgress.Station?) -> some View {
        let iconState: StationIcon.State = {
            guard let info, !model.isExampleProfile else { return .open }
            return info.isDone ? .done : .open
        }()
        return VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            if !dynamicTypeSize.isAccessibilitySize {
                StationIcon(station.glyph, state: iconState)
                    .frame(width: min(iconSize, 96), height: min(iconSize, 96))
                    .accessibilityHidden(true)
            }
            Text(station.title)
                .font(Typo.display)
                .tracking(Typo.displayTracking)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            Text(PathWording.Summary.sentence(station))
                .font(Typo.body)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Fragen

    private func questionRows(_ info: PathProgress.Station, context: PathContext) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(PathWording.Summary.questionsHeader)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(info.applicableIDs, id: \.self) { id in
                if let question = PathQuestionCatalog.question(id) {
                    questionRow(question, context: context, isLocked: info.isLocked)
                }
            }
        }
    }

    @ViewBuilder
    private func questionRow(_ question: PathQuestion, context: PathContext, isLocked: Bool) -> some View {
        let answer = question.answerText(context)
        if model.isExampleProfile || isLocked {
            PathSummaryRow(title: question.shortLabel, answer: answer)
                .accessibilityIdentifier("summary.question.\(question.id)")
        } else {
            Button {
                model.openPath(.question(question.id), singleQuestion: true)
            } label: {
                ListRowLabel(title: question.shortLabel, subtitle: answer)
            }
            .buttonStyle(.plain)
            .accessibilityHint(PathWording.Summary.rowHint)
            .accessibilityIdentifier("summary.question.\(question.id)")
        }
    }

    // MARK: Mehr angeben

    private var editors: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(PathWording.Summary.moreHeader)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.inkSecondary)
                .accessibilityAddTraits(.isHeader)
            ForEach(Self.editorSections(station), id: \.self) { section in
                NavigationLink {
                    ProfileSectionEditor(model: model, section: section)
                } label: {
                    ListRowLabel(title: section.title, subtitle: PathWording.Summary.editorSubtitle(section, station: station),
                                 systemImage: section.systemImage)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("summary.editor.\(section.rawValue)")
            }
        }
    }

    /// Detail-Editoren je Station (5.2).
    static func editorSections(_ station: PathStation) -> [ProfileSection] {
        switch station {
        case .aboutYou: [.basics, .reproductive, .exclusions]
        case .disease: [.diagnosis, .otherConditions, .exclusions, .completeness]
        case .findings: [.diagnosis, .biomarkers, .labs, .performance, .exclusions]
        case .therapies: [.therapies, .completeness]
        case .home: [.home]
        }
    }

    // MARK: Knöpfe

    @ViewBuilder private func buttons(_ info: PathProgress.Station?) -> some View {
        if model.isExampleProfile {
            StartOwnProfileButton(model: model, style: .primaryBar)
        } else if let info {
            if info.isLocked {
                Button(PathWording.Summary.enterDisease) {
                    model.openPath(.question("disease.primary"), singleQuestion: true)
                }
                .buttonStyle(.primaryBar)
                .accessibilityIdentifier("summary.enterDisease")
            } else if info.isDone {
                Button(PathWording.Summary.reviewAgain) { model.openPath(.station(station)) }
                    .buttonStyle(.secondaryFullWidth)
                    .accessibilityIdentifier("summary.review")
            } else {
                Button(startTitle(info)) { model.openPath(.station(station)) }
                    .buttonStyle(.primaryBar)
                    .accessibilityIdentifier("summary.start")
            }
        }
    }

    /// „Fragen beantworten“, solange nichts beantwortet ist; sonst „Weiter mit Frage {k}“.
    private func startTitle(_ info: PathProgress.Station) -> String {
        guard !info.answeredIDs.isEmpty, let open = info.openIDs.first,
              let index = info.applicableIDs.firstIndex(of: open) else {
            return PathWording.Summary.answerQuestions
        }
        return PathWording.Summary.continueWith(index + 1)
    }
}

/// Nicht tippbare Zeile (Beispiel, gesperrte Station): wie `ListRowLabel`, aber ohne Chevron.
private struct PathSummaryRow: View {
    let title: String
    let answer: String

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(title)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(answer)
                .font(Typo.secondary)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Theme.Spacing.m)
        .padding(.vertical, Theme.Spacing.s6)
        .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.listRow, alignment: .leading)
        .background(shape.fill(Palette.card))
        .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
        .accessibilityElement(children: .combine)
    }
}
