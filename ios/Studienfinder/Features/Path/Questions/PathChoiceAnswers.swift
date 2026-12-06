//  PathChoiceAnswers.swift
//  Studienfinder
//
//  Antwortkarten einer Einfach- oder Mehrfachauswahl (Bauplan 5.3, 5.4): `AnswerCard`s mit Abstand 12, IDs
//  `answer.<frage-id>.<option-id>`. Dazu:
//  • eingeklappte Karten hinter „Anderer Untertyp“/„Weitere anzeigen“ (Options-ID `more`)
//  • Unterstufen als Chips unter ihrer Gruppenkarte (Stadium)
//  • Zusatzeingaben unter der gewählten Karte: Datum, Monat/Jahr, Zahl, Freitext, Diagnosenliste
//  Die Auswahl landet nur in `input`; gespeichert wird erst mit „Weiter“ (R10).

import SwiftUI
import StudienfinderCore

struct PathChoiceAnswers: View {
    let question: PathQuestion
    let context: PathContext
    @Binding var input: PathInput

    @State private var showsFolded = false
    @State private var openGroups: Set<String> = []
    @State private var isPickingDiagnosis = false

    private var isMultiple: Bool { question.form == .multiple }

    var body: some View {
        let choices = question.choices(context)
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(visibleCards(choices)) { choice in
                card(choice, all: choices)
                let chips = choices.filter { $0.group == choice.id }
                if !chips.isEmpty, openGroups.contains(choice.id) || chips.contains(where: isSelected) {
                    chipRow(chips)
                }
                if isSelected(choice) {
                    detail(for: choice)
                }
            }
        }
        .gentleFeedback(.selection, trigger: input.choice)
        .gentleFeedback(.selection, trigger: input.choices)
        .sheet(isPresented: $isPickingDiagnosis) {
            ProfileDiagnosisPickerSheet(
                title: ProfileWording.chooseDiagnosis,
                selectedCode: input.code,
                excludedCodes: []
            ) { entry in
                input.code = entry.code
                input.choice = "other"
            }
            .exampleProfileMarker()
        }
    }

    // MARK: Karten

    /// Karten ohne Gruppe; eingeklappte erst nach „Weitere anzeigen“ (oder wenn gewählt).
    private func visibleCards(_ choices: [PathChoice]) -> [PathChoice] {
        let hasHidden = choices.contains { $0.isFolded && $0.group == nil && !isSelected($0) }
        return choices.filter { choice in
            guard choice.group == nil else { return false }
            if choice.id == PathOption.more { return hasHidden && !showsFolded }
            return !choice.isFolded || showsFolded || isSelected(choice)
        }
    }

    private func card(_ choice: PathChoice, all: [PathChoice]) -> some View {
        AnswerCard(
            title: choice.title,
            subtitle: choice.subtitle,
            pictogram: choice.pictogram,
            selection: isMultiple ? .multiple : .single,
            isSelected: isSelected(choice),
            isEnabled: choice.isEnabled
        ) {
            select(choice, all: all)
        }
        .accessibilityIdentifier("answer.\(question.id).\(choice.id)")
    }

    private func chipRow(_ chips: [PathChoice]) -> some View {
        FlowLayout(spacing: Theme.Spacing.s) {
            ForEach(chips) { chip in
                ChoiceChip(title: chip.title, isSelected: isSelected(chip)) {
                    input.choice = chip.id
                }
                .accessibilityIdentifier("answer.\(question.id).\(chip.id)")
            }
        }
        .padding(.leading, Theme.Spacing.l)
    }

    private func isSelected(_ choice: PathChoice) -> Bool {
        isMultiple ? input.choices.contains(choice.id) : input.choice == choice.id
    }

    private func select(_ choice: PathChoice, all: [PathChoice]) {
        if choice.id == PathOption.more {
            showsFolded = true
            return
        }
        let isGroup = all.contains { $0.group == choice.id }
        if isGroup {
            openGroups.insert(choice.id)
            // Gruppen ohne eigenen Wert (Lunge) klappen nur ihre Unterstufen auf.
            guard choice.value != nil else { return }
        }
        if isMultiple {
            toggle(choice, all: all)
            return
        }
        if question.id == "disease.primary", choice.id == "other" {
            if input.code == nil || input.choice == "other" {
                isPickingDiagnosis = true
                return
            }
        }
        // „Datum wählen“ setzt noch kein Datum: Erst eine Wahl im Kalender oder „Datum übernehmen“ gibt eine gültige
        // Antwort (sonst würde ungeprüft der Startwert gespeichert).
        input.choice = choice.id
    }

    /// Mehrfachauswahl: Ausweg-Karten schließen alle anderen aus; gesperrte (schon gespeicherte) Karten bleiben gewählt.
    private func toggle(_ choice: PathChoice, all: [PathChoice]) {
        if input.choices.contains(choice.id) {
            input.choices.remove(choice.id)
            return
        }
        let locked = Set(all.filter { !$0.isEnabled && input.choices.contains($0.id) }.map(\.id))
        if choice.isExclusive {
            input.choices = locked.union([choice.id])
        } else {
            input.choices.subtract(all.filter(\.isExclusive).map(\.id))
            input.choices.insert(choice.id)
        }
    }

    // MARK: Zusatzeingaben

    @ViewBuilder private func detail(for choice: PathChoice) -> some View {
        switch (question.id, choice.id) {
        case ("about.birth", PathOption.date):
            PathBirthDateInput(iso: $input.date, stored: context.profile.birthDate)
        case ("disease.onset", PathOption.date):
            PathMonthYearInput(title: PathWording.Question.monthAndYear, iso: $input.date, defaultsToToday: false)
        case ("findings.alsfrs", PathOption.value):
            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                PathNumberInput(title: "ALSFRS-R-Wert", value: $input.number, isValid: $input.numberIsValid,
                                range: PathQuestionCatalog.alsfrsRange, allowsDecimals: false)
                PathMonthYearInput(title: PathWording.Question.asOf, iso: $input.date, defaultsToToday: true)
            }
        case ("disease.primary", "other"):
            primaryOtherDetail
        default:
            if question.id.hasPrefix("findings.marker.") {
                markerDetail(choice)
            }
        }
    }

    @ViewBuilder private var primaryOtherDetail: some View {
        let entry = input.code.flatMap(ProfileDiagnosisCatalog.entry(forCode:))
        HStack(spacing: Theme.Spacing.s) {
            Text(entry?.name ?? ProfileWording.chooseDiagnosis)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(PathWording.Question.change) { isPickingDiagnosis = true }
                .buttonStyle(.textLink)
                .accessibilityIdentifier("question.primary.change")
        }
        .sfCard()
    }

    @ViewBuilder private func markerDetail(_ choice: PathChoice) -> some View {
        switch PathQuestionCatalog.markerDetail(questionID: question.id, choice: choice.id) {
        case .percentDeterminesResult:
            PathNumberInput(title: PathWording.Question.percentShare, value: $input.number,
                            isValid: $input.numberIsValid, range: 0...100, unit: "%",
                            missingText: ProfileWording.pdl1ValueMissing)
        case .optionalPercent:
            PathNumberInput(title: PathWording.Question.percentShareOptional, value: $input.number,
                            isValid: $input.numberIsValid, range: 0...100, unit: "%")
        case .variantText:
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(PathWording.Question.variant)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
                ProtectedTextField(accessibilityLabel: PathWording.Question.variant, text: $input.text,
                                   placeholder: PathWording.Question.variantPlaceholder)
                    .frame(minHeight: Theme.MinHeight.tap)
            }
            .sfCard()
        case .none:
            EmptyView()
        }
    }
}
