//  ProfileTherapyCatalog.swift
//  Studienfinder
//
//  Therapieklassen in Laiensprache (Schlüssel aus `Terminology.therapyClasses`) und eine kuratierte Wirkstoffliste
//  je Klasse (INN klein geschrieben wie in den Fixtures, deutscher Anzeigename, ATC-Code der amtlichen ATC-GM).

import Foundation
import StudienfinderCore

struct ProfileTherapyClass: Identifiable, Hashable, Sendable {
    enum Group: String, CaseIterable, Hashable, Sendable {
        case cancerDrugs = "Medikamente gegen Krebs"
        case procedures = "Eingriffe und Verfahren"
        case otherDrugs = "Weitere Medikamente"
    }

    /// Schlüssel aus `Terminology.therapyClasses`
    let key: String
    let title: String
    let group: Group

    var id: String { key }
}

struct ProfileSubstance: Identifiable, Hashable, Sendable {
    /// INN, klein geschrieben (Profilformat)
    let inn: String
    /// Deutscher Anzeigename
    let name: String
    /// ATC-Code (amtliche ATC-GM); nil, wenn noch keiner vergeben oder nicht sicher bekannt ist
    let atc: String?
    /// Feinste passende Therapieklasse
    let therapyClass: String

    var id: String { inn }
}

enum ProfileTherapyCatalog {
    static let classes: [ProfileTherapyClass] = [
        ProfileTherapyClass(key: "chemotherapy", title: "Chemotherapie", group: .cancerDrugs),
        ProfileTherapyClass(key: "pd1_pdl1_inhibitor", title: "Immuntherapie: PD-1- oder PD-L1-Antikörper", group: .cancerDrugs),
        ProfileTherapyClass(key: "ctla4_inhibitor", title: "Immuntherapie: CTLA-4-Antikörper", group: .cancerDrugs),
        ProfileTherapyClass(key: "immunotherapy", title: "Andere Immuntherapie", group: .cancerDrugs),
        ProfileTherapyClass(key: "egfr_tki", title: "EGFR-Hemmer (Tabletten)", group: .cancerDrugs),
        ProfileTherapyClass(key: "alk_tki", title: "ALK-Hemmer (Tabletten)", group: .cancerDrugs),
        ProfileTherapyClass(key: "tyrosine_kinase_inhibitor", title: "Andere Kinasehemmer (Tabletten)", group: .cancerDrugs),
        ProfileTherapyClass(key: "anti_her2_antibody", title: "HER2-Antikörper", group: .cancerDrugs),
        ProfileTherapyClass(key: "her2_tki", title: "HER2-Hemmer (Tabletten)", group: .cancerDrugs),
        ProfileTherapyClass(key: "antibody_drug_conjugate", title: "Antikörper-Wirkstoff-Konjugat (ADC)", group: .cancerDrugs),
        ProfileTherapyClass(key: "cdk46_inhibitor", title: "CDK4/6-Hemmer", group: .cancerDrugs),
        ProfileTherapyClass(key: "parp_inhibitor", title: "PARP-Hemmer", group: .cancerDrugs),
        ProfileTherapyClass(key: "targeted_therapy", title: "Andere zielgerichtete Therapie", group: .cancerDrugs),
        ProfileTherapyClass(key: "aromatase_inhibitor", title: "Aromatasehemmer (Antihormontherapie)", group: .cancerDrugs),
        ProfileTherapyClass(key: "antiestrogen", title: "Antiöstrogen (z. B. Tamoxifen, Fulvestrant)", group: .cancerDrugs),
        ProfileTherapyClass(key: "endocrine_therapy", title: "Andere Hormon- oder Antihormontherapie", group: .cancerDrugs),
        ProfileTherapyClass(key: "cell_therapy", title: "Zelltherapie (z. B. CAR-T)", group: .cancerDrugs),
        ProfileTherapyClass(key: "bispecific_antibody", title: "Bispezifischer Antikörper", group: .cancerDrugs),
        ProfileTherapyClass(key: "systemic_anticancer_therapy", title: "Medikamente gegen Krebs, Art nicht bekannt", group: .cancerDrugs),
        ProfileTherapyClass(key: "surgery", title: "Operation", group: .procedures),
        ProfileTherapyClass(key: "radiotherapy", title: "Bestrahlung", group: .procedures),
        ProfileTherapyClass(key: "autologous_stem_cell_transplant", title: "Stammzelltransplantation (eigene Zellen)", group: .procedures),
        ProfileTherapyClass(key: "allogeneic_stem_cell_transplant", title: "Stammzelltransplantation (Spenderzellen)", group: .procedures),
        ProfileTherapyClass(key: "stem_cell_transplant", title: "Stammzelltransplantation, Art nicht bekannt", group: .procedures),
        ProfileTherapyClass(key: "gene_therapy", title: "Gentherapie", group: .procedures),
        ProfileTherapyClass(key: "investigational_agent", title: "Medikament in einer Studie", group: .otherDrugs),
        ProfileTherapyClass(key: "specific_substance", title: "Einzelnes Medikament (z. B. Riluzol)", group: .otherDrugs),
        ProfileTherapyClass(key: "systemic_corticosteroids", title: "Kortison (Tabletten oder Infusion)", group: .otherDrugs),
        ProfileTherapyClass(key: "immunosuppressants", title: "Immunsuppressiva", group: .otherDrugs),
        ProfileTherapyClass(key: "anticoagulants", title: "Gerinnungshemmer (Blutverdünner)", group: .otherDrugs),
        ProfileTherapyClass(key: "other", title: "Andere Behandlung", group: .otherDrugs),
    ]

    private static func s(_ inn: String, _ name: String, _ atc: String?, _ therapyClass: String) -> ProfileSubstance {
        ProfileSubstance(inn: inn, name: name, atc: atc, therapyClass: therapyClass)
    }

    static let substances: [ProfileSubstance] = [
        // Chemotherapie
        s("cisplatin", "Cisplatin", "L01XA01", "chemotherapy"),
        s("carboplatin", "Carboplatin", "L01XA02", "chemotherapy"),
        s("oxaliplatin", "Oxaliplatin", "L01XA03", "chemotherapy"),
        s("pemetrexed", "Pemetrexed", "L01BA04", "chemotherapy"),
        s("gemcitabine", "Gemcitabin", "L01BC05", "chemotherapy"),
        s("capecitabine", "Capecitabin", "L01BC06", "chemotherapy"),
        s("fluorouracil", "Fluorouracil (5-FU)", "L01BC02", "chemotherapy"),
        s("paclitaxel", "Paclitaxel", "L01CD01", "chemotherapy"),
        s("docetaxel", "Docetaxel", "L01CD02", "chemotherapy"),
        s("vinorelbine", "Vinorelbin", "L01CA04", "chemotherapy"),
        s("etoposide", "Etoposid", "L01CB01", "chemotherapy"),
        s("irinotecan", "Irinotecan", "L01CE02", "chemotherapy"),
        s("topotecan", "Topotecan", "L01CE01", "chemotherapy"),
        s("doxorubicin", "Doxorubicin", "L01DB01", "chemotherapy"),
        s("epirubicin", "Epirubicin", "L01DB03", "chemotherapy"),
        s("cyclophosphamide", "Cyclophosphamid", "L01AA01", "chemotherapy"),
        s("temozolomide", "Temozolomid", "L01AX03", "chemotherapy"),
        // Immuntherapie
        s("pembrolizumab", "Pembrolizumab", "L01FF02", "pd1_pdl1_inhibitor"),
        s("nivolumab", "Nivolumab", "L01FF01", "pd1_pdl1_inhibitor"),
        s("atezolizumab", "Atezolizumab", "L01FF05", "pd1_pdl1_inhibitor"),
        s("durvalumab", "Durvalumab", "L01FF03", "pd1_pdl1_inhibitor"),
        s("cemiplimab", "Cemiplimab", "L01FF06", "pd1_pdl1_inhibitor"),
        s("avelumab", "Avelumab", "L01FF04", "pd1_pdl1_inhibitor"),
        s("dostarlimab", "Dostarlimab", "L01FF07", "pd1_pdl1_inhibitor"),
        s("ipilimumab", "Ipilimumab", "L01FX04", "ctla4_inhibitor"),
        s("tremelimumab", "Tremelimumab", "L01FX20", "ctla4_inhibitor"),
        // EGFR / ALK / weitere Kinasehemmer
        s("osimertinib", "Osimertinib", "L01EB04", "egfr_tki"),
        s("erlotinib", "Erlotinib", "L01EB02", "egfr_tki"),
        s("gefitinib", "Gefitinib", "L01EB01", "egfr_tki"),
        s("afatinib", "Afatinib", "L01EB03", "egfr_tki"),
        s("dacomitinib", "Dacomitinib", "L01EB07", "egfr_tki"),
        s("alectinib", "Alectinib", "L01ED03", "alk_tki"),
        s("brigatinib", "Brigatinib", "L01ED04", "alk_tki"),
        s("lorlatinib", "Lorlatinib", "L01ED05", "alk_tki"),
        s("crizotinib", "Crizotinib", "L01ED01", "alk_tki"),
        s("ceritinib", "Ceritinib", "L01ED02", "alk_tki"),
        s("entrectinib", "Entrectinib", "L01EX14", "tyrosine_kinase_inhibitor"),
        s("selpercatinib", "Selpercatinib", "L01EX22", "tyrosine_kinase_inhibitor"),
        s("pralsetinib", "Pralsetinib", "L01EX23", "tyrosine_kinase_inhibitor"),
        s("capmatinib", "Capmatinib", "L01EX17", "tyrosine_kinase_inhibitor"),
        s("tepotinib", "Tepotinib", "L01EX21", "tyrosine_kinase_inhibitor"),
        // Andere zielgerichtete Therapien
        s("amivantamab", "Amivantamab", "L01FX18", "targeted_therapy"),
        s("sotorasib", "Sotorasib", "L01XX73", "targeted_therapy"),
        s("adagrasib", "Adagrasib", "L01XX77", "targeted_therapy"),
        s("dabrafenib", "Dabrafenib", "L01EC02", "targeted_therapy"),
        s("trametinib", "Trametinib", "L01EE01", "targeted_therapy"),
        s("bevacizumab", "Bevacizumab", "L01FG01", "targeted_therapy"),
        s("ramucirumab", "Ramucirumab", "L01FG02", "targeted_therapy"),
        s("alpelisib", "Alpelisib", "L01EM03", "targeted_therapy"),
        s("everolimus", "Everolimus", "L01EG02", "targeted_therapy"),
        // HER2
        s("trastuzumab", "Trastuzumab", "L01FD01", "anti_her2_antibody"),
        s("pertuzumab", "Pertuzumab", "L01FD02", "anti_her2_antibody"),
        s("lapatinib", "Lapatinib", "L01EH01", "her2_tki"),
        s("neratinib", "Neratinib", "L01EH02", "her2_tki"),
        s("tucatinib", "Tucatinib", "L01EH03", "her2_tki"),
        // Antikörper-Wirkstoff-Konjugate
        s("trastuzumab emtansine", "Trastuzumab-Emtansin (T-DM1)", "L01FD03", "antibody_drug_conjugate"),
        s("trastuzumab deruxtecan", "Trastuzumab-Deruxtecan (T-DXd)", "L01FD04", "antibody_drug_conjugate"),
        s("sacituzumab govitecan", "Sacituzumab-Govitecan", "L01FX17", "antibody_drug_conjugate"),
        // CDK4/6, PARP
        s("palbociclib", "Palbociclib", "L01EF01", "cdk46_inhibitor"),
        s("ribociclib", "Ribociclib", "L01EF02", "cdk46_inhibitor"),
        s("abemaciclib", "Abemaciclib", "L01EF03", "cdk46_inhibitor"),
        s("olaparib", "Olaparib", "L01XK01", "parp_inhibitor"),
        s("niraparib", "Niraparib", "L01XK02", "parp_inhibitor"),
        s("rucaparib", "Rucaparib", "L01XK03", "parp_inhibitor"),
        s("talazoparib", "Talazoparib", "L01XK04", "parp_inhibitor"),
        // Hormon- und Antihormontherapie
        s("letrozole", "Letrozol", "L02BG04", "aromatase_inhibitor"),
        s("anastrozole", "Anastrozol", "L02BG03", "aromatase_inhibitor"),
        s("exemestane", "Exemestan", "L02BG06", "aromatase_inhibitor"),
        s("tamoxifen", "Tamoxifen", "L02BA01", "antiestrogen"),
        s("fulvestrant", "Fulvestrant", "L02BA03", "antiestrogen"),
        s("elacestrant", "Elacestrant", "L02BA04", "antiestrogen"),
        s("goserelin", "Goserelin", "L02AE03", "endocrine_therapy"),
        s("leuprorelin", "Leuprorelin", "L02AE02", "endocrine_therapy"),
        s("enzalutamide", "Enzalutamid", "L02BB04", "endocrine_therapy"),
        s("apalutamide", "Apalutamid", "L02BB05", "endocrine_therapy"),
        s("darolutamide", "Darolutamid", "L02BB06", "endocrine_therapy"),
        s("abiraterone", "Abirateron", "L02BX03", "endocrine_therapy"),
        // ALS
        s("riluzole", "Riluzol", "N07XX02", "specific_substance"),
        s("edaravone", "Edaravon", "N07XX14", "specific_substance"),
        s("tofersen", "Tofersen", nil, "specific_substance"),
        // Kortison
        s("prednisolone", "Prednisolon", "H02AB06", "systemic_corticosteroids"),
        s("prednisone", "Prednison", "H02AB07", "systemic_corticosteroids"),
        s("dexamethasone", "Dexamethason", "H02AB02", "systemic_corticosteroids"),
        s("methylprednisolone", "Methylprednisolon", "H02AB04", "systemic_corticosteroids"),
        // Immunsuppressiva
        s("methotrexate", "Methotrexat", "L04AX03", "immunosuppressants"),
        s("azathioprine", "Azathioprin", "L04AX01", "immunosuppressants"),
        s("ciclosporin", "Ciclosporin", "L04AD01", "immunosuppressants"),
        s("tacrolimus", "Tacrolimus", "L04AD02", "immunosuppressants"),
        s("mycophenolic acid", "Mycophenolat", "L04AA06", "immunosuppressants"),
        // Gerinnungshemmer
        s("apixaban", "Apixaban", "B01AF02", "anticoagulants"),
        s("rivaroxaban", "Rivaroxaban", "B01AF01", "anticoagulants"),
        s("edoxaban", "Edoxaban", "B01AF03", "anticoagulants"),
        s("dabigatran etexilate", "Dabigatran", "B01AE07", "anticoagulants"),
        s("phenprocoumon", "Phenprocoumon", "B01AA04", "anticoagulants"),
        s("enoxaparin", "Enoxaparin", "B01AB05", "anticoagulants"),
        s("heparin", "Heparin", "B01AB01", "anticoagulants"),
    ]

    private static let classIndex: [String: ProfileTherapyClass] = Dictionary(
        uniqueKeysWithValues: classes.map { ($0.key, $0) })
    private static let substanceIndex: [String: ProfileSubstance] = Dictionary(
        uniqueKeysWithValues: substances.map { ($0.inn, $0) })

    static func therapyClass(_ key: String) -> ProfileTherapyClass? { classIndex[key] }

    static func classTitle(_ key: String) -> String {
        classIndex[key]?.title ?? "Sonstige Behandlung (\(key))"
    }

    static func substance(inn: String) -> ProfileSubstance? {
        substanceIndex[inn.lowercased()]
    }

    /// Anzeigename eines Wirkstoffs (unbekannte INN mit großem Anfangsbuchstaben).
    static func substanceName(_ inn: String) -> String {
        if let known = substance(inn: inn) { return known.name }
        return inn.prefix(1).uppercased() + inn.dropFirst()
    }

    static func substances(in classKey: String) -> [ProfileSubstance] {
        substances.filter { $0.therapyClass == classKey }
    }

    // MARK: Situation und Verlauf

    /// Behandlungssituation (`setting`); die Engine liest daraus „fortgeschritten“ oder „früh“.
    static let settings: [(value: String, title: String)] = [
        ("metastatic", "Im metastasierten oder fortgeschrittenen Stadium"),
        ("adjuvant", "Nach einer Operation (adjuvant)"),
        ("neoadjuvant", "Vor einer Operation (neoadjuvant)"),
        ("curative", "Kurativ (ohne Fernmetastasen)"),
    ]

    static func settingTitle(_ value: String?) -> String {
        guard let value else { return "Nicht bekannt" }
        return settings.first { $0.value == value }?.title ?? value
    }

    static let outcomes: [(value: String, title: String)] = [
        ("responded", "Die Erkrankung hat auf die Behandlung angesprochen"),
        ("progressed", "Die Erkrankung ist dennoch fortgeschritten"),
        ("intolerant", "Abgebrochen wegen Nebenwirkungen"),
    ]

    static func outcomeTitle(_ value: String?) -> String {
        guard let value else { return "Nicht bekannt" }
        return outcomes.first { $0.value == value }?.title ?? value
    }
}
