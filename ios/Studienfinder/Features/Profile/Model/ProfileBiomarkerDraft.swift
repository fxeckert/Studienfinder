//  ProfileBiomarkerDraft.swift
//  Studienfinder
//
//  Formularzustand der Biomarker: geführte Marker je Erkrankung plus eine freie Liste „Weitere Biomarker“.
//  Einträge, die sich nicht genau auf eine geführte Antwort abbilden lassen, erscheinen in der freien Liste und
//  gehen dadurch nie verloren.

import Foundation
import StudienfinderCore

/// Zustand eines geführten Markers im Formular.
struct ProfileGuidedMarkerState: Equatable, Sendable {
    /// Gewählte Antwort; nil = nicht getestet / weiß nicht
    var choiceID: String?
    var value: Double?
    var variantText: String = ""
}

/// Eintrag der freien Biomarker-Liste.
struct ProfileOtherBiomarker: Identifiable, Equatable, Sendable {
    let id: UUID
    var marker: String
    var result: String
    var variant: String
    /// Unveränderter Originaleintrag (Wert, Einheit bleiben erhalten)
    let original: ProfileBiomarker?

    init(id: UUID = UUID(), marker: String = "", result: String = "positive", variant: String = "", original: ProfileBiomarker? = nil) {
        self.id = id
        self.marker = marker
        self.result = result
        self.variant = variant
        self.original = original
    }

    init(biomarker: ProfileBiomarker) {
        self.init(marker: biomarker.marker, result: biomarker.result, variant: biomarker.variant ?? "", original: biomarker)
    }

    var isValid: Bool { !marker.trimmingCharacters(in: .whitespaces).isEmpty }

    func makeBiomarker() -> ProfileBiomarker {
        let trimmedVariant = variant.trimmingCharacters(in: .whitespacesAndNewlines)
        if var original {
            guard original.marker != marker || original.result != result || (original.variant ?? "") != trimmedVariant else {
                return original
            }
            original.marker = marker.trimmingCharacters(in: .whitespaces)
            original.result = result
            original.variant = trimmedVariant.isEmpty ? nil : trimmedVariant
            return original
        }
        return ProfileBiomarker(
            marker: marker.trimmingCharacters(in: .whitespaces),
            result: result,
            variant: trimmedVariant.isEmpty ? nil : trimmedVariant
        )
    }
}

struct ProfileBiomarkerDraft: ProfileDraft {
    /// Geführte Marker für die Grunderkrankung des Profils
    let guidedMarkers: [ProfileGuidedMarker]
    private(set) var guided: [String: ProfileGuidedMarkerState]
    var others: [ProfileOtherBiomarker]
    private let initialGuided: [String: ProfileGuidedMarkerState]
    private let originals: [String: ProfileBiomarker]

    init(profile: Profile) {
        let kind = ProfileICD.primaryIndex(in: profile).map { ProfileDiseaseKind.detect(profile.conditions[$0]) }
        let markers = ProfileBiomarkerCatalog.guidedMarkers(for: kind)
        var remaining = profile.biomarkers
        var guided: [String: ProfileGuidedMarkerState] = [:]
        var originals: [String: ProfileBiomarker] = [:]
        for marker in markers {
            guided[marker.marker] = ProfileGuidedMarkerState()
            let key = Terminology.normalizeMarker(marker.marker)
            guard let index = remaining.firstIndex(where: { Terminology.normalizeMarker($0.marker) == key }),
                  let state = Self.matchingState(for: remaining[index], marker: marker)
            else { continue }
            guided[marker.marker] = state
            originals[marker.marker] = remaining.remove(at: index)
        }
        guidedMarkers = markers
        self.guided = guided
        initialGuided = guided
        self.originals = originals
        others = remaining.map(ProfileOtherBiomarker.init(biomarker:))
    }

    // MARK: Geführte Marker

    func state(for marker: ProfileGuidedMarker) -> ProfileGuidedMarkerState {
        guided[marker.marker] ?? ProfileGuidedMarkerState()
    }

    mutating func setState(_ state: ProfileGuidedMarkerState, for marker: ProfileGuidedMarker) {
        guided[marker.marker] = state
    }

    /// Geführte Marker mit fehlendem Pflichtwert (PD-L1 „Wert bekannt“ ohne Zahl).
    var markersMissingValue: [ProfileGuidedMarker] {
        guidedMarkers.filter { marker in
            let current = state(for: marker)
            return marker.choice(id: current.choiceID)?.detail == .percentDeterminesResult && current.value == nil
        }
    }

    /// Antwort zu einem vorhandenen Befund – oder nil, wenn er sich nicht genau abbilden lässt.
    static func matchingState(for biomarker: ProfileBiomarker, marker: ProfileGuidedMarker) -> ProfileGuidedMarkerState? {
        if let valueChoice = marker.choices.first(where: { $0.detail == .percentDeterminesResult }),
           let value = biomarker.value, (biomarker.unit ?? "%") == "%",
           ProfileBiomarkerCatalog.pdl1Result(for: value) == biomarker.result {
            return ProfileGuidedMarkerState(choiceID: valueChoice.id, value: value)
        }
        let candidates = marker.choices.filter { $0.result == biomarker.result && $0.detail != .percentDeterminesResult }
        let variant = normalizedVariant(biomarker.variant)
        func makeState(_ choice: ProfileMarkerChoice, text: String = "") -> ProfileGuidedMarkerState? {
            if choice.detail == .optionalPercent {
                guard biomarker.value == nil || (biomarker.unit ?? "%") == "%" else { return nil }
                return ProfileGuidedMarkerState(choiceID: choice.id, value: biomarker.value)
            }
            guard biomarker.value == nil else { return nil }
            return ProfileGuidedMarkerState(choiceID: choice.id, value: nil, variantText: text)
        }
        // 1. gleiche Variante
        if let exact = candidates.first(where: { $0.detail != .variantText && normalizedVariant($0.variant) == variant }) {
            return makeState(exact)
        }
        // 2. Variante enthält die Auswahl („germline, pathogenic“ → Keimbahn)
        if let variant, let partial = candidates.first(where: { choice in
            choice.detail != .variantText && choice.variant.map { variant.contains(normalizedVariant($0) ?? "") } ?? false
        }) {
            return makeState(partial)
        }
        // 3. andere Variante als Freitext
        if variant != nil, let free = candidates.first(where: { $0.detail == .variantText }) {
            let text = biomarker.variant == free.variant ? "" : (biomarker.variant ?? "")
            return makeState(free, text: text)
        }
        // 4. Befund ohne passende Variante (Details bleiben im Originaleintrag erhalten)
        if let plain = candidates.first(where: { $0.variant == nil && $0.detail != .variantText }) {
            return makeState(plain)
        }
        return nil
    }

    private static func normalizedVariant(_ variant: String?) -> String? {
        guard let variant else { return nil }
        let value = variant.lowercased().filter { !" -_.".contains($0) }
        return value.isEmpty ? nil : value
    }

    // MARK: Schreiben

    func apply(to profile: inout Profile) {
        var items: [(original: ProfileBiomarker?, value: ProfileBiomarker)] = []
        var replacedMarkers: Set<String> = []
        for marker in guidedMarkers {
            let current = state(for: marker)
            let key = Terminology.normalizeMarker(marker.marker)
            if current == initialGuided[marker.marker] {
                if let original = originals[marker.marker] { items.append((original, original)) }
                continue
            }
            replacedMarkers.insert(key)
            // Position: die des Originals bzw. eines gleichnamigen Eintrags der freien Liste
            let anchor = originals[marker.marker]
                ?? others.first { Terminology.normalizeMarker($0.marker) == key }?.original
            if let biomarker = Self.makeBiomarker(marker: marker, state: current) {
                items.append((anchor, biomarker))
            }
        }
        for row in others where row.isValid {
            // Ein geänderter geführter Marker ersetzt gleichnamige Einträge der freien Liste.
            guard !replacedMarkers.contains(Terminology.normalizeMarker(row.marker)) else { continue }
            items.append((row.original, row.makeBiomarker()))
        }
        let result = ProfileOrdering.arrange(items, originalOrder: profile.biomarkers)
        if result != profile.biomarkers {
            profile.biomarkers = result
        }
    }

    static func makeBiomarker(marker: ProfileGuidedMarker, state: ProfileGuidedMarkerState) -> ProfileBiomarker? {
        guard let choice = marker.choice(id: state.choiceID) else { return nil }
        switch choice.detail {
        case .none:
            return ProfileBiomarker(marker: marker.marker, result: choice.result, variant: choice.variant)
        case .optionalPercent:
            return ProfileBiomarker(marker: marker.marker, result: choice.result, variant: choice.variant,
                                    value: state.value, unit: state.value == nil ? nil : "%")
        case .percentDeterminesResult:
            guard let value = state.value else { return nil }
            return ProfileBiomarker(marker: marker.marker, result: ProfileBiomarkerCatalog.pdl1Result(for: value),
                                    value: value, unit: "%")
        case .variantText:
            let text = state.variantText.trimmingCharacters(in: .whitespacesAndNewlines)
            return ProfileBiomarker(marker: marker.marker, result: choice.result, variant: text.isEmpty ? choice.variant : text)
        }
    }

    // MARK: Zusammenfassung

    /// Kurztext für die Übersicht, z. B. „EGFR: Mutation: Exon-19-Deletion · ALK: Negativ · …“.
    static func summary(of profile: Profile) -> String? {
        guard !profile.biomarkers.isEmpty else { return nil }
        let names = profile.biomarkers.map(\.marker)
        if names.count <= 3 { return names.joined(separator: ", ") }
        return names.prefix(3).joined(separator: ", ") + " und \(names.count - 3) weitere"
    }
}
