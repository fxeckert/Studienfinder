//  TrialPagePresentationTests.swift
//  StudienfinderTests
//
//  Anzeige-Logik der Studie und ihrer Unterseiten aus der Korrektur „Studie und Unterseiten“:
//  - Entfernung mit geschütztem Leerzeichen, damit „ca.“ nicht allein am Zeilenende steht (Befund 1)
//  - weiche Trennstellen im Titel ab AX-Größen, auch in Bindestrich-Wörtern (Befund 4)
//  - „Möglicherweise passend“ ohne doppelte Verneinung (Befund 8)
//  - „Geprüfte Bedingungen“ nur, wenn sie mehr sagen als die Begründung; Registerfelder lesbar (Befund 14)
//  - COPERNICUS mit dem fiktiven Beispiel P1: keine Engine-Notation, EGFR deutsch (Befunde 6 und 9)
//  Nur erfundene Kriterien und das fiktive Beispielprofil P1.

import Foundation
import Testing
import StudienfinderCore
@testable import Studienfinder

@Suite("Studie: Anzeige")
struct TrialPagePresentationTests {
    // MARK: Entfernung

    @Test("Entfernung: geschützte Leerzeichen nach „ca.“ und vor „km“")
    func distanceKeepsTogether() {
        #expect(ResultsFormat.distance(km: 288) == "ca.\u{00A0}288\u{00A0}km")
        #expect(ResultsFormat.distance(km: 0) == "unter\u{00A0}1\u{00A0}km")
        #expect(!ResultsFormat.distance(km: 12).contains(" "))
    }

    // MARK: Titel ab AX

    @Test("Trennstellen auch vor dem Bindestrich: „Ami­vanta­mab-Kom­bi­na­tio­nen“")
    func hyphenatesCompoundParts() {
        let hyphenated = TitleHyphenation.hyphenated("Amivantamab-Kombinationen bei Lungenkrebs (EGFR)")
        let parts = hyphenated.components(separatedBy: " ")
        #expect(parts.count == 4)
        let compound = parts[0].components(separatedBy: "-")
        #expect(compound.count == 2)
        #expect(compound[0].contains(TitleHyphenation.softHyphen), "keine Trennstelle in „Amivantamab“: \(compound[0])")
        #expect(compound[1].contains(TitleHyphenation.softHyphen))
        #expect(hyphenated.replacingOccurrences(of: TitleHyphenation.softHyphen, with: "")
            == "Amivantamab-Kombinationen bei Lungenkrebs (EGFR)")
        #expect(parts[3] == "(EGFR)")
    }

    @Test("Trennstellen: mindestens zwei Buchstaben je Silbe, kurze Wörter bleiben")
    func hyphenationLimits() {
        let hyphenated = TitleHyphenation.hyphenated("Pembrolizumab bei Krebs")
        for syllable in hyphenated.components(separatedBy: " ")[0].components(separatedBy: TitleHyphenation.softHyphen) {
            #expect(syllable.count >= 2, "\(syllable)")
        }
        #expect(TitleHyphenation.hyphenated("bei Krebs") == "bei Krebs")
        #expect(TitleHyphenation.hyphenated("") == "")
    }

    // MARK: Gründe im Kopf

    @Test("„Möglicherweise passend“: ein positiver Satz statt „kein Kriterium sicher nicht erfüllt“")
    func possibleReasonWithoutDoubleNegation() {
        let open = Criterion(id: "I1", type: "inclusion", summaryDe: "ECOG 0 oder 1")
        let met = Criterion(id: "I2", type: "inclusion", summaryDe: "Alter ab 18 Jahren")
        let results = [
            CriterionResult(criterion: open, met: .unknown, unknownCause: .missingInfo),
            CriterionResult(criterion: met, met: .true, unknownCause: nil),
        ]
        let match = TrialMatch(nctId: "NCT09999999", title: "Fiktiv", status: .possiblyEligible, cohort: nil,
                               results: results)
        let lines = DecisiveReasons.lines(for: match, criteria: results.map(CriterionPresentation.init))
        #expect(lines == ["Laut Ihren Angaben sind alle Kriterien erfüllt oder noch offen.", "1 Kriterium ist offen."])
        #expect(lines.allSatisfy { !$0.contains("nicht erfüllt") && !$0.contains("kein") })
    }

    // MARK: Kriterium-Seite

    private func presentation(_ conditions: [Condition], results: [CondResult], met: TV = .true,
                              cause: UnknownCause? = nil, id: String = "I1", category: String = "other",
                              original: String = "Fictional criterion text") -> CriterionPresentation {
        let criterion = Criterion(id: id, type: "inclusion", originalText: original, summaryDe: "Fiktives Kriterium",
                                  category: category, conditions: conditions)
        return CriterionPresentation(CriterionResult(criterion: criterion, met: met, unknownCause: cause,
                                                     conditions: results))
    }

    @Test("Geprüfte Bedingungen: nicht bei einer Bedingung mit demselben Satz wie die Begründung")
    func conditionsHiddenWhenRedundant() {
        let score = Condition(kind: "score", comparator: "le", value: 1, scale: "ECOG")
        let single = presentation([score], results: [CondResult(value: .true, reason: "ECOG 1, gefordert ≤ 1")])
        #expect(single.reasonText == "ECOG 1, gefordert höchstens 1")
        #expect(!single.showsConditionDetails)
    }

    @Test("Geprüfte Bedingungen: ab zwei Bedingungen, bei Annahme oder anderem Text (offener Grund)")
    func conditionsShownWhenInformative() {
        let score = Condition(kind: "score", comparator: "le", value: 1, scale: "ECOG")
        let age = Condition(kind: "age", comparator: "ge", value: 18, unit: "years")
        let two = presentation([score, age], results: [
            CondResult(value: .true, reason: "ECOG 1, gefordert ≤ 1"),
            CondResult(value: .true, reason: "Alter 61 Jahre, gefordert ≥ 18 Jahre"),
        ])
        #expect(two.showsConditionDetails)

        let assumed = presentation([score], results: [
            CondResult(value: .true, reason: "ECOG 1, gefordert ≤ 1", assumed: true),
        ])
        #expect(assumed.showsConditionDetails)

        let open = presentation([score], results: [
            CondResult(value: .unknown, reason: "ECOG: kein Wert im Profil", missing: "ECOG"),
        ], met: .unknown, cause: .missingInfo)
        #expect(open.reasonText != open.conditions[0].text)
        #expect(open.showsConditionDetails)

        let none = presentation([], results: [])
        #expect(!none.showsConditionDetails)
    }

    @Test("Registerfeld Alter: lesbarer Wert statt Platzhalter „Registry: …“")
    func registryAge() throws {
        let age = Condition(kind: "age", comparator: "ge", value: 18, unit: "years")
        let fromPlaceholder = presentation([age], results: [], id: "S1", category: "demographics",
                                           original: "Registry: minimum_age")
        let field = try #require(fromPlaceholder.registryField)
        #expect(field.text == "Mindestalter: 18 Jahre")
        #expect(!field.isEnglish)

        let between = Condition(kind: "age", comparator: "between", value: 18, valueHigh: 75, unit: "years")
        let range = presentation([between], results: [], id: "S1", category: "demographics", original: "")
        #expect(range.registryField?.text == "Alter: 18 bis 75 Jahre")
    }

    @Test("Registerfeld Geschlecht und echter Feldtext; Kriterien aus dem Kriterientext ohne Registerfeld")
    func registrySexAndText() {
        let sex = Condition(kind: "sex", values: ["female"])
        let female = presentation([sex], results: [], id: "S2", category: "demographics",
                                  original: "Registry: sex")
        #expect(female.registryField?.text == "Geschlecht: nur Frauen")
        #expect(female.registryField?.isEnglish == false)

        let text = presentation([sex], results: [], id: "S2", category: "demographics", original: "FEMALE")
        #expect(text.registryField?.text == "FEMALE")
        #expect(text.registryField?.isEnglish == true)

        let ordinary = presentation([sex], results: [], id: "I4", category: "demographics", original: "Women only")
        #expect(ordinary.registryField == nil)
    }
}

@MainActor
@Suite("Studie: COPERNICUS mit P1")
final class TrialPageExampleTests {
    private let directory = FileManager.default.temporaryDirectory
        .appending(path: "TrialPageExampleTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    deinit {
        try? FileManager.default.removeItem(at: directory)
    }

    @Test("Begründungen ohne Engine-Notation, EGFR mit deutschem Befund")
    func copernicusReasonsGerman() async throws {
        let model = AppModel.makeForTesting(directory: directory)
        await model.start()
        try #require(model.catalog != nil, "Start-Snapshot lädt nicht")
        let example = try #require(model.examples.first { $0.id == "P1-nsclc-egfr" })
        await model.completeOnboarding(example: example)
        let match = try #require(model.match(for: "NCT06667076"))
        let criteria = match.results.map(CriterionPresentation.init)
        // Begründungen der Engine; offene Gründe nennen fehlende Angaben (Schlüssel der Fragen, siehe openIssues).
        let texts = criteria.flatMap { $0.conditions.map(\.text) + ($0.openReason == nil ? [$0.reasonText] : []) }
        #expect(!texts.isEmpty)
        for text in texts {
            #expect(!text.contains(where: { "≤≥≈≠×".contains($0) }), "\(text)")
            #expect(!text.contains("ONG") && !text.contains("UNG"), "\(text)")
            #expect(text.range(of: #"\b\d{4}-\d{2}-\d{2}\b"#, options: .regularExpression) == nil, "\(text)")
        }
        let egfr = texts.filter { $0.hasPrefix("EGFR") }
        #expect(!egfr.isEmpty, "keine EGFR-Begründung")
        for text in egfr {
            #expect(!text.contains(" or "), "englisches Label: \(text)")
            #expect(!text.contains("mutated"), "englischer Befund: \(text)")
        }
    }
}
