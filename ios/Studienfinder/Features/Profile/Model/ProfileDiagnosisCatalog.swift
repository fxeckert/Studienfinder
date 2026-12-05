//  ProfileDiagnosisCatalog.swift
//  Studienfinder
//
//  Kuratierte Diagnosenliste (eigene, laienverständliche Namen + ICD-10-GM-Code; keine BfArM-Texte),
//  Gewebearten, Stadien, Metastasen-Orte und Fragen zum Krankheitsverlauf für die geführten Formulare.

import Foundation
import StudienfinderCore

// MARK: - Erkrankungsart der geführten Formulare

/// Welches Formular die Grunderkrankung beschreibt.
enum ProfileDiseaseKind: String, CaseIterable, Identifiable, Hashable, Sendable {
    case lungCancer
    case breastCancer
    case als
    case other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lungCancer: "Lungenkrebs"
        case .breastCancer: "Brustkrebs"
        case .als: "ALS (Amyotrophe Lateralsklerose)"
        case .other: "Andere Erkrankung"
        }
    }

    var detail: String {
        switch self {
        case .lungCancer: "Geführte Fragen zu Gewebeart, Stadium und Biomarkern"
        case .breastCancer: "Geführte Fragen zu Hormonrezeptoren, HER2 und Stadium"
        case .als: "Geführte Fragen zu Beginn, ALSFRS-R und Hilfsmitteln"
        case .other: "Auswahl aus einer Liste häufiger Erkrankungen"
        }
    }

    /// Erkennung an den Codes der Grunderkrankung.
    static func detect(_ condition: ProfileCondition) -> ProfileDiseaseKind {
        if ProfileICD.condition(condition, hasAnyPrefix: ["C34"]) { return .lungCancer }
        if ProfileICD.condition(condition, hasAnyPrefix: ["C50"]) { return .breastCancer }
        let isALS = ProfileICD.condition(condition, hasAnyPrefix: ["G12.2"])
            || condition.codes.contains { $0.system == ProfileICD.orphaSystem && $0.code.replacingOccurrences(of: "ORPHA:", with: "") == "803" }
        return isALS ? .als : .other
    }

    /// Standardcodes einer neu angelegten Grunderkrankung (bei `.other` aus der Diagnosenliste).
    var defaultCodes: [Code] {
        switch self {
        case .lungCancer: [ProfileICD.code("C34.9")]
        case .breastCancer: [ProfileICD.code("C50.9")]
        case .als: [ProfileICD.code("G12.2"), Code(system: ProfileICD.orphaSystem, code: "803")]
        case .other: []
        }
    }

    /// Code-Präfix, an dem eine vorhandene Grunderkrankung dieser Art erkannt wird.
    var codePrefix: String? {
        switch self {
        case .lungCancer: "C34"
        case .breastCancer: "C50"
        case .als: "G12.2"
        case .other: nil
        }
    }
}

/// Grobe Art einer Erkrankung: bestimmt, welche Fragen (Gewebeart, Stadium, Verlauf) sinnvoll sind.
enum ProfileTumorKind: Hashable, Sendable {
    case solidTumor
    case hematologic
    case nonCancer
}

// MARK: - Kuratierte Diagnosenliste

/// Eintrag der kuratierten Diagnosenliste.
struct ProfileDiagnosisEntry: Identifiable, Hashable, Sendable {
    /// ICD-10-GM-Code
    let code: String
    /// Eigener, laienverständlicher Name
    let name: String
    let kind: ProfileTumorKind
    /// Weitere Suchbegriffe (Fachbegriffe, Abkürzungen)
    let keywords: [String]

    var id: String { code }

    /// Führt diese Diagnose zu einem geführten Formular?
    var guidedKind: ProfileDiseaseKind? {
        switch code {
        case "C34.9": .lungCancer
        case "C50.9": .breastCancer
        case "G12.2": .als
        default: nil
        }
    }

    func matches(_ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return true }
        return name.localizedStandardContains(needle)
            || code.localizedStandardContains(needle)
            || keywords.contains { $0.localizedStandardContains(needle) }
    }
}

enum ProfileDiagnosisCatalog {
    private static func solid(_ code: String, _ name: String, _ keywords: [String] = []) -> ProfileDiagnosisEntry {
        ProfileDiagnosisEntry(code: code, name: name, kind: .solidTumor, keywords: keywords)
    }

    private static func blood(_ code: String, _ name: String, _ keywords: [String] = []) -> ProfileDiagnosisEntry {
        ProfileDiagnosisEntry(code: code, name: name, kind: .hematologic, keywords: keywords)
    }

    private static func other(_ code: String, _ name: String, _ keywords: [String] = []) -> ProfileDiagnosisEntry {
        ProfileDiagnosisEntry(code: code, name: name, kind: .nonCancer, keywords: keywords)
    }

    /// Häufige Erkrankungen, nach Gruppen. Die Namen sind eigene Formulierungen, die Codes stammen aus der ICD-10-GM.
    static let groups: [(title: String, entries: [ProfileDiagnosisEntry])] = [
        ("Krebserkrankungen", [
            solid("C34.9", "Lungenkrebs", ["Bronchialkarzinom", "Lungenkarzinom", "NSCLC", "SCLC"]),
            solid("C50.9", "Brustkrebs", ["Mammakarzinom"]),
            solid("C18.9", "Darmkrebs (Dickdarm)", ["Kolonkarzinom", "kolorektal"]),
            solid("C20", "Enddarmkrebs", ["Rektumkarzinom", "kolorektal"]),
            solid("C25.9", "Bauchspeicheldrüsenkrebs", ["Pankreaskarzinom"]),
            solid("C16.9", "Magenkrebs", ["Magenkarzinom"]),
            solid("C15.9", "Speiseröhrenkrebs", ["Ösophaguskarzinom"]),
            solid("C22.0", "Leberkrebs (Leberzellkrebs)", ["HCC", "hepatozellulär"]),
            solid("C22.1", "Gallengangskrebs in der Leber", ["Cholangiokarzinom"]),
            solid("C61", "Prostatakrebs", ["Prostatakarzinom"]),
            solid("C67.9", "Blasenkrebs", ["Harnblasenkarzinom", "Urothelkarzinom"]),
            solid("C64", "Nierenkrebs", ["Nierenzellkarzinom"]),
            solid("C56", "Eierstockkrebs", ["Ovarialkarzinom"]),
            solid("C53.9", "Gebärmutterhalskrebs", ["Zervixkarzinom"]),
            solid("C54.1", "Krebs der Gebärmutterschleimhaut", ["Endometriumkarzinom", "Gebärmutterkrebs"]),
            solid("C43.9", "Schwarzer Hautkrebs (Melanom)", ["Melanom"]),
            solid("C71.9", "Hirntumor (z. B. Gliom, Glioblastom)", ["Glioblastom", "Gliom"]),
            solid("C73", "Schilddrüsenkrebs", ["Schilddrüsenkarzinom"]),
            solid("C62.9", "Hodenkrebs", ["Hodentumor", "Keimzelltumor"]),
            solid("C49.9", "Weichteilsarkom", ["Sarkom"]),
            solid("C45.0", "Rippenfellkrebs (Pleuramesotheliom)", ["Mesotheliom"]),
            solid("C32.9", "Kehlkopfkrebs", ["Larynxkarzinom", "Kopf-Hals"]),
            solid("C14.0", "Rachenkrebs", ["Pharynxkarzinom", "Kopf-Hals"]),
            solid("C06.9", "Mundhöhlenkrebs", ["Kopf-Hals"]),
        ]),
        ("Blut und Lymphsystem", [
            blood("C90.00", "Multiples Myelom", ["Plasmozytom"]),
            blood("C92.00", "Akute myeloische Leukämie (AML)", ["AML", "Leukämie"]),
            blood("C91.10", "Chronische lymphatische Leukämie (CLL)", ["CLL", "Leukämie"]),
            blood("C81.9", "Hodgkin-Lymphom", ["Morbus Hodgkin", "Lymphom"]),
            blood("C83.3", "Diffus großzelliges B-Zell-Lymphom (DLBCL)", ["DLBCL", "Non-Hodgkin", "Lymphom"]),
            blood("C82.9", "Follikuläres Lymphom", ["Non-Hodgkin", "Lymphom"]),
            blood("D46.9", "Myelodysplastisches Syndrom (MDS)", ["MDS"]),
        ]),
        ("Nervensystem", [
            other("G12.2", "ALS (Amyotrophe Lateralsklerose)", ["Motoneuronerkrankung", "ALS"]),
            other("G35.9", "Multiple Sklerose (MS)", ["MS"]),
            other("G20.90", "Parkinson-Krankheit", ["Morbus Parkinson"]),
            other("G30.9", "Alzheimer-Krankheit", ["Demenz"]),
            other("F03", "Demenz", ["Gedächtnis"]),
            other("G40.9", "Epilepsie", ["Krampfanfälle"]),
            other("G70.00", "Myasthenia gravis", ["Myasthenie"]),
            other("G12.1", "Spinale Muskelatrophie (SMA)", ["SMA"]),
            other("G10", "Huntington-Krankheit", ["Chorea Huntington"]),
            other("G43.9", "Migräne", ["Kopfschmerz"]),
            other("I63.9", "Schlaganfall (Hirninfarkt)", ["Apoplex", "Stroke"]),
        ]),
        ("Herz, Kreislauf und Stoffwechsel", [
            other("I10.90", "Bluthochdruck", ["Hypertonie"]),
            other("I50.9", "Herzschwäche (Herzinsuffizienz)", ["Herzinsuffizienz"]),
            other("I25.9", "Koronare Herzkrankheit (KHK)", ["KHK", "Angina"]),
            other("I25.29", "Früherer Herzinfarkt", ["Myokardinfarkt"]),
            other("I48.9", "Vorhofflimmern", ["Herzrhythmusstörung"]),
            other("E10.90", "Diabetes Typ 1", ["Zuckerkrankheit"]),
            other("E11.90", "Diabetes Typ 2", ["Zuckerkrankheit"]),
            other("E03.9", "Schilddrüsenunterfunktion", ["Hypothyreose"]),
            other("E78.0", "Erhöhtes Cholesterin", ["Hypercholesterinämie", "Fettstoffwechsel"]),
        ]),
        ("Weitere Erkrankungen", [
            other("J44.99", "COPD (chronische Lungenerkrankung)", ["COPD", "Bronchitis"]),
            other("J45.9", "Asthma", []),
            other("J84.1", "Lungenfibrose", ["interstitielle Lungenerkrankung", "Fibrose"]),
            other("E84.9", "Mukoviszidose (zystische Fibrose)", ["CF"]),
            other("M06.99", "Rheumatoide Arthritis", ["Rheuma"]),
            other("M32.9", "Lupus (systemischer Lupus erythematodes)", ["SLE"]),
            other("K50.9", "Morbus Crohn", ["CED", "Darmentzündung"]),
            other("K51.9", "Colitis ulcerosa", ["CED", "Darmentzündung"]),
            other("L40.0", "Schuppenflechte (Psoriasis)", ["Psoriasis"]),
            other("L20.9", "Neurodermitis", ["atopische Dermatitis", "Ekzem"]),
            other("N18.9", "Chronische Nierenerkrankung", ["Niereninsuffizienz"]),
            other("K74.6", "Leberzirrhose", ["Zirrhose"]),
            other("F32.9", "Depression", []),
        ]),
    ]

    static let entries: [ProfileDiagnosisEntry] = groups.flatMap(\.entries)

    /// Eintrag zu einem Code: exakt oder über die Kategorie (C50.4 → Brustkrebs).
    static func entry(forCode code: String) -> ProfileDiagnosisEntry? {
        let value = ProfileICD.normalized(code)
        if let exact = entries.first(where: { ProfileICD.normalized($0.code) == value }) { return exact }
        let category = String(value.prefix(3))
        let candidates = entries.filter { ProfileICD.normalized($0.code).hasPrefix(category) }
        return candidates.count == 1 ? candidates.first : nil
    }

    /// Art der Erkrankung zu einem Code (Kapitel C = Krebs, D46 = MDS; C81–C96 = Blut/Lymphsystem).
    static func tumorKind(forCode code: String) -> ProfileTumorKind {
        if let entry = entry(forCode: code) { return entry.kind }
        let category = String(ProfileICD.normalized(code).prefix(3))
        if (category >= "C81" && category <= "C96") || category == "D46" { return .hematologic }
        if category.hasPrefix("C") { return .solidTumor }
        return .nonCancer
    }
}

// MARK: - Lungenkrebs: Typ und Gewebeart

enum ProfileLungCancerType: String, CaseIterable, Identifiable, Hashable, Sendable {
    case nonSmallCell
    case smallCell
    case otherTumor
    case unknown

    var id: String { rawValue }

    var title: String {
        switch self {
        case .nonSmallCell: "Nicht-kleinzellig (NSCLC)"
        case .smallCell: "Kleinzellig (SCLC)"
        case .otherTumor: "Anderer Lungentumor"
        case .unknown: "Weiß nicht"
        }
    }

    var detail: String? {
        switch self {
        case .nonSmallCell: "Die häufigste Form, z. B. Adenokarzinom oder Plattenepithelkarzinom"
        case .smallCell: nil
        case .otherTumor: "Zum Beispiel Karzinoid (neuroendokriner Tumor)"
        case .unknown: nil
        }
    }

    static func from(histology: String?) -> ProfileLungCancerType {
        guard let histology else { return .unknown }
        if histology == "small_cell_carcinoma" { return .smallCell }
        if ProfileHistology.lungNonSmallCell.contains(histology) { return .nonSmallCell }
        return .otherTumor
    }
}

/// Gewebearten (eigene Kategorien der Engine statt ICD-O-3) mit deutschen Namen aus `Terminology.histologyDE`.
enum ProfileHistology {
    static let lungNonSmallCell = [
        "adenocarcinoma", "squamous_cell_carcinoma", "adenosquamous_carcinoma", "large_cell_carcinoma",
        "large_cell_neuroendocrine_carcinoma", "sarcomatoid_carcinoma", "non_small_cell_carcinoma_nos",
    ]
    static let lungOther = [
        "neuroendocrine_tumor", "neuroendocrine_carcinoma", "mixed_neuroendocrine_non_neuroendocrine", "other",
    ]
    static let breast = ["ductal_carcinoma", "lobular_carcinoma", "other"]
    /// Alle Werte, die ein Profil tragen darf (ohne Gruppen wie „non_squamous“).
    static var all: [String] { Terminology.profileHistologyValues }

    /// Anzeigename mit großem Anfangsbuchstaben.
    static func name(_ value: String) -> String {
        if value == "non_small_cell_carcinoma_nos" {
            return "Nicht-kleinzellig, Untertyp nicht bekannt oder nicht näher bezeichnet"
        }
        let name = Terminology.histologyDE[value] ?? value
        return name.prefix(1).uppercased() + name.dropFirst()
    }
}

// MARK: - Stadien (UICC/AJCC)

enum ProfileStages {
    static let system = "UICC_AJCC"
    static let lung = ["IA1", "IA2", "IA3", "IB", "IIA", "IIB", "IIIA", "IIIB", "IIIC", "IVA", "IVB"]
    static let breast = ["0", "IA", "IB", "IIA", "IIB", "IIIA", "IIIB", "IIIC", "IV"]
    static let generic = ["I", "IA", "IB", "II", "IIA", "IIB", "IIC", "III", "IIIA", "IIIB", "IIIC", "IV", "IVA", "IVB", "IVC"]

    static func options(for kind: ProfileDiseaseKind) -> [String] {
        switch kind {
        case .lungCancer: lung
        case .breastCancer: breast
        case .als: []
        case .other: generic
        }
    }
}

// MARK: - Metastasen-Orte

/// Ort einer Fernmetastase; gespeichert als eigene, bestätigte Diagnose (ICD-10-GM C77–C79).
struct ProfileMetastasisSite: Identifiable, Hashable, Sendable {
    let code: String
    let name: String
    /// Bezeichnung des Profileintrags
    let label: String

    var id: String { code }

    func matches(_ condition: ProfileCondition) -> Bool {
        !ProfileICD.isPrimary(condition) && ProfileICD.condition(condition, hasAnyPrefix: [code])
    }

    /// Hirnmetastasen fehlen hier bewusst: Sie sind eine Pflichtfrage mit Ja/Nein/Weiß nicht.
    static let all: [ProfileMetastasisSite] = [
        ProfileMetastasisSite(code: "C79.5", name: "Knochen", label: "Knochenmetastasen"),
        ProfileMetastasisSite(code: "C78.7", name: "Leber", label: "Lebermetastasen"),
        ProfileMetastasisSite(code: "C78.0", name: "Lunge", label: "Lungenmetastasen"),
        ProfileMetastasisSite(code: "C78.2", name: "Rippenfell (Pleura)", label: "Pleurametastasen"),
        ProfileMetastasisSite(code: "C79.7", name: "Nebenniere", label: "Nebennierenmetastasen"),
        ProfileMetastasisSite(code: "C77.9", name: "Entfernte Lymphknoten", label: "Lymphknotenmetastasen"),
        ProfileMetastasisSite(code: "C78.6", name: "Bauchfell", label: "Bauchfellmetastasen"),
        ProfileMetastasisSite(code: "C79.2", name: "Haut", label: "Hautmetastasen"),
    ]
}

// MARK: - Krankheitsverlauf (disease_status)

/// Frage zu einem Krankheitsstatus der Grunderkrankung (`disease_status`-Schlüssel der Engine).
struct ProfileStatusQuestion: Identifiable, Hashable, Sendable {
    let key: String
    let question: String
    let help: String?

    var id: String { key }

    static let metastatic = ProfileStatusQuestion(
        key: "metastatic", question: "Hat der Krebs in andere Organe gestreut (Fernmetastasen)?", help: nil)
    static let locallyAdvanced = ProfileStatusQuestion(
        key: "locally_advanced",
        question: "Ist der Tumor lokal fortgeschritten?",
        help: "Das heißt: in Nachbargewebe oder nahe Lymphknoten gewachsen, aber ohne Fernmetastasen.")
    static let unresectable = ProfileStatusQuestion(
        key: "unresectable", question: "Ist der Tumor nach ärztlicher Einschätzung nicht operabel?", help: nil)
    static let recurrent = ProfileStatusQuestion(
        key: "recurrent_or_relapsed", question: "Ist die Erkrankung nach einer Behandlung zurückgekehrt (Rückfall)?", help: nil)
    static let progressive = ProfileStatusQuestion(
        key: "progressive",
        question: "Ist die Erkrankung zuletzt fortgeschritten?",
        help: "Zum Beispiel gewachsen oder mit neuen Herden in der letzten Untersuchung.")
    static let measurable = ProfileStatusQuestion(
        key: "measurable_disease",
        question: "Gibt es in der Bildgebung messbare Tumorherde?",
        help: "Im Arztbrief steht dann oft „messbar nach RECIST“.")
    static let newlyDiagnosed = ProfileStatusQuestion(
        key: "newly_diagnosed", question: "Ist die Diagnose neu und noch unbehandelt?", help: nil)
    static let refractory = ProfileStatusQuestion(
        key: "refractory", question: "Hat die Erkrankung auf die letzte Behandlung nicht angesprochen?", help: nil)
    static let inRemission = ProfileStatusQuestion(
        key: "in_remission", question: "Ist die Erkrankung derzeit in Remission (keine Krankheitszeichen)?", help: nil)

    static let solidTumor: [ProfileStatusQuestion] = [
        metastatic, locallyAdvanced, unresectable, recurrent, progressive, measurable, newlyDiagnosed,
    ]
    static let hematologic: [ProfileStatusQuestion] = [newlyDiagnosed, recurrent, refractory, inRemission]

    static func questions(for kind: ProfileTumorKind) -> [ProfileStatusQuestion] {
        switch kind {
        case .solidTumor: solidTumor
        case .hematologic: hematologic
        case .nonCancer: []
        }
    }

    /// Alle Schlüssel, die die Formulare verwalten (andere bleiben unverändert erhalten).
    static let managedKeys: Set<String> = Set((solidTumor + hematologic).map(\.key))
}
