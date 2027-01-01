//  Auszulieferndes Modul: Studienpakete aufnehmen und ein Profil abgleichen, wie `AppModel` in der App.
//  Das Modul hat keinen Zugriff auf Netz oder Dateien. Alles, was es sieht, übergibt die Seite.

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import StudienfinderCore
import WasmBridge

enum Catalog {
    nonisolated(unsafe) static var trials: [TrialEntry] = []
}

/// Entfernung zu jedem Zentrum in Deutschland, in der Reihenfolge des Studienpakets. Gerundet wie `NearestSite`.
func distances(_ trial: TrialEntry, from profile: Profile) -> JSONValue {
    .array(trial.sitesDe.map { site in
        guard let home = profile.home, let lat = site.lat, let lon = site.lon else { return .null }
        let km = MatchingEngine.haversineKm(lat1: home.lat, lon1: home.lon, lat2: lat, lon2: lon)
        return .number(km.rounded(.toNearestOrEven))
    })
}

func criterion(_ result: CriterionResult) -> JSONValue {
    .object([
        "id": .string(result.criterion.id),
        "met": .string(result.met.rawValue),
        "cause": result.unknownCause.map { .string($0.rawValue) } ?? .null,
        "core": result.core.map { .string($0.rawValue) } ?? .null,
        "missing": .array(result.missing.map { .string($0) }),
        "conditions": .array(result.conditions.map { condition in
            .object([
                "value": .string(condition.value.rawValue),
                "reason": .string(condition.reason),
                "assumed": .bool(condition.assumed),
            ])
        }),
    ])
}

func row(_ match: TrialMatch, trial: TrialEntry, profile: Profile, details: Bool) -> JSONValue {
    var fields: [String: JSONValue] = [
        "nct_id": .string(match.nctId),
        "status": .string(match.status.rawValue),
        "status_de": .string(match.status.labelDE),
        "note": match.relevanceNote.map { .string($0) } ?? .null,
        "city": match.nearestSite.map { .string($0.city) } ?? .null,
        "km": match.nearestSite.map { .number(Double($0.km)) } ?? .null,
    ]
    if details {
        fields["cohort"] = match.cohort.map { .string($0) } ?? .null
        fields["areas"] = .array(MatchingEngine.trialAreas(trial).sorted().map { .string($0) })
        fields["sites_km"] = distances(trial, from: profile)
        fields["criteria"] = .array(match.results.map(criterion))
    }
    return .object(fields)
}

#if arch(wasm32)
/// Nimmt ein entpacktes Studienpaket auf. Ergebnis: Zahl der Studien darin oder -1, wenn es nicht lesbar ist.
@_expose(wasm, "sf_add_pack")
@_cdecl("sf_add_pack")
public func sfAddPack(_ pointer: UnsafeRawPointer, _ count: Int32) -> Int32 {
    guard let pack = try? StudienfinderJSON.decoder().decode(TrialPack.self, from: Bridge.input(pointer, count)) else { return -1 }
    Catalog.trials += pack.trials
    return Int32(pack.trials.count)
}

/// Gleicht ein Profil mit allen Studien ab. Ergebnis: sortierte Liste als JSON oder nil, wenn das Profil nicht lesbar ist.
@_expose(wasm, "sf_match")
@_cdecl("sf_match")
public func sfMatch(
    _ pointer: UnsafeRawPointer, _ count: Int32, _ year: Int32, _ month: Int32, _ day: Int32, _ details: Int32
) -> UnsafeMutableRawPointer? {
    guard let profile = try? StudienfinderJSON.decodeProfile(from: Bridge.input(pointer, count)) else { return nil }
    let refDate = CalendarDate(year: Int(year), month: Int(month), day: Int(day))
    let trials = Dictionary(Catalog.trials.map { ($0.nctId, $0) }, uniquingKeysWith: { first, _ in first })
    let matches = MatchingEngine.rank(
        Catalog.trials.map { MatchingEngine.match(profile: profile, trial: $0, refDate: refDate, downgradeUnreviewed: true) }
    )
    let list = JSONValue.array(matches.compactMap { match in
        trials[match.nctId].map { row(match, trial: $0, profile: profile, details: details != 0) }
    })
    guard let data = try? StudienfinderJSON.encoder().encode(list) else { return nil }
    return Bridge.output(data)
}
#endif
