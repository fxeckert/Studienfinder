//  ProfileComponents.swift
//  Studienfinder
//
//  Bausteine der Profilformulare: Ja/Nein/Weiß-nicht-Auswahl, Datums- und Zahlenfelder, Auswahlzeilen,
//  Statusanzeige (Symbol + Text) und der Hinweis auf das fiktive Beispielprofil.

import SwiftUI
import UIKit

// MARK: - Umgebung

extension EnvironmentValues {
    /// true, solange ein fiktives Beispielprofil angezeigt wird (Formulare nur lesbar).
    @Entry var profileReadOnly = false
}

// MARK: - Formularrahmen

/// `Form` mit Beispielprofil-Hinweis, nur lesbarem Inhalt bei Beispielprofilen und „Fertig“ über der Tastatur.
struct ProfileForm<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.profileReadOnly) private var isReadOnly
    @Environment(AppModel.self) private var model

    var body: some View {
        Form {
            if isReadOnly {
                Section {
                    ProfileExampleNotice(model: model)
                }
            }
            content
                .disabled(isReadOnly)
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button(ProfileWording.keyboardDone) {
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                }
            }
        }
    }
}

// MARK: - Status

/// Ausfüllstand eines Abschnitts – immer Symbol + Text.
struct ProfileStatusLabel: View {
    let status: ProfileSectionStatus

    var body: some View {
        Label {
            Text(status.title)
                .foregroundStyle(Theme.Colors.secondaryText)
        } icon: {
            Image(systemName: status.systemImage)
                .foregroundStyle(color)
                .accessibilityHidden(true)
        }
        .font(.footnote.weight(.medium))
    }

    private var color: Color {
        switch status {
        case .complete: Theme.Colors.possible
        case .partial: Theme.Colors.open
        case .open: Theme.Colors.secondaryText
        }
    }
}

// MARK: - Beispielprofil

/// Hinweis „Fiktives Beispielprofil“ mit der Aktion „Eigenes Profil anlegen“ (mit Rückfrage).
struct ProfileExampleNotice: View {
    let model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Label {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(ProfileWording.exampleTitle)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(ProfileWording.exampleBody)
                        .font(.subheadline)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } icon: {
                Image(systemName: "theatermasks")
                    .foregroundStyle(Theme.Colors.info)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)

            StartOwnProfileButton(model: model)
        }
        .padding(.vertical, Theme.Spacing.xs)
    }
}

// MARK: - Ja / Nein / Weiß nicht

/// Frage mit drei gleichwertigen Antworten. Die gewählte Antwort ist durch Häkchen, Schriftstärke und
/// VoiceOver-Eigenschaft „ausgewählt“ erkennbar (nicht nur durch Farbe).
struct ProfileAnswerPicker: View {
    let question: String
    var help: String?
    @Binding var selection: ProfileAnswer

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(question)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if let help {
                Text(help)
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Spacing.s) { buttons }
                VStack(alignment: .leading, spacing: Theme.Spacing.s) { buttons }
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
    }

    @ViewBuilder private var buttons: some View {
        ForEach(ProfileAnswer.allCases) { answer in
            Button {
                selection = answer
            } label: {
                Label(answer.title, systemImage: selection == answer ? "checkmark.circle.fill" : "circle")
            }
            .buttonStyle(ProfileAnswerButtonStyle(isSelected: selection == answer))
            .accessibilityLabel(answer.title)
            .accessibilityHint(question)
            .accessibilityAddTraits(selection == answer ? .isSelected : [])
        }
    }
}

/// Umrandete Antwortfläche (mindestens 44 pt hoch). Eigener Stil, damit in einer Formularzeile jede Antwort
/// einzeln antippbar ist.
private struct ProfileAnswerButtonStyle: ButtonStyle {
    let isSelected: Bool
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(isSelected ? .body.weight(.semibold) : .body)
            .foregroundStyle(isEnabled ? Color.primary : Theme.Colors.secondaryText)
            .lineLimit(nil)
            .padding(.horizontal, Theme.Spacing.m)
            .padding(.vertical, Theme.Spacing.s)
            .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(isSelected ? Color.accentColor.opacity(0.16) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isSelected ? Color.accentColor : Color.secondary.opacity(0.5), lineWidth: isSelected ? 2 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 10))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

// MARK: - Auswahlzeilen

/// Auswahlzeile mit Häkchen (Einfach- oder Mehrfachauswahl).
struct ProfileChoiceRow: View {
    let title: String
    var detail: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
                VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                    Text(title)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail {
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(Theme.Colors.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: Theme.Spacing.s)
                Image(systemName: "checkmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .opacity(isSelected ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: Theme.minTapTarget, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Eine Option einer Auswahlliste.
struct ProfileChoiceOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    var detail: String?

    var id: Value { value }
}

/// Zeile mit aktuellem Wert, die eine Auswahlliste öffnet (für längere Listen wie Gewebeart oder Stadium).
struct ProfileChoiceLink<Value: Hashable>: View {
    let title: String
    let options: [ProfileChoiceOption<Value>]
    @Binding var selection: Value
    var footer: String?

    var body: some View {
        NavigationLink {
            ProfileChoicePage(title: title, options: options, selection: $selection, footer: footer)
        } label: {
            LabeledContent(title) {
                Text(options.first { $0.value == selection }?.title ?? ProfileWording.notSpecified)
                    .multilineTextAlignment(.trailing)
            }
        }
    }
}

/// Auswahlliste; schließt sich nach der Auswahl.
struct ProfileChoicePage<Value: Hashable>: View {
    let title: String
    let options: [ProfileChoiceOption<Value>]
    @Binding var selection: Value
    var footer: String?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ProfileForm {
            Section {
                ForEach(options) { option in
                    ProfileChoiceRow(title: option.title, detail: option.detail, isSelected: option.value == selection) {
                        selection = option.value
                        dismiss()
                    }
                }
            } footer: {
                Group {
                    if let footer {
                        Text(footer)
                    }
                }
                .foregroundStyle(Theme.Colors.secondaryText)
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Datum

/// Optionales Datum (ISO-String im Profil). Ohne Wert: Schaltfläche „Datum angeben“; mit Wert: Datumsauswahl
/// und eine Schaltfläche zum Entfernen. Teildaten („2018“) bleiben erhalten, solange niemand das Datum ändert.
struct ProfileDateField: View {
    let title: String
    @Binding var iso: String?
    var range: ClosedRange<Date> = ProfileDates.pastRange
    var defaultDate: Date?

    var body: some View {
        if let current = iso {
            HStack(spacing: Theme.Spacing.s) {
                DatePicker(selection: dateBinding(current), in: range, displayedComponents: .date) {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                        Text(title)
                        if ProfileDates.isPartial(current) {
                            Text(ProfileWording.partialDate(ProfileDates.display(current)))
                                .font(.footnote)
                                .foregroundStyle(Theme.Colors.secondaryText)
                        }
                    }
                }
                .healthDataInput()
                Button {
                    iso = nil
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .frame(minWidth: Theme.minTapTarget, minHeight: Theme.minTapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(ProfileWording.dateRemove(title))
            }
        } else {
            Button {
                let start = defaultDate ?? Date()
                iso = ProfileDates.isoString(from: min(max(start, range.lowerBound), range.upperBound))
            } label: {
                LabeledContent(title) {
                    Label(ProfileWording.dateAdd, systemImage: "calendar.badge.plus")
                }
                .minimumTapTarget()
            }
            .accessibilityLabel("\(title): \(ProfileWording.notSpecified)")
            .accessibilityHint(ProfileWording.dateAdd)
        }
    }

    private func dateBinding(_ current: String) -> Binding<Date> {
        Binding(
            get: { ProfileDates.date(from: current) ?? defaultDate ?? Date() },
            set: { iso = ProfileDates.isoString(from: $0) }
        )
    }
}

// MARK: - Zahl

/// Ungültige Eingaben eines Formulars (z. B. „12,,4“ oder ein Wert außerhalb des Bereichs). Solange eine besteht,
/// ist „Speichern“ gesperrt (Bauplan 5.7 Nr. 3, Profil-Bericht Risiko 7: ungültige Zahlen löschten gespeicherte
/// Werte). `ProfileFormScreen` legt den Speicher an und gibt ihn über die Umgebung weiter.
@MainActor @Observable
final class ProfileInputValidity {
    private(set) var invalidKeys: Set<String> = []

    var isValid: Bool { invalidKeys.isEmpty }

    func set(_ valid: Bool, for key: String) {
        if valid {
            invalidKeys.remove(key)
        } else {
            invalidKeys.insert(key)
        }
    }
}

/// Zahlenfeld im deutschen Format („12,4“; Punkt wird ebenfalls akzeptiert). Ungültige Eingaben werden angezeigt,
/// ändern den Wert nicht und melden sich über `isValid` (und den `ProfileInputValidity` der Umgebung), damit
/// „Speichern“ bzw. „Weiter“ gesperrt bleibt.
struct ProfileNumberField: View {
    let title: String
    @Binding var value: Double?
    var unit: String?
    var range: ClosedRange<Double>?
    var allowsDecimals: Bool
    @Binding var isValid: Bool
    @State private var text: String
    @State private var validityKey = UUID().uuidString
    @Environment(ProfileInputValidity.self) private var formValidity: ProfileInputValidity?

    init(title: String, value: Binding<Double?>, unit: String? = nil, range: ClosedRange<Double>? = nil,
         allowsDecimals: Bool = true, isValid: Binding<Bool> = .constant(true)) {
        self.title = title
        _value = value
        self.unit = unit
        self.range = range
        self.allowsDecimals = allowsDecimals
        _isValid = isValid
        _text = State(initialValue: value.wrappedValue.map(ProfileNumbers.display) ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            LabeledContent {
                HStack(spacing: Theme.Spacing.xs) {
                    TextField(title, text: $text, prompt: Text("Wert"))
                        .keyboardType(allowsDecimals ? .decimalPad : .numberPad)
                        .healthDataInput()
                        .multilineTextAlignment(.trailing)
                        .frame(minHeight: Theme.minTapTarget)
                    if let unit, !unit.isEmpty {
                        Text(unit)
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }
                }
            } label: {
                Text(title)
            }

            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onChange(of: text) { _, newText in
            let valid = Self.problem(for: newText, range: range) == nil
            report(valid)
            // Ungültiger Text ändert den Wert nicht: Weder „Speichern“ noch „Weiter“ dürfen ihn dann löschen.
            if valid { value = parsed(newText) }
        }
        .onAppear { report(Self.problem(for: text, range: range) == nil) }
        .onDisappear { report(true) }
    }

    private func report(_ valid: Bool) {
        if isValid != valid { isValid = valid }
        formValidity?.set(valid, for: validityKey)
    }

    private func parsed(_ text: String) -> Double? {
        guard var number = ProfileNumbers.parse(text) else { return nil }
        if !allowsDecimals { number = number.rounded() }
        if let range, !range.contains(number) { return nil }
        return number
    }

    private var problem: String? { Self.problem(for: text, range: range) }

    /// Fehlertext zur Eingabe; nil bei leerem oder gültigem Text.
    static func problem(for text: String, range: ClosedRange<Double>?) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        guard let number = ProfileNumbers.parse(trimmed) else { return ProfileWording.numberInvalid }
        if let range, !range.contains(number) {
            return ProfileWording.numberOutOfRange(ProfileNumbers.display(range.lowerBound), ProfileNumbers.display(range.upperBound))
        }
        return nil
    }
}

// MARK: - Listen

extension Binding {
    /// Binding auf ein Listenelement über seine id. Bleibt gültig, wenn das Element inzwischen entfernt wurde
    /// (dann wirkt es auf eine Kopie), statt wie ein Index-Binding abzustürzen.
    func profileElement<Element>(id: Element.ID, fallback: Element) -> Binding<Element>
    where Value == [Element], Element: Identifiable & Sendable, Element.ID: Sendable {
        let list = self
        return Binding<Element>(
            get: { list.wrappedValue.first { $0.id == id } ?? fallback },
            set: { newValue in
                if let index = list.wrappedValue.firstIndex(where: { $0.id == id }) {
                    list.wrappedValue[index] = newValue
                }
            }
        )
    }
}

/// Schaltfläche „… hinzufügen“ am Ende einer Liste.
struct ProfileAddButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: "plus.circle")
                .minimumTapTarget()
        }
    }
}

/// Schaltfläche „… entfernen“ auf einer Detailseite.
struct ProfileRemoveSection: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Section {
            Button(role: .destructive, action: action) {
                Label(title, systemImage: "trash")
                    .minimumTapTarget()
            }
        }
    }
}

/// Blatt zum Hinzufügen eines Eintrags: eigener Navigationsstapel, „Abbrechen“ und „Hinzufügen“.
struct ProfileAddSheet<Item: Sendable, Content: View>: View {
    let title: String
    let isValid: (Item) -> Bool
    let onAdd: (Item) -> Void
    let content: (Binding<Item>) -> Content
    @State private var item: Item
    @Environment(\.dismiss) private var dismiss

    init(
        title: String,
        item: Item,
        isValid: @escaping (Item) -> Bool,
        onAdd: @escaping (Item) -> Void,
        @ViewBuilder content: @escaping (Binding<Item>) -> Content
    ) {
        self.title = title
        self.isValid = isValid
        self.onAdd = onAdd
        self.content = content
        _item = State(initialValue: item)
    }

    var body: some View {
        NavigationStack {
            content($item)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(ProfileWording.cancel) { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(ProfileWording.add) {
                            onAdd(item)
                            dismiss()
                        }
                        .disabled(!isValid(item))
                    }
                }
        }
    }
}
