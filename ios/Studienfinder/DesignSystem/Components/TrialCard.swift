//  TrialCard.swift
//  Studienfinder
//
//  Studienkarte für Entdecken und Merkliste (Bauplan 2.4, 6.0 TrialCardModel, 11.2, 11.3).
//  Kopf: Organ-Piktogramm · Titel · Kennungszeile (+ „KI“, wenn der Titel ein KI-Kurztext ist). Fuß: Fußtext links,
//  Ort rechts (ab AX untereinander); Variante Grund: Grundzeile in ink, höchstens 3 Zeilen, ohne Ort; während der
//  Auswertung nur „Wird ausgewertet …“. Kein Score, keine Prozente, keine Statusfarbe.
//  Ab AX-Größen steht das Piktogramm in einer eigenen ersten Zeile (rechts daneben der Platz des Merken-Knopfs);
//  Titel und Kennungszeile bekommen darunter die volle Breite und brechen nicht mitten im Wort um.
//
//  Einbau: `NavigationLink(value: TrialRoute(nctId:)) { TrialCard(model:, save:) }.buttonStyle(.plain)` in einem
//  `LazyVStack`, nicht in einer `List`. Der Merken-Knopf liegt oben rechts über der Karte und ist ein eigenes
//  Element (ID `trialCard.save.<NCT>`). Braucht ein Aufrufer den Knopf außerhalb des Link-Labels, legt er
//  `TrialCard(model:, save: nil)` in den Link und `TrialCardSaveButton` als Overlay über den Link.

import SwiftUI
import Catalog

/// Anzeigedaten einer Studienkarte. Die Fabrik `TrialCardModel(trial:match:)` liegt bei P3
/// (`Features/Discover/TrialCardModel+Make.swift`).
struct TrialCardModel: Identifiable, Equatable {
    enum Footer: Equatable {
        case openCount(Int, partial: Bool)
        case noneOpen
        case notCheckable
        case reason(String)
        case evaluating
    }

    let nctId: String
    let topic: TrialTopic
    let title: String            // TrialDisplay.title
    let titleIsEnglish: Bool     // true → Text(registryEnglish:)
    let identifier: String       // „COPERNICUS“ bzw. „NCT06667076“ (TrialDisplay.identifier)
    let identifierLine: String   // „COPERNICUS · NCT06667076“ bzw. „NCT06667076“
    let isAIText: Bool
    let section: ResultSection?  // nil = noch nicht ausgewertet (Merkliste nach Katalog-Update, 6.7)
    let footer: Footer
    let place: String?           // PlaceLine.text(trial:match:) (2.4)

    var id: String { nctId }

    /// Titel mit Sprachattribut: beim englischen Rückfall `Text(registryEnglish:)`, damit VoiceOver englisch liest.
    var titleText: Text {
        titleIsEnglish ? Text(registryEnglish: title) : Text(verbatim: title)
    }

    /// VoiceOver-Label als Text (Sprachattribut des englischen Rückfalltitels bleibt erhalten):
    /// „{Titel}. {Kennung}. {Abschnitt}. {Fuß}. {Ort}.“ + „Kurztext von KI erstellt.“ bei isAIText
    var accessibilityText: Text {
        Text("\(titleText)\(Text(verbatim: ". " + accessibilitySuffix))")
    }

    /// Alles nach dem Titel, z. B. „COPERNICUS. Möglicherweise passend. 6 Kriterien offen. Stuttgart, ca. 288 km.
    /// Kurztext von KI erstellt.“ (testbar ohne `Text`).
    var accessibilitySuffix: String {
        var parts = [identifier]
        if let section { parts.append(section.title) }
        parts.append(footer.text)
        if let place, footer.showsPlace { parts.append(place.replacingOccurrences(of: " · ", with: ", ")) }
        if isAIText { parts.append(TrialDisplay.aiMarker) }
        return parts.map { part in
            guard let last = part.last, !".…!?".contains(last) else { return part }
            return "\(part)."
        }
        .joined(separator: " ")
    }
}

extension TrialCardModel.Footer {
    /// Sichtbarer Fußtext (Bauplan 6.3): „6 Kriterien offen“, „…, teils nicht prüfbar“, „Keine Kriterien offen“,
    /// „Nicht automatisch prüfbar“, Grund wörtlich, „Wird ausgewertet …“. Nie Prozent, nie „Punkte“.
    var text: String {
        switch self {
        case .openCount(let count, let partial):
            Wording.Components.criteriaOpen(count) + (partial ? Wording.Components.partlyNotCheckable : "")
        case .noneOpen: Wording.Components.noneOpen
        case .notCheckable: Wording.Components.notCheckable
        case .reason(let reason): reason
        case .evaluating: Wording.Components.evaluating
        }
    }

    /// Ort nur bei den Fuß-Varianten des Abschnitts „Möglicherweise passend“.
    var showsPlace: Bool {
        switch self {
        case .openCount, .noneOpen, .notCheckable: true
        case .reason, .evaluating: false
        }
    }
}

struct TrialCard: View {
    struct SaveControl {
        let isSaved: Bool
        let toggle: () -> Void
    }

    let model: TrialCardModel
    let showsStatusChip: Bool
    let save: SaveControl?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .callout) private var pictogramSize: CGFloat = 52

    init(model: TrialCardModel, showsStatusChip: Bool = false, save: TrialCard.SaveControl?) {
        self.model = model
        self.showsStatusChip = showsStatusChip
        self.save = save
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.card)
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            head
            if showsStatusChip, let section = model.section, model.footer != .evaluating {
                StatusChip(section: section)
            }
            footer
        }
        .padding(Theme.Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(Palette.card))
        .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
        .contentShape(shape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.accessibilityText)
        .accessibilityAddTraits(.isLink)
        .overlay(alignment: .topTrailing) {
            if let save {
                TrialCardSaveButton(nctId: model.nctId, identifier: model.identifier, save: save)
                    .padding(.top, Theme.Spacing.xs)
                    .padding(.trailing, Theme.Spacing.xs)
            }
        }
    }

    @ViewBuilder private var head: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                // Eigene Zeile: links das Piktogramm, rechts liegt der Merken-Knopf (Overlay) – nie neben dem Titel.
                HStack(alignment: .top, spacing: 0) {
                    pictogram
                    Spacer(minLength: Theme.MinHeight.tap)
                }
                .frame(minHeight: Theme.MinHeight.tap, alignment: .top)
                titleBlock
            }
        } else {
            HStack(alignment: .top, spacing: Theme.Spacing.s10) {
                pictogram
                titleBlock
                // Platz für den Merken-Knopf oben rechts.
                Color.clear.frame(width: 36, height: 1)
            }
        }
    }

    private var pictogram: some View {
        OrganPictogram(model.topic)
            .frame(width: min(pictogramSize, 72), height: min(pictogramSize, 72))
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            model.titleText
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            let identifierLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.xs))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Spacing.s6))
            identifierLayout {
                Text(model.identifierLine)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if model.isAIText {
                    AITag()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var footer: some View {
        switch model.footer {
        case .reason(let reason):
            Text(reason)
                .font(Typo.meta)
                .foregroundStyle(Palette.ink)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
        case .evaluating:
            Text(model.footer.text)
                .font(Typo.meta)
                .foregroundStyle(Palette.inkSecondary)
        case .openCount, .noneOpen, .notCheckable:
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.xs))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Spacing.s))
            layout {
                Text(model.footer.text)
                    .font(Typo.meta)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if !dynamicTypeSize.isAccessibilitySize {
                    Spacer(minLength: Theme.Spacing.s)
                }
                if let place = model.place {
                    PlaceLine(text: place)
                }
            }
        }
    }
}

/// Merken-Knopf einer Studienkarte (Bauplan 2.4, 11.3): eigenes Element „{Kennung} merken“ bzw.
/// „{Kennung} von der Merkliste entfernen“, Zustand über `.isSelected`, ID `trialCard.save.<NCT>`.
struct TrialCardSaveButton: View {
    let nctId: String
    let identifier: String
    let save: TrialCard.SaveControl

    init(nctId: String, identifier: String, save: TrialCard.SaveControl) {
        self.nctId = nctId
        self.identifier = identifier
        self.save = save
    }

    var body: some View {
        RoundIconButton(
            systemImage: "bookmark",
            accessibilityLabel: save.isSaved
                ? Wording.Components.unsave(identifier)
                : Wording.Components.save(identifier),
            isSelected: save.isSaved,
            action: save.toggle
        )
        .accessibilityIdentifier("trialCard.save.\(nctId)")
    }
}
