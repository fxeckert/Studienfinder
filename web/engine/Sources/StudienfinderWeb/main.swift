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

func row(_ match: TrialMatch, details: Bool) -> JSONValue {
    var fields: [String: JSONValue] = [
        "nct_id": .string(match.nctId),
        "title": .string(match.title),
        "status": .string(match.status.rawValue),
        "status_de": .string(match.status.labelDE),
        "note": match.relevanceNote.map { .string($0) } ?? .null,
        "city": match.nearestSite.map { .string($0.city) } ?? .null,
        "km": match.nearestSite.map { .number(Double($0.km)) } ?? .null,
    ]
    if details {
        fields["criteria"] = .array(match.results.map { result in
            .object([
                "summary_de": .string(result.criterion.summaryDe),
                "exclusion": .bool(result.criterion.type != "inclusion"),
                "met_de": .string(result.met.labelDE),
                "reasons": .array(result.conditions.map { .string($0.reason) }),
            ])
        })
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
    let matches = MatchingEngine.rank(
        Catalog.trials.map { MatchingEngine.match(profile: profile, trial: $0, refDate: refDate, downgradeUnreviewed: true) }
    )
    let list = JSONValue.array(matches.map { row($0, details: details != 0) })
    guard let data = try? StudienfinderJSON.encoder().encode(list) else { return nil }
    return Bridge.output(data)
}
#endif
