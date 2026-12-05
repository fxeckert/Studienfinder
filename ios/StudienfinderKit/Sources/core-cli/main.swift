import Foundation
import StudienfinderConformance
import StudienfinderCore

// core-cli – Werkzeug für die Swift-Engine.
//
//   core-cli conformance [--dir <conformance/>] [--max-failures N]
//       Führt alle Konformitätsfälle aus (match, ranking, criterion, unit). Exit-Code 0 nur bei 100 %.
//   core-cli match --trials <trials.json|pack.json> --profile <profile.json> [--ref YYYY-MM-DD] [--no-downgrade] [--unranked]
//       Gibt die Ergebnisse als JSON in der Form von match-cases.json "expected" aus (nach rank sortiert).
//   core-cli bench [--dir <conformance/>] [--profile <profile.json>] [--iterations N]
//       Misst 1 Profil × alle Studien aus conformance/trials.json × N Durchläufe (Standard 100). Mit `-c release` bauen.

let usage = """
    Verwendung:
      core-cli conformance [--dir <Pfad zu conformance/>] [--max-failures N]
      core-cli match --trials <trials.json|pack.json> --profile <profile.json> [--ref YYYY-MM-DD] [--no-downgrade] [--unranked]
      core-cli bench [--dir <Pfad zu conformance/>] [--profile <profile.json>] [--iterations N]
    """

func fail(_ message: String, code: Int32 = 2) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(code)
}

func option(_ args: [String], _ name: String) -> String? {
    guard let i = args.firstIndex(of: name) else { return nil }
    guard i + 1 < args.count else { fail("\(name) braucht einen Wert\n\(usage)") }
    return args[i + 1]
}

func fileURL(_ path: String) -> URL {
    URL(fileURLWithPath: (path as NSString).expandingTildeInPath,
        relativeTo: URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)).standardizedFileURL
}

func conformanceDirectory(_ args: [String]) -> URL {
    if let d = option(args, "--dir") { return fileURL(d) }
    if let found = ConformanceRunner.locateDirectory(from: URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
        ?? ConformanceRunner.locateDirectory(from: URL(fileURLWithPath: #filePath)) {
        return found
    }
    fail("conformance/ nicht gefunden – bitte --dir angeben")
}

let args = Array(CommandLine.arguments.dropFirst())
guard let command = args.first else { fail(usage) }

switch command {
case "conformance":
    let dir = conformanceDirectory(args)
    let maxFailures = option(args, "--max-failures").flatMap(Int.init) ?? 10
    let start = Date()
    do {
        let report = try ConformanceRunner.run(directory: dir)
        print("Konformität Python ↔ Swift (\(dir.path))")
        print(report.summary(maxFailures: maxFailures))
        print(String(format: "Laufzeit: %.2f s", Date().timeIntervalSince(start)))
        exit(report.allPassed ? 0 : 1)
    } catch {
        fail("Fehler: \(error)", code: 2)
    }

case "match":
    guard let trialsPath = option(args, "--trials"), let profilePath = option(args, "--profile") else { fail(usage) }
    let ref: CalendarDate
    if let r = option(args, "--ref") {
        guard let d = CalendarDate(iso: r) else { fail("--ref muss YYYY-MM-DD sein") }
        ref = d
    } else {
        ref = CalendarDate.today()
    }
    do {
        let trials = try StudienfinderJSON.decodeTrials(from: Data(contentsOf: fileURL(trialsPath)))
        let profile = try StudienfinderJSON.decodeProfile(from: Data(contentsOf: fileURL(profilePath)))
        let downgrade = !args.contains("--no-downgrade")
        var matches = trials.map { MatchingEngine.match(profile: profile, trial: $0, refDate: ref, downgradeUnreviewed: downgrade) }
        if !args.contains("--unranked") { matches = MatchingEngine.rank(matches) }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(JSONValue.array(matches.map { ConformanceRunner.serialize($0) }))
        FileHandle.standardOutput.write(data)
        FileHandle.standardOutput.write(Data("\n".utf8))
    } catch {
        fail("Fehler: \(error)", code: 2)
    }

case "bench":
    let dir = conformanceDirectory(args)
    let iterations = option(args, "--iterations").flatMap(Int.init) ?? 100
    do {
        let trials = try StudienfinderJSON.decodeTrials(from: Data(contentsOf: dir.appendingPathComponent("trials.json")))
        let profileURL = option(args, "--profile").map(fileURL) ?? dir.appendingPathComponent("profiles/P1-nsclc-egfr.json")
        let profile = try StudienfinderJSON.decodeProfile(from: Data(contentsOf: profileURL))
        let ref = CalendarDate(year: 2026, month: 12, day: 4)
        var checksum = 0
        _ = MatchingEngine.matchAll(profile: profile, trials: trials, refDate: ref)  // Aufwärmen
        let clock = ContinuousClock()
        let elapsed = clock.measure {
            for _ in 0..<iterations {
                let ranked = MatchingEngine.matchAll(profile: profile, trials: trials, refDate: ref)
                checksum &+= ranked.reduce(0) { $0 &+ $1.results.count &+ $1.status.order }
            }
        }
        let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
        print("1 Profil (\(profile.id)) × \(trials.count) Studien × \(iterations) Durchläufe (match + rank)")
        print(String(format: "Gesamt: %.3f s, je Durchlauf: %.3f ms, je Studie: %.1f µs (Prüfsumme %d)",
                     seconds, seconds / Double(max(iterations, 1)) * 1e3,
                     seconds / Double(max(iterations * trials.count, 1)) * 1e6, checksum))
    } catch {
        fail("Fehler: \(error)", code: 2)
    }

case "-h", "--help", "help":
    print(usage)

default:
    fail("Unbekannter Befehl \(command)\n\(usage)")
}
