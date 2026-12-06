//  AnswerableView.swift
//  Studienfinder
//
//  „Können Sie beantworten“ (Bauplan 6.6): offene Kriterien, zu denen die Person selbst etwas beitragen kann.
//  - „Im Profil ergänzen“: fehlende Angaben, je Angabe eine Zeile → Frage auf „Mein Weg“ (`openPath(.missingLabel)`).
//    Nach dem Speichern rechnet die Engine neu, und die Seite aktualisiert sich. Im Beispiel gesperrt
//    (`ListRowLabel(isLocked:)` in einem deaktivierten Knopf).
//  - „Als Notiz beantworten“: Fragen aus dem Register als Ja / Nein / Weiß nicht. Nur eine Notiz, ändert die
//    Auswertung nicht. Erneutes Tippen auf die gewählte Antwort entfernt sie. Kein Zähler „k von n notiert“: Das wäre
//    eine Fortschrittsanzeige auf einer Studienseite.
//  - „Frühere Notizen“ (eingeklappt): gespeicherte Notizen, deren Kriterium nicht mehr offen ist, mit „Notiz löschen“.
//  Ersetzt die bisherige Selbstauskunft der Detailansicht. ID `answerable.view`.

import StudienfinderCore
import SwiftUI

struct AnswerableView: View {
    let model: AppModel
    let nctId: String

    var body: some View {
        TrialPage(model: model, nctId: nctId, title: ResultsWording.answerableTitle, viewID: "answerable.view") { _, match in
            let criteria = match.results.map(CriterionPresentation.init)
            AnswerableContent(model: model, nctId: nctId, criteria: criteria, split: TrialCriteriaSplit(criteria: criteria))
        }
    }
}

private struct AnswerableContent: View {
    let model: AppModel
    let nctId: String
    let criteria: [CriterionPresentation]
    let split: TrialCriteriaSplit

    @State private var areFormerNotesExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let count = split.answerableCount
        if count == 0 {
            EmptyStateView(title: ResultsWording.answerableEmptyTitle, text: ResultsWording.answerableEmptyText) {
                EmptyScene(.path)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("answerable.empty")
        } else {
            ResultsNote(text: ResultsWording.answerableSubtitle(count))
            if !split.missingLabels.isEmpty {
                profileSection
            }
            if !split.noteCriteria.isEmpty {
                noteSection
            }
        }
        let former = formerNotes
        if !former.isEmpty {
            formerNotesSection(former)
        }
    }

    // MARK: Im Profil ergänzen

    private var profileSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            ResultsSectionHeader(title: ResultsWording.profileSectionTitle)
            ResultsNote(text: model.isExampleProfile
                ? ResultsWording.exampleMissingInfoIntro
                : ResultsWording.missingInfoIntro)
            if split.missingLabels.count < split.profileCriteria.count {
                ResultsNote(text: ResultsWording.sharedLabelHint)
            }
            ForEach(Array(split.missingLabels.enumerated()), id: \.offset) { index, label in
                Button {
                    model.openPath(.missingLabel(label), singleQuestion: true)
                } label: {
                    ListRowLabel(
                        title: label,
                        subtitle: model.isExampleProfile ? ResultsWording.availableWithOwnProfile : nil,
                        systemImage: "plus.circle",
                        isLocked: model.isExampleProfile)
                }
                .buttonStyle(.plain)
                // Im Beispiel gesperrt: deaktiviert, die Unterzeile sagt warum (Kontrast bleibt AA).
                .disabled(model.isExampleProfile)
                .accessibilityIdentifier("answerable.profile.\(index)")
            }
            if model.isExampleProfile {
                StartOwnProfileButton(model: model)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("answerable.profile")
    }

    // MARK: Als Notiz beantworten

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            ResultsSectionHeader(title: ResultsWording.noteSectionTitle)
            ResultsNote(text: ResultsWording.selfAssessmentIntro)
            ForEach(split.noteCriteria) { criterion in
                NoteRow(model: model, nctId: nctId, criterion: criterion)
            }
        }
    }

    // MARK: Frühere Notizen

    /// Gespeicherte Notizen dieser Studie, deren Kriterium nicht (mehr) in „Als Notiz beantworten“ steht: nicht mehr
    /// offen, Kriterium entfallen oder Frage entfernt. So bleibt keine Notiz unsichtbar.
    private var formerNotes: [FormerNote] {
        guard let state = model.state else { return [] }
        let current = Set(split.noteCriteria.map(\.id))
        let stored = Set((state.selfAssessment[nctId] ?? [:]).keys).union(state.selfAssessmentUnknown[nctId] ?? [])
        let former = stored.subtracting(current)
        guard !former.isEmpty else { return [] }
        let order = Dictionary(criteria.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
        return former
            .sorted { (order[$0] ?? Int.max, $0) < (order[$1] ?? Int.max, $1) }
            .compactMap { id in
                guard let note = model.selfAssessmentNote(nctId: nctId, criterionId: id) else { return nil }
                let criterion = criteria.first { $0.id == id }
                let text = criterion.map { $0.patientQuestion ?? $0.summary } ?? ResultsWording.formerNoteMissingCriterion
                return FormerNote(criterionId: id, text: text, note: note)
            }
    }

    private func formerNotesSection(_ notes: [FormerNote]) -> some View {
        DisclosureGroup(isExpanded: $areFormerNotesExpanded.animation(Motion.standard(reduceMotion))) {
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                ResultsNote(text: ResultsWording.formerNotesIntro)
                ForEach(notes) { note in
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(note.text)
                            .font(Typo.body)
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(ResultsWording.notePrefix(TriState(note.note).title))
                            .font(Typo.meta)
                            .foregroundStyle(Palette.inkSecondary)
                        Button(ResultsWording.deleteNote) {
                            Task { await model.setSelfAssessmentNote(nctId: nctId, criterionId: note.criterionId, note: nil) }
                        }
                        .buttonStyle(.textLinkSmall)
                        .accessibilityLabel("\(ResultsWording.deleteNote): \(note.text)")
                        .accessibilityIdentifier("answerable.formerNote.\(note.criterionId).delete")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.top, Theme.Spacing.s)
        } label: {
            ResultsDisclosureLabel(title: "\(ResultsWording.formerNotesTitle) (\(notes.count))")
        }
        .tint(Palette.inkSecondary)
        .sfCard()
        .accessibilityIdentifier("answerable.formerNotes")
    }
}

/// Eine Frage als Notiz: Ja / Nein / Weiß nicht, darunter „Kriterium ansehen“.
private struct NoteRow: View {
    let model: AppModel
    let nctId: String
    let criterion: CriterionPresentation

    var body: some View {
        let current = model.selfAssessmentNote(nctId: nctId, criterionId: criterion.id)
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            TriStateRow(
                title: criterion.patientQuestion ?? criterion.summary,
                value: current.map(TriState.init),
                deselectHint: Wording.Components.noteDeselectHint,
                idPrefix: "answerable.note.\(criterion.id)"
            ) { option in
                let selected = SelfAssessmentNote(option)
                Task {
                    await model.setSelfAssessmentNote(
                        nctId: nctId, criterionId: criterion.id, note: selected == current ? nil : selected)
                }
            }
            .gentleFeedback(.selection, trigger: current)
            NavigationLink {
                CriterionDetailView(model: model, nctId: nctId, criterionId: criterion.id)
            } label: {
                Text(ResultsWording.showCriterion)
            }
            .buttonStyle(.textLinkSmall)
            // Mehrere Links „Kriterium ansehen“ untereinander: VoiceOver nennt das Kriterium mit, Sprachsteuerung
            // reagiert weiter auf den sichtbaren Text.
            .accessibilityLabel(accessibilityLinkLabel)
            .accessibilityInputLabels([ResultsWording.showCriterion, accessibilityLinkLabel])
            .accessibilityIdentifier("answerable.note.\(criterion.id).criterion")
        }
        .sfCard()
    }

    /// „Kriterium ansehen: Alter 18 Jahre oder älter“
    private var accessibilityLinkLabel: String {
        "\(ResultsWording.showCriterion): \(criterion.summary)"
    }
}

private struct FormerNote: Identifiable {
    let criterionId: String
    let text: String
    let note: SelfAssessmentNote

    var id: String { criterionId }
}

extension TriState {
    /// Notiz → Antwort der `TriStateRow`.
    init(_ note: SelfAssessmentNote) {
        switch note {
        case .yes: self = .yes
        case .no: self = .no
        case .unknown: self = .unknown
        }
    }
}

extension SelfAssessmentNote {
    /// Antwort der `TriStateRow` → Notiz.
    init(_ answer: TriState) {
        switch answer {
        case .yes: self = .yes
        case .no: self = .no
        case .unknown: self = .unknown
        }
    }
}
