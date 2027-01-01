//  Prüfmodul: dieselbe Engine, dazu die Konformitätssuite. Wird nicht ausgeliefert.

#if canImport(FoundationEssentials)
import FoundationEssentials
#else
import Foundation
#endif
import StudienfinderConformance
import StudienfinderCore
import WasmBridge

enum Files {
    nonisolated(unsafe) static var byName: [String: Data] = [:]
}

func report() -> JSONValue {
    do {
        let report = try ConformanceRunner.run(ConformanceRunner.Context { name in
            guard let data = Files.byName[name] else { throw ConformanceError.missingFile(name) }
            return data
        })
        return .object([
            "passed": .number(Double(report.passed)),
            "total": .number(Double(report.total)),
            "categories": .array(report.categories.map {
                .object(["name": .string($0.name), "passed": .number(Double($0.passed)), "total": .number(Double($0.total))])
            }),
            "summary": .string(report.summary()),
        ])
    } catch {
        return .object(["error": .string("\(error)")])
    }
}

#if arch(wasm32)
@_expose(wasm, "sf_suite_add")
@_cdecl("sf_suite_add")
public func sfSuiteAdd(_ name: UnsafeRawPointer, _ nameCount: Int32, _ pointer: UnsafeRawPointer, _ count: Int32) {
    Files.byName[String(decoding: Bridge.input(name, nameCount), as: UTF8.self)] = Bridge.input(pointer, count)
}

@_expose(wasm, "sf_suite_run")
@_cdecl("sf_suite_run")
public func sfSuiteRun() -> UnsafeMutableRawPointer? {
    (try? StudienfinderJSON.encoder().encode(report())).map { Bridge.output($0) }
}
#endif
