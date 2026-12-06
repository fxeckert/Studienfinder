//  PathTherapyAnswers.swift
//  Studienfinder
//
//  Listen-Screen `therapies.list` (Bauplan 5.4): Karten je Behandlung, „Behandlung hinzufügen“ (`TherapyAddFlow`,
//  5 Schritte, jeder mit „Überspringen“) und Bearbeiten mit „Sichern“/„Entfernen“. Jede Behandlung wird schon mit
//  „Behandlung speichern“ bzw. „Sichern“ gesichert (`recordAnswer(questionID: "therapies.list", …)`); „Weiter“ ist
//  immer aktiv.

import SwiftUI
import StudienfinderCore

struct PathTherapyAnswers: View {
    let model: AppModel
    let context: PathContext

    @State private var isAdding = false
    @State private var editing: EditItem?

    struct EditItem: Identifiable {
        let index: Int
        let original: ProfileTherapy
        var id: Int { index }
    }

    var body: some View {
        let therapies = context.profile.therapies
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(therapies.indices, id: \.self) { index in
                let line = ProfileTherapyLine(therapy: therapies[index])
                Button {
                    editing = EditItem(index: index, original: therapies[index])
                } label: {
                    ListRowLabel(title: line.effectiveLabel, subtitle: line.periodText, systemImage: "pills")
                }
                .buttonStyle(.plain)
                .accessibilityHint(PathWording.Lists.therapyEdit)
                .accessibilityIdentifier("question.therapy.\(index)")
            }
            Button {
                isAdding = true
            } label: {
                Label(PathWording.Lists.addTherapy, systemImage: "plus")
            }
            .buttonStyle(.secondaryFullWidth)
            .accessibilityIdentifier("question.therapy.add")
        }
        .sheet(isPresented: $isAdding) {
            TherapyAddFlow { line in
                Task {
                    await model.recordAnswer(questionID: "therapies.list", resumeAt: "therapies.list",
                                             mutate: PathQuestionCatalog.appendTherapy(line))
                }
            }
        }
        .sheet(item: $editing) { item in
            PathTherapyEditSheet(original: item.original) { line in
                Task {
                    await model.recordAnswer(questionID: "therapies.list", resumeAt: "therapies.list",
                                             mutate: PathQuestionCatalog.replaceTherapy(at: item.index, original: item.original,
                                                                                         with: line))
                }
            }
        }
    }
}

// MARK: - Bearbeiten

/// Felder einer Behandlung (`ProfileTherapyLineFields`) mit „Sichern“ und „Entfernen“ (mit Rückfrage).
private struct PathTherapyEditSheet: View {
    let original: ProfileTherapy
    /// nil = entfernen
    let onSave: (ProfileTherapyLine?) -> Void

    @State private var line: ProfileTherapyLine
    @State private var isConfirmingRemoval = false
    @Environment(\.dismiss) private var dismiss

    init(original: ProfileTherapy, onSave: @escaping (ProfileTherapyLine?) -> Void) {
        self.original = original
        self.onSave = onSave
        _line = State(initialValue: ProfileTherapyLine(therapy: original))
    }

    var body: some View {
        NavigationStack {
            Form {
                ProfileTherapyLineFields(line: $line)
                    .listRowBackground(Palette.card)
                Section {
                    Button(PathWording.Lists.removeTherapy, role: .destructive) {
                        isConfirmingRemoval = true
                    }
                    .frame(minHeight: Theme.MinHeight.tap)
                    .accessibilityIdentifier("question.therapy.remove")
                }
                .listRowBackground(Palette.card)
            }
            .scrollContentBackground(.hidden)
            .background(Palette.page)
            .exampleProfileMarker()
            .navigationTitle(PathWording.Lists.therapyEdit)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(PathWording.Dialogs.cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(PathWording.Lists.saveChanges) {
                        if line != ProfileTherapyLine(therapy: original, id: line.id) { onSave(line) }
                        dismiss()
                    }
                    .disabled(line.isEmpty)
                    .accessibilityIdentifier("question.therapy.save")
                }
            }
            .alert(PathWording.Dialogs.removeTitle(line.effectiveLabel), isPresented: $isConfirmingRemoval) {
                Button(PathWording.Dialogs.remove, role: .destructive) {
                    onSave(nil)
                    dismiss()
                }
                Button(PathWording.Dialogs.cancel, role: .cancel) {}
            }
        }
    }
}

// MARK: - Behandlung hinzufügen

/// Fünf Schritte: Art, Wirkstoffe, Zeitraum, Situation, Verlauf. Jeder Schritt lässt sich überspringen; gespeichert
/// wird erst mit „Behandlung speichern“.
///
/// Schritt „Wann?“: Das Profil kennt kein „beendet, Ende unbekannt“ – ohne Enddatum wertet die Engine eine Behandlung
/// als laufend, und Ausschlusskriterien zu laufender Therapie könnten greifen. Deshalb speichert der Ablauf das nie
/// still: Wer den Schritt überspringt oder ohne „Läuft noch“ und ohne Ende weitergeht, bekommt die Rückfrage „Läuft die
/// Behandlung noch?“ mit „Läuft noch“ oder „Ende angeben“ (ein ungefährer Monat reicht). `periodDecision(skipping:line:)`.
struct TherapyAddFlow: View {
    let onSave: (ProfileTherapyLine) -> Void

    @State private var line = ProfileTherapyLine()
    @State private var step = 0
    @State private var openKinds: Set<String> = []
    @State private var freeName = ""
    /// Offene Rückfrage „Läuft die Behandlung noch?“ (`skipping`: kam vom Überspringen, dann entfällt der Beginn).
    @State private var endQuestion: EndQuestion?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let stepCount = 5
    /// Index des Schritts „Wann?“
    static let periodStepIndex = 2

    /// Was „Weiter“ bzw. „Überspringen“ im Schritt „Wann?“ tun.
    enum PeriodDecision: Equatable {
        case advance
        /// Rückfrage „Läuft die Behandlung noch?“, statt ohne Enddatum still „laufend“ zu speichern
        case askOngoing
    }

    struct EndQuestion: Identifiable {
        let skipping: Bool
        var id: Bool { skipping }
    }

    /// Überspringen heißt „keine Angaben zum Zeitraum“: Ist „Läuft noch“ an, bleibt es dabei (nur der Beginn entfällt);
    /// sonst fragt der Ablauf nach. „Weiter“ fragt nach, wenn weder „Läuft noch“ noch ein Ende angegeben ist.
    nonisolated static func periodDecision(skipping: Bool, line: ProfileTherapyLine) -> PeriodDecision {
        if skipping { return line.isOngoing ? .advance : .askOngoing }
        return line.hasUndecidedEnd ? .askOngoing : .advance
    }

    /// Ab AX-Größen passt der Titel nicht neben „Abbrechen“/„Zurück“ in die Leiste: Er steht dann über dem Schritt.
    private var titleInContent: Bool { dynamicTypeSize.isAccessibilitySize }

    /// Arten mit Feinauswahl (Titel aus `ProfileTherapyCatalog.classes`); `fallback` = „Art nicht bekannt“.
    struct Kind: Identifiable {
        let id: String
        let title: String
        var subtitle: String?
        let classes: [String]
        let fallback: String
    }

    static let kinds: [Kind] = [
        Kind(id: "chemotherapy", title: "Chemotherapie", classes: [], fallback: "chemotherapy"),
        Kind(id: "immunotherapy", title: "Immuntherapie",
             classes: ["pd1_pdl1_inhibitor", "ctla4_inhibitor", "bispecific_antibody", "cell_therapy"], fallback: "immunotherapy"),
        Kind(id: "targeted", title: "Zielgerichtete Therapie", subtitle: "gegen ein Merkmal des Tumors",
             classes: ["egfr_tki", "alk_tki", "tyrosine_kinase_inhibitor", "anti_her2_antibody", "her2_tki",
                       "antibody_drug_conjugate", "cdk46_inhibitor", "parp_inhibitor"],
             fallback: "targeted_therapy"),
        Kind(id: "endocrine", title: "Hormon- oder Antihormontherapie", classes: ["aromatase_inhibitor", "antiestrogen"],
             fallback: "endocrine_therapy"),
        Kind(id: "surgery", title: "Operation", classes: [], fallback: "surgery"),
        Kind(id: "radiotherapy", title: "Bestrahlung", classes: [], fallback: "radiotherapy"),
        Kind(id: "stemCell", title: "Stammzelltransplantation",
             classes: ["autologous_stem_cell_transplant", "allogeneic_stem_cell_transplant"], fallback: "stem_cell_transplant"),
        Kind(id: "other", title: "Andere oder nicht bekannt",
             classes: ["systemic_anticancer_therapy", "investigational_agent", "specific_substance", "gene_therapy"],
             fallback: "other"),
    ]

    var body: some View {
        NavigationStack {
            ActionBarScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                    if titleInContent {
                        Text(PathWording.Therapy.title)
                            .font(Typo.cardTitle)
                            .foregroundStyle(Palette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("therapyAdd.flowTitle")
                    }
                    QuestionProgressBar(total: Self.stepCount, current: step,
                                        label: PathWording.Therapy.step(step + 1))
                    Text(stepTitle)
                        .font(Typo.question)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("therapyAdd.title")
                    stepContent
                }
                .padding(Theme.Spacing.l)
                .readableContentWidth()
            } bar: {
                Button(PathWording.Therapy.skip) { advance(skipping: true) }
                    .buttonStyle(.secondary)
                    .disabled(isLastStep && line.isEmpty)
                    .accessibilityIdentifier("therapyAdd.skip")
                Button(isLastStep ? PathWording.Lists.saveTherapy : PathWording.Therapy.next) { advance(skipping: false) }
                    .buttonStyle(.primary)
                    .disabled(isLastStep && line.isEmpty)
                    .accessibilityIdentifier(isLastStep ? "therapyAdd.save" : "therapyAdd.next")
            }
            .background(Palette.page)
            .exampleProfileMarker()
            .navigationTitle(titleInContent ? "" : PathWording.Therapy.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if step == 0 {
                        Button(PathWording.Dialogs.cancel) { dismiss() }
                            .accessibilityIdentifier("therapyAdd.cancel")
                    } else {
                        Button(PathWording.Question.back) { step -= 1 }
                            .accessibilityIdentifier("therapyAdd.back")
                    }
                }
            }
        }
        .interactiveDismissDisabled(!line.isEmpty)
        .alert(PathWording.Therapy.endQuestionTitle, isPresented: Binding(
            get: { endQuestion != nil }, set: { if !$0 { endQuestion = nil } }
        ), presenting: endQuestion) { question in
            Button(PathWording.Therapy.endQuestionOngoing) {
                if question.skipping { line.startDate = nil }
                line.setOngoing(true)
                endQuestion = nil
                step += 1
            }
            .accessibilityIdentifier("therapyAdd.endQuestion.ongoing")
            // Bleibt im Schritt; das Feld „Ende“ steht dann offen da.
            Button(PathWording.Therapy.endQuestionEnter, role: .cancel) {
                line.setOngoing(false)
                endQuestion = nil
            }
            .accessibilityIdentifier("therapyAdd.endQuestion.enter")
        } message: { _ in
            Text(PathWording.Therapy.endQuestionMessage)
        }
    }

    private var isLastStep: Bool { step == Self.stepCount - 1 }

    private var stepTitle: String {
        switch step {
        case 0: PathWording.Therapy.stepKind
        case 1: PathWording.Therapy.stepSubstances
        case 2: PathWording.Therapy.stepWhen
        case 3: PathWording.Therapy.stepSetting
        default: PathWording.Therapy.stepOutcome
        }
    }

    private func advance(skipping: Bool) {
        if step == Self.periodStepIndex {
            switch Self.periodDecision(skipping: skipping, line: line) {
            case .askOngoing:
                endQuestion = EndQuestion(skipping: skipping)
                return
            case .advance:
                if skipping { line.startDate = nil }
            }
        }
        if skipping {
            switch step {
            case 3: line.setSetting(nil)
            case 4: line.outcome = nil
            default: break
            }
        }
        if isLastStep {
            guard !line.isEmpty else { return }
            onSave(line)
            dismiss()
        } else {
            step += 1
        }
    }

    @ViewBuilder private var stepContent: some View {
        switch step {
        case 0: kindStep
        case 1: substanceStep
        case 2: periodStep
        case 3: settingStep
        default: outcomeStep
        }
    }

    // MARK: Schritt 1: Art

    private var kindStep: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(Self.kinds) { kind in
                let all = kind.classes + [kind.fallback]
                let selected = all.contains { line.classes.contains($0) }
                AnswerCard(title: kind.title, subtitle: kind.subtitle, selection: .multiple, isSelected: selected) {
                    if selected {
                        line.classes.removeAll { all.contains($0) }
                    } else {
                        line.toggleClass(kind.fallback)
                        if !kind.classes.isEmpty { openKinds.insert(kind.id) }
                    }
                }
                .accessibilityIdentifier("therapyAdd.kind.\(kind.id)")
                if !kind.classes.isEmpty, selected || openKinds.contains(kind.id) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        Text(PathWording.Therapy.refine)
                            .font(Typo.secondary)
                            .foregroundStyle(Palette.inkSecondary)
                        FlowLayout(spacing: Theme.Spacing.s) {
                            ForEach(kind.classes + [kind.fallback], id: \.self) { key in
                                ChoiceChip(title: key == kind.fallback ? PathWording.Therapy.kindUnknown
                                                    : ProfileTherapyCatalog.classTitle(key),
                                               isSelected: line.classes.contains(key)) {
                                    selectFine(key, in: kind)
                                }
                                .accessibilityIdentifier("therapyAdd.class.\(key)")
                            }
                        }
                    }
                    .padding(.leading, Theme.Spacing.l)
                }
            }
        }
        .gentleFeedback(.selection, trigger: line.classes)
    }

    /// Feinauswahl: Eine genaue Art ersetzt „Art nicht bekannt“ und umgekehrt.
    private func selectFine(_ key: String, in kind: Kind) {
        if line.classes.contains(key) {
            line.classes.removeAll { $0 == key }
            return
        }
        if key == kind.fallback {
            line.classes.removeAll { kind.classes.contains($0) }
        } else {
            line.classes.removeAll { $0 == kind.fallback }
        }
        line.toggleClass(key)
    }

    // MARK: Schritt 2: Wirkstoffe

    private var substanceStep: some View {
        let suggestions = line.classes.flatMap(ProfileTherapyCatalog.substances(in:))
        return VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            if !line.substances.isEmpty {
                Text(PathWording.Therapy.selected)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
                    .accessibilityAddTraits(.isHeader)
                FlowLayout(spacing: Theme.Spacing.s) {
                    ForEach(line.substances, id: \.self) { inn in
                        ChoiceChip(title: ProfileTherapyCatalog.substanceName(inn), isSelected: true) {
                            line.substances.removeAll { $0 == inn }
                        }
                        .accessibilityHint(PathWording.Therapy.removeHint)
                    }
                }
            }
            if !suggestions.isEmpty {
                FlowLayout(spacing: Theme.Spacing.s) {
                    ForEach(suggestions.filter { !line.contains($0) }) { substance in
                        ChoiceChip(title: substance.name, isSelected: false) {
                            line.toggle(substance)
                        }
                        .accessibilityIdentifier("therapyAdd.substance.\(substance.inn)")
                    }
                }
            }
            NavigationLink {
                PathSubstanceSearch(line: $line)
            } label: {
                ListRowLabel(title: PathWording.Therapy.substanceSearch, systemImage: "magnifyingglass")
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("therapyAdd.search")

            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(PathWording.Therapy.freeName)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
                HStack(spacing: Theme.Spacing.s) {
                    ProtectedTextField(accessibilityLabel: PathWording.Therapy.freeName, text: $freeName,
                                       placeholder: PathWording.Therapy.freeNamePlaceholder)
                        .frame(minHeight: Theme.MinHeight.tap)
                    Button(PathWording.Therapy.freeNameAdd) {
                        let name = freeName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        guard !name.isEmpty else { return }
                        if let known = ProfileTherapyCatalog.substance(inn: name) {
                            if !line.contains(known) { line.toggle(known) }
                        } else if !line.substances.contains(name) {
                            line.substances.append(name)
                        }
                        freeName = ""
                    }
                    .buttonStyle(.textLink)
                    .disabled(freeName.trimmingCharacters(in: .whitespaces).isEmpty)
                    .accessibilityIdentifier("therapyAdd.freeNameAdd")
                }
            }
            .sfCard()
        }
    }

    // MARK: Schritt 3: Zeitraum

    private var periodStep: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            PathMonthYearInput(title: PathWording.Therapy.start, iso: $line.startDate, defaultsToToday: false)
            Toggle(isOn: Binding(get: { line.isOngoing }, set: { line.setOngoing($0) })) {
                Text(PathWording.Therapy.ongoing)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
            }
            .frame(minHeight: Theme.MinHeight.tap)
            .sfCard()
            .accessibilityIdentifier("therapyAdd.ongoing")
            if !line.isOngoing {
                PathMonthYearInput(title: PathWording.Therapy.end, iso: $line.endDate, defaultsToToday: false)
                // Das Datenmodell kennt kein „beendet, Ende unbekannt“: ohne Enddatum gilt die Behandlung als laufend.
                // „Weiter“ und „Überspringen“ fragen dann zusätzlich nach (`periodDecision`).
                if line.hasUndecidedEnd {
                    NoticeBox(PathWording.Therapy.noEndCountsAsOngoing)
                        .accessibilityIdentifier("therapyAdd.noEndNotice")
                }
            }
        }
    }

    // MARK: Schritt 4: Situation

    private var settingStep: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(ProfileTherapyCatalog.settings, id: \.value) { setting in
                AnswerCard(title: setting.title, isSelected: line.setting == setting.value) {
                    line.setSetting(setting.value)
                }
                .accessibilityIdentifier("therapyAdd.setting.\(PathOption.camel(setting.value))")
            }
            AnswerCard(title: PathWording.Therapy.notKnown, pictogram: .unknown, isSelected: line.setting == nil) {
                line.setSetting(nil)
            }
            .accessibilityIdentifier("therapyAdd.setting.unknown")
            if line.setting == "metastatic" {
                Picker(selection: $line.line) {
                    Text(PathWording.Therapy.notKnown).tag(Int?.none)
                    ForEach(1...10, id: \.self) { number in
                        Text(PathWording.Therapy.lineTitle(number)).tag(Int?.some(number))
                    }
                } label: {
                    Text(PathWording.Therapy.line)
                }
                .pickerStyle(.menu)
                .frame(minHeight: Theme.MinHeight.tap)
                .sfCard()
                .accessibilityIdentifier("therapyAdd.line")
            }
        }
        .gentleFeedback(.selection, trigger: line.setting)
    }

    // MARK: Schritt 5: Verlauf

    private var outcomeStep: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(ProfileTherapyCatalog.outcomes, id: \.value) { outcome in
                AnswerCard(title: outcome.title, isSelected: line.outcome == outcome.value) {
                    line.outcome = outcome.value
                }
                .accessibilityIdentifier("therapyAdd.outcome.\(outcome.value)")
            }
            AnswerCard(title: PathWording.Therapy.notKnown, pictogram: .unknown, isSelected: line.outcome == nil) {
                line.outcome = nil
            }
            .accessibilityIdentifier("therapyAdd.outcome.unknown")
        }
        .gentleFeedback(.selection, trigger: line.outcome)
    }
}

// MARK: - Wirkstoffsuche

/// Suche in `ProfileTherapyCatalog.substances` (`.searchable` + `.healthDataSearch()`); Tippen wählt an oder ab.
private struct PathSubstanceSearch: View {
    @Binding var line: ProfileTherapyLine
    @State private var query = ""

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Spacing.s) {
                ForEach(matches) { substance in
                    AnswerCard(title: substance.name, subtitle: ProfileTherapyCatalog.classTitle(substance.therapyClass),
                               selection: .multiple, isSelected: line.contains(substance)) {
                        line.toggle(substance)
                    }
                    .accessibilityIdentifier("therapyAdd.search.\(substance.inn)")
                }
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Palette.page)
        .overlay {
            if !query.isEmpty && matches.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                    prompt: PathWording.Therapy.substanceSearch)
        .healthDataSearch()
        .textInputAutocapitalization(.never)
        .navigationTitle(PathWording.Therapy.substanceSearch)
        .navigationBarTitleDisplayMode(.inline)
        .exampleProfileMarker()
    }

    private var matches: [ProfileSubstance] {
        let needle = query.trimmingCharacters(in: .whitespaces)
        let sorted = ProfileTherapyCatalog.substances.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        guard !needle.isEmpty else { return sorted }
        return sorted.filter { $0.name.localizedStandardContains(needle) || $0.inn.localizedStandardContains(needle) }
    }
}
