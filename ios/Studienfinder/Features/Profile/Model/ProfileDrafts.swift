//  ProfileDrafts.swift
//  Studienfinder
//
//  Formularzustände („Entwürfe“) der Profilabschnitte. Jeder Entwurf liest seinen Teil des Profils und schreibt
//  beim Speichern nur diesen Teil zurück; alles andere bleibt unverändert. Unveränderte Einträge werden nicht
//  neu geschrieben, damit Details (z. B. Datumsangaben, Zusatztexte) erhalten bleiben.

import Foundation
import StudienfinderCore

/// Formularzustand eines Profilabschnitts.
protocol ProfileDraft: Equatable, Sendable {
    init(profile: Profile)
    /// Schreibt den Entwurf in das Profil (nur der eigene Abschnitt).
    func apply(to profile: inout Profile)
    /// Weicht der Entwurf schon ohne Bearbeitung vom gespeicherten Profil ab – etwa durch eine beim Öffnen abgeleitete
    /// Antwort oder einen Widerspruch, den das Speichern bereinigt? Dann ist „Speichern“ auch ohne Änderung möglich.
    /// Keine ungesicherte Änderung im Sinne von „Abbrechen“: Zurück ohne Speichern lässt das Profil, wie es war.
    var hasUnsavedAdjustments: Bool { get }
}

extension ProfileDraft {
    var hasUnsavedAdjustments: Bool { false }
}

/// Reihenfolge beim Zurückschreiben von Listen: Einträge, die aus einem Originaleintrag hervorgehen, bleiben an
/// dessen Stelle; neue Einträge kommen ans Ende. So bleibt ein unverändertes Profil auch in der Reihenfolge gleich.
enum ProfileOrdering {
    static func arrange<T: Equatable>(_ items: [(original: T?, value: T)], originalOrder: [T]) -> [T] {
        var used = Set<Int>()
        var positioned: [(key: Int, offset: Int, value: T)] = []
        for (offset, item) in items.enumerated() {
            var key = originalOrder.count + offset
            if let original = item.original,
               let index = originalOrder.indices.first(where: { !used.contains($0) && originalOrder[$0] == original }) {
                used.insert(index)
                key = index
            }
            positioned.append((key, offset, item.value))
        }
        return positioned.sorted { ($0.key, $0.offset) < ($1.key, $1.offset) }.map(\.value)
    }
}

// MARK: - Basisdaten

struct ProfileBasicsDraft: ProfileDraft {
    var birthDate: String?
    /// "female" | "male" | nil
    var sex: String?

    init(profile: Profile) {
        birthDate = profile.birthDate
        sex = profile.sex
    }

    func apply(to profile: inout Profile) {
        profile.birthDate = birthDate
        profile.sex = sex
    }
}

// MARK: - Pflicht-Ausschlussfragen

struct ProfileExclusionsDraft: ProfileDraft {
    /// Antworten zu `ProfileCodedQuestion.exclusions` (Schlüssel = `id`)
    var answers: [String: ProfileAnswer]
    var pregnant: ProfileAnswer
    var breastfeeding: ProfileAnswer

    init(profile: Profile) {
        answers = Dictionary(uniqueKeysWithValues: ProfileCodedQuestion.exclusions.map { ($0.id, $0.answer(in: profile)) })
        pregnant = ProfileAnswer(profile.reproductive.pregnant)
        breastfeeding = ProfileAnswer(profile.reproductive.breastfeeding)
    }

    func answer(for question: ProfileCodedQuestion) -> ProfileAnswer {
        answers[question.id] ?? .unknown
    }

    mutating func setAnswer(_ answer: ProfileAnswer, for question: ProfileCodedQuestion) {
        answers[question.id] = answer
    }

    func apply(to profile: inout Profile) {
        for question in ProfileCodedQuestion.exclusions {
            question.apply(answer(for: question), to: &profile)
        }
        if pregnant != ProfileAnswer(profile.reproductive.pregnant) {
            profile.reproductive.pregnant = pregnant.boolValue
        }
        if breastfeeding != ProfileAnswer(profile.reproductive.breastfeeding) {
            profile.reproductive.breastfeeding = breastfeeding.boolValue
        }
    }

    /// Beantwortete Fragen (ohne „Weiß nicht“) und Anzahl der Fragen, je nach Geschlecht.
    static func progress(in profile: Profile) -> (answered: Int, total: Int) {
        var answers = ProfileCodedQuestion.exclusions.map { $0.answer(in: profile) }
        if profile.sex != "male" {
            answers += [ProfileAnswer(profile.reproductive.pregnant), ProfileAnswer(profile.reproductive.breastfeeding)]
        }
        return (answers.filter { $0 != .unknown }.count, answers.count)
    }
}

// MARK: - Gebärfähigkeit und Wechseljahre

struct ProfileReproductiveDraft: ProfileDraft {
    var childbearingPotential: ProfileAnswer
    var postmenopausal: ProfileAnswer

    init(profile: Profile) {
        childbearingPotential = ProfileAnswer(profile.reproductive.childbearingPotential)
        postmenopausal = ProfileAnswer(profile.reproductive.postmenopausal)
    }

    func apply(to profile: inout Profile) {
        if childbearingPotential != ProfileAnswer(profile.reproductive.childbearingPotential) {
            profile.reproductive.childbearingPotential = childbearingPotential.boolValue
        }
        if postmenopausal != ProfileAnswer(profile.reproductive.postmenopausal) {
            profile.reproductive.postmenopausal = postmenopausal.boolValue
        }
    }
}

// MARK: - Leistungsstatus (ECOG)

struct ProfilePerformanceDraft: ProfileDraft {
    static let scale = "ECOG"

    /// 0–4, nil = keine Angabe
    var ecog: Int?
    var date: String?

    init(profile: Profile) {
        let latest = ProfileScores.latest(Self.scale, in: profile)
        ecog = latest.map { Int($0.value.rounded()) }
        date = latest?.date
    }

    /// Neuer Wert gilt ab heute (das Datum kann danach angepasst werden).
    mutating func setECOG(_ value: Int?) {
        guard value != ecog else { return }
        ecog = value
        date = value == nil ? nil : ProfileDates.today()
    }

    func apply(to profile: inout Profile) {
        ProfileScores.replace(Self.scale, value: ecog.map(Double.init), date: date, in: &profile)
    }
}

/// Lesen und Ersetzen von Skalenwerten (ECOG, ALSFRS-R). Die Formulare verwalten je Skala genau einen Wert.
enum ProfileScores {
    /// Neuester Wert einer Skala (nach Datum, wie die Engine).
    static func latest(_ scale: String, in profile: Profile) -> ProfileScore? {
        profile.scores
            .filter { $0.scale == scale }
            .max { ($0.date ?? "") < ($1.date ?? "") }
    }

    /// Ersetzt alle Werte der Skala durch einen (oder keinen) Wert – nur wenn sich etwas geändert hat.
    static func replace(_ scale: String, value: Double?, date: String?, in profile: inout Profile) {
        let current = latest(scale, in: profile)
        guard current?.value != value || current?.date != date else { return }
        profile.scores.removeAll { $0.scale == scale }
        if let value {
            profile.scores.append(ProfileScore(scale: scale, value: value, date: date))
        }
    }
}

// MARK: - Vollständigkeit

/// Zwei getrennte Bestätigungen (Bauplan 5.7): Erkrankungen und Behandlungen. `apply` schreibt nur Geändertes; ist
/// `completeness` noch nil, gilt der andere Wert als false.
struct ProfileCompletenessDraft: ProfileDraft {
    var conditionsConfirmed: Bool
    var therapiesConfirmed: Bool

    init(profile: Profile) {
        conditionsConfirmed = profile.completeness?.conditions ?? false
        therapiesConfirmed = profile.completeness?.therapies ?? false
    }

    /// Beides bestätigt.
    static func isConfirmed(_ profile: Profile) -> Bool {
        (profile.completeness?.conditions ?? false) && (profile.completeness?.therapies ?? false)
    }

    /// Nur eines von beiden bestätigt.
    static func isPartlyConfirmed(_ profile: Profile) -> Bool {
        (profile.completeness?.conditions ?? false) != (profile.completeness?.therapies ?? false)
    }

    func apply(to profile: inout Profile) {
        let current = profile.completeness ?? Completeness(conditions: false, therapies: false)
        guard current.conditions != conditionsConfirmed || current.therapies != therapiesConfirmed else { return }
        var updated = current
        if current.conditions != conditionsConfirmed { updated.conditions = conditionsConfirmed }
        if current.therapies != therapiesConfirmed { updated.therapies = therapiesConfirmed }
        profile.completeness = updated
    }
}
