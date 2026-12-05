//  PathInputs.swift
//  Studienfinder
//
//  Zusatzeingaben unter einer gewählten Antwortkarte (Bauplan 5.3 „Datumseingabe ohne Rad“, R9, R10):
//  • volles Datum: `DatePicker` im Stil `.compact` (Systemfeld mit Kalender)
//  • Monat/Jahr: zwei `Picker` im Stil `.menu` (Jahr absteigend)
//  • Zahl: `ProfileNumberField` mit Gültigkeit (ungültige Eingabe sperrt „Weiter“)
//  Dazu der Hinweiskasten (sand, Radius 16) und die Matrix aus `TriStateRow`s.
//  Alle Gesundheitsdaten-Felder tragen `.healthDataInput()`.

import SwiftUI
import StudienfinderCore

// MARK: - Datum

/// Geburtsdatum `YYYY-MM-DD` (01.01.1900 … heute).
struct PathBirthDateInput: View {
    @Binding var iso: String?

    /// Startwert 01.01.1960 (5.4); nur angezeigt, gespeichert erst mit „Weiter“.
    static var defaultDate: Date { ProfileDates.date(from: defaultISO) ?? Date() }
    static let defaultISO = "1960-01-01"

    var body: some View {
        DatePicker(selection: binding, in: ProfileDates.birthRange, displayedComponents: .date) {
            Text(PathWording.Question.birthDate)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
        }
        .datePickerStyle(.compact)
        .environment(\.locale, Locale(identifier: "de_DE"))
        .healthDataInput()
        .frame(minHeight: Theme.MinHeight.tap)
        .sfCard()
        .accessibilityIdentifier("question.date")
    }

    private var binding: Binding<Date> {
        Binding(
            get: { iso.flatMap(ProfileDates.date(from:)) ?? Self.defaultDate },
            set: { iso = ProfileDates.isoString(from: $0) }
        )
    }
}

/// Monat und Jahr `YYYY-MM` ohne Rad. `defaultsToToday`: zeigt den aktuellen Monat an, solange nichts gewählt ist
/// (`iso` bleibt dann nil = „heute“, z. B. „Stand vom“ bei einer Neueingabe).
struct PathMonthYearInput: View {
    let title: String
    @Binding var iso: String?
    let defaultsToToday: Bool

    @State private var month: Int?
    @State private var year: Int?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private static let monthNames = [
        "Januar", "Februar", "März", "April", "Mai", "Juni",
        "Juli", "August", "September", "Oktober", "November", "Dezember",
    ]

    private static var today: (year: Int, month: Int) {
        let components = Calendar(identifier: .gregorian).dateComponents([.year, .month], from: Date())
        return (components.year ?? 2026, components.month ?? 1)
    }

    init(title: String, iso: Binding<String?>, defaultsToToday: Bool) {
        self.title = title
        _iso = iso
        self.defaultsToToday = defaultsToToday
        let parsed = iso.wrappedValue.flatMap(Self.parse)
        let fallback: (Int, Int)? = defaultsToToday ? (Self.today.year, Self.today.month) : nil
        _year = State(initialValue: parsed?.0 ?? fallback?.0)
        _month = State(initialValue: parsed?.1 ?? fallback?.1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(title)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .accessibilityHidden(true)
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Theme.Spacing.s) { pickers }
            } else {
                HStack(spacing: Theme.Spacing.s) { pickers }
            }
        }
        .sfCard()
        .onChange(of: month) { update() }
        .onChange(of: year) { update() }
    }

    @ViewBuilder private var pickers: some View {
        Picker(selection: $month) {
            if month == nil { Text(PathWording.Question.chooseMonth).tag(Int?.none) }
            ForEach(availableMonths, id: \.self) { value in
                Text(Self.monthNames[value - 1]).tag(Int?.some(value))
            }
        } label: {
            Text("\(title), \(PathWording.Question.month)")
        }
        .pickerStyle(.menu)
        .healthDataInput()
        .frame(minHeight: Theme.MinHeight.tap)
        .accessibilityIdentifier("question.month")

        Picker(selection: $year) {
            if year == nil { Text(PathWording.Question.chooseYear).tag(Int?.none) }
            ForEach(Array(stride(from: Self.today.year, through: 1900, by: -1)), id: \.self) { value in
                Text(String(value)).tag(Int?.some(value))
            }
        } label: {
            Text("\(title), \(PathWording.Question.year)")
        }
        .pickerStyle(.menu)
        .healthDataInput()
        .frame(minHeight: Theme.MinHeight.tap)
        .accessibilityIdentifier("question.year")
    }

    /// Im laufenden Jahr nur Monate bis heute.
    private var availableMonths: [Int] {
        year == Self.today.year ? Array(1...Self.today.month) : Array(1...12)
    }

    private func update() {
        if let year, year == Self.today.year, let current = month, current > Self.today.month {
            month = Self.today.month
            return
        }
        guard let month, let year else { return }
        let value = String(format: "%04d-%02d", year, month)
        if value != iso { iso = value }
    }

    private static func parse(_ iso: String) -> (Int, Int)? {
        let parts = iso.prefix(7).split(separator: "-")
        guard parts.count == 2, let year = Int(parts[0]), let month = Int(parts[1]), (1...12).contains(month) else {
            return nil
        }
        return (year, month)
    }
}

// MARK: - Zahl

/// Zahlenfeld mit Gültigkeit (R9): ungültiger Text ändert den Wert nicht und sperrt „Weiter“.
struct PathNumberInput: View {
    let title: String
    @Binding var value: Double?
    @Binding var isValid: Bool
    var range: ClosedRange<Double>?
    var allowsDecimals = true
    var unit: String?
    /// Text, solange ein Pflichtwert fehlt (z. B. `ProfileWording.pdl1ValueMissing`)
    var missingText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            ProfileNumberField(title: title, value: $value, unit: unit, range: range, allowsDecimals: allowsDecimals,
                               isValid: $isValid)
                .font(Typo.body)
                .foregroundStyle(Palette.ink)
                .accessibilityIdentifier("question.number")
            if let missingText, value == nil, isValid {
                Text(missingText)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sfCard()
    }
}

// MARK: - Hinweiskasten

/// Hinweiskasten (sand, Radius 16, `Typo.secondary`) für Löschhinweise, Mischstände und Stadium IV.
struct PathNoticeBox<Accessory: View>: View {
    let text: String
    @ViewBuilder var accessory: Accessory

    init(_ text: String, @ViewBuilder accessory: () -> Accessory = { EmptyView() }) {
        self.text = text
        self.accessory = accessory()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Label {
                Text(text)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "info.circle")
                    .accessibilityHidden(true)
            }
            .font(Typo.secondary)
            .foregroundStyle(Palette.ink)
            accessory
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.sand, in: RoundedRectangle(cornerRadius: Theme.Radius.bar))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("question.notice")
    }
}

// MARK: - Matrix

/// Matrix-Screen (R1): „Keine davon“ setzt alle Zeilen auf Nein, „Weiß nicht“ alle auf „Weiß nicht“; darunter je
/// Zeile eine `TriStateRow` (`answer.<frage-id>.<zeile>.<yes|no|unknown>`). Eine Zeile ohne Auswahl bleibt unverändert.
struct PathMatrixAnswers: View {
    let question: PathQuestion
    let context: PathContext
    @Binding var input: PathInput

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            ForEach(question.choices(context)) { choice in
                AnswerCard(title: choice.title, subtitle: choice.subtitle, pictogram: choice.pictogram,
                           isSelected: input.choice == choice.id) {
                    let state: TriState = choice.id == PathOption.none ? .no : .unknown
                    for row in question.matrixRows { input.matrix[row.id] = state }
                    input.choice = PathQuestionCatalog.matrixCard(input.matrix, question.matrixRows)
                }
                .accessibilityIdentifier("answer.\(question.id).\(choice.id)")
            }
            ForEach(question.matrixRows) { row in
                TriStateRow(title: row.title, value: input.matrix[row.id], idPrefix: "answer.\(question.id).\(row.id)") {
                    state in
                    input.matrix[row.id] = state
                    input.choice = PathQuestionCatalog.matrixCard(input.matrix, question.matrixRows)
                }
                .sfCard()
            }
        }
        .gentleFeedback(.selection, trigger: input.matrix)
    }
}
