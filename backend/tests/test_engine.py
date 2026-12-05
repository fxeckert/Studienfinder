"""Tests der Matching-Logik mit handgeschriebenen Regeln (unabhängig vom LLM)."""

import datetime as dt
import json

import pytest

from studienfinder.config import FIXTURES_DIR
from studienfinder.matching.engine import (
    TV,
    Evaluator,
    evaluate_criterion,
    icd_matches,
    stage_matches,
    t_and,
    t_not,
    t_or,
)

REF = dt.date(2026, 12, 4)


def profile(name: str) -> dict:
    return json.loads((FIXTURES_DIR / "patients" / f"{name}.json").read_text())


def crit(type_="inclusion", conditions=(), logic="all", form="full", remainder=None, category="other"):
    return {
        "id": "X1", "type": type_, "cohorts": [], "original_text": "", "summary_de": "", "category": category,
        "formalizability": form, "logic": logic, "conditions": list(conditions), "remainder_logic": remainder,
        "not_formalized_reason": None if form == "full" else "other", "patient_question_de": None, "confidence": "high",
        "review_status": "unreviewed",
    }


def obs(analyte, comparator, value, unit, value_high=None):
    return {"kind": "observation", "negated": False, "label": analyte, "analyte": analyte, "loinc": None,
            "comparator": comparator, "value": value, "value_high": value_high, "unit": unit}


def cond(codes, status="active", negated=False, tw=None, other_malignancy=False, include=(), exclude=()):
    return {"kind": "condition", "negated": negated, "label": "x", "codes": codes, "clinical_status": status, "time_window": tw,
            "other_malignancy": other_malignancy, "histology_include": list(include), "histology_exclude": list(exclude)}


def therapy(cls, substances=(), atc=(), timing="prior", tw=None, lines=None, outcome="any", negated=False, scope="unspecified"):
    return {"kind": "therapy", "negated": negated, "label": cls, "therapy_class": cls, "substances": list(substances),
            "atc_codes": list(atc), "substances_scope": scope, "timing": timing, "time_window": tw,
            "lines_comparator": lines[0] if lines else None, "lines_value": lines[1] if lines else None,
            "setting": None, "outcome": outcome}


def run(p, c):
    return evaluate_criterion(Evaluator(p, REF), c)


def test_kleene():
    T, F, U = TV.TRUE, TV.FALSE, TV.UNKNOWN
    assert t_and([T, U]) is U and t_and([F, U]) is F and t_and([T, T]) is T
    assert t_or([F, U]) is U and t_or([T, U]) is T and t_or([F, F]) is F
    assert t_not(U) is U and t_not(T) is F


def test_icd_hierarchy_and_ranges():
    assert icd_matches("C34", "C34.1")
    assert not icd_matches("C34.3", "C34.1")
    assert icd_matches("C00-C97", "C50.4")
    assert not icd_matches("C00-C97", "D05.1")


def test_stage_matching():
    assert stage_matches("III", "IIIB")
    assert stage_matches("IV", "IVA")
    assert not stage_matches("I", "IV")
    assert not stage_matches("IIIB", "IIIA")
    assert stage_matches("M1", "M1b")


def test_exclusion_is_inverted_and_refuted_condition_counts():
    p = profile("P1-nsclc-egfr")
    c = crit("exclusion", [cond([{"system": "ICD-10-GM", "code": "C79.3", "display": ""}])])
    r = run(p, c)
    assert r.met is TV.TRUE  # Hirnmetastasen ausdrücklich verneint → Ausschluss greift nicht


def test_closed_world_only_with_completeness():
    p = profile("P1-nsclc-egfr")
    hiv = crit("exclusion", [cond([{"system": "ICD-10-GM", "code": "B20-B24", "display": "HIV"}], status="any")])
    assert run(p, hiv).met is TV.TRUE
    assert run(p, hiv).conditions[0].assumed
    p["completeness"]["conditions"] = False
    r = run(p, hiv)
    assert r.met is TV.UNKNOWN and r.unknown_cause == "missing_info"


def test_primary_diagnosis_with_histology_axis():
    p = profile("P1-nsclc-egfr")  # C34.1, Histologie adenocarcinoma
    c34 = [{"system": "ICD-10-GM", "code": "C34", "display": ""}]
    assert run(p, crit(conditions=[cond(c34, include=["adenocarcinoma"])])).met is TV.TRUE
    assert run(p, crit(conditions=[cond(c34, include=["non_squamous"])])).met is TV.TRUE  # Gruppe
    assert run(p, crit(conditions=[cond(c34, include=["non_small_cell"])])).met is TV.TRUE
    assert run(p, crit(conditions=[cond(c34, include=["squamous_cell_carcinoma"])])).met is TV.FALSE
    assert run(p, crit(conditions=[cond(c34, exclude=["neuroendocrine"])])).met is TV.TRUE
    assert run(p, crit(conditions=[cond(c34, exclude=["non_squamous"])])).met is TV.FALSE
    p["conditions"][0]["histology"] = None
    r = run(p, crit(conditions=[cond(c34, include=["adenocarcinoma"])]))
    assert r.met is TV.UNKNOWN and r.unknown_cause == "missing_info"
    breast = crit(conditions=[cond([{"system": "ICD-10-GM", "code": "C50", "display": ""}])])
    assert run(p, breast).met is TV.FALSE


def test_unit_conversion_and_uln():
    p = profile("P2-mamma-hr-pos")  # Hb 8.1 mmol/L ≈ 13.0 g/dL; AST 48 U/L bei ONG 35
    assert run(p, crit(conditions=[obs("hemoglobin", "ge", 9, "g/dL")])).met is TV.TRUE
    assert run(p, crit(conditions=[obs("hemoglobin", "ge", 14, "g/dL")])).met is TV.FALSE
    assert run(p, crit(conditions=[obs("ast", "le", 2.5, "xULN")])).met is TV.TRUE
    assert run(p, crit(conditions=[obs("ast", "le", 1.0, "xULN")])).met is TV.FALSE
    assert run(p, crit(conditions=[obs("platelets", "ge", 100000, "/uL")])).met is TV.TRUE
    assert run(p, crit(conditions=[obs("hba1c", "lt", 8, "%")])).met is TV.UNKNOWN


def test_ecog_karnofsky_mapping():
    p = profile("P1-nsclc-egfr")  # ECOG 1 ≈ KPS 70–80
    kps = lambda op, v: crit(conditions=[{"kind": "score", "negated": False, "label": "KPS", "scale": "KARNOFSKY",
                                          "comparator": op, "value": v, "value_high": None}])
    assert run(p, kps("ge", 70)).met is TV.TRUE
    assert run(p, kps("ge", 80)).met is TV.UNKNOWN
    assert run(p, kps("ge", 90)).met is TV.FALSE


def test_therapy_classes_washout_and_lines():
    p = profile("P2-mamma-hr-pos")
    # Vorherige CDK4/6-Inhibitor-Therapie über ATC-Präfix
    assert run(p, crit(conditions=[therapy("targeted_therapy", atc=["L01EF"])])).met is TV.TRUE
    # Ausschluss: Chemotherapie innerhalb 4 Wochen → letzte Chemo 2019 → Ausschluss greift nicht
    chemo_recent = crit("exclusion", [therapy("chemotherapy", tw={"relation": "within_past", "amount": 4, "unit": "weeks", "reference": "first_dose"})])
    assert run(p, chemo_recent).met is TV.TRUE
    # Auswaschphase endokrine Therapie ≥ 4 Wochen: Letrozol bis 30.09.2026 → erfüllt
    washout = crit(conditions=[therapy("endocrine_therapy", tw={"relation": "more_than_ago", "amount": 4, "unit": "weeks", "reference": "first_dose"})])
    assert run(p, washout).met is TV.TRUE
    # „Keine vorherige Immuntherapie“ (negiert) → keine im Profil, Therapien vollständig → erfüllt
    assert run(p, crit(conditions=[therapy("immunotherapy", negated=True)])).met is TV.TRUE
    # Mindestens 2 Linien systemischer Therapie
    assert run(p, crit(conditions=[therapy("systemic_anticancer_therapy", lines=("ge", 2))])).met is TV.TRUE
    # Progress unter CDK4/6-Inhibitor
    assert run(p, crit(conditions=[therapy("specific_substance", substances=["ribociclib"], outcome="progressed")])).met is TV.TRUE


def test_partial_remainder_logic():
    p = profile("P1-nsclc-egfr")
    infection = cond([{"system": "ICD-10-GM", "code": "A41", "display": "Sepsis"}])
    # Ausschluss „aktive Infektion, die i.v.-Antibiotika erfordert“: Kern nicht erfüllt → Rest egal
    r = run(p, crit("exclusion", [infection], form="partial", remainder="and"))
    assert r.met is TV.TRUE
    # Ausschluss „schwere Herzerkrankung, z. B. … oder andere“: Kern nein → Rest offen
    r = run(p, crit("exclusion", [infection], form="partial", remainder="or"))
    assert r.met is TV.UNKNOWN and r.unknown_cause == "not_formalizable"


def test_biomarkers_receptor_vs_gene():
    p = profile("P2-mamma-hr-pos")
    bm = lambda marker, result, variant=None: crit(conditions=[{
        "kind": "biomarker", "negated": False, "label": marker, "marker": marker, "result": result,
        "variant": variant, "comparator": None, "value": None, "unit": None}])
    assert run(p, bm("HR", "positive")).met is TV.TRUE
    assert run(p, bm("HER2", "negative")).met is TV.TRUE  # HER2-low zählt als HER2-negativ (ASCO/CAP)
    assert run(p, bm("HER2", "low")).met is TV.TRUE
    assert run(p, bm("ESR1", "mutated")).met is TV.FALSE  # ER-positiv (IHC) ≠ ESR1-Mutation
    assert run(p, bm("BRCA2", "mutated")).met is TV.TRUE
    p1 = profile("P1-nsclc-egfr")
    assert run(p1, bm("EGFR", "mutated", "exon 19 deletion or L858R")).met is TV.TRUE
    assert run(p1, bm("EGFR", "mutated", "exon 20 insertion")).met is TV.FALSE
    assert run(p1, bm("ALK", "fusion_rearrangement")).met is TV.FALSE


def test_not_formalizable_is_unknown():
    p = profile("P3-als")
    r = run(p, crit(form="none"))
    assert r.met is TV.UNKNOWN and r.unknown_cause == "not_formalizable"


@pytest.mark.parametrize("code,ok", [("718-7", True), ("2160-0", True), ("1975-2", True), ("718-8", False), ("abc", False)])
def test_loinc_check_digit(code, ok):
    from studienfinder.terminology import loinc_check_digit_ok
    assert loinc_check_digit_ok(code) is ok


def test_registry_id_classification():
    from studienfinder.ids import classify_id
    assert classify_id("2025-521398-15") == [("eu_ct", "2025-521398-15-00")]
    assert classify_id("2015-001234-56") == [("eudract", "2015-001234-56")]
    assert classify_id("DRKS00039775") == [("drks", "DRKS00039775")]
    assert ("nct", "NCT01234567") in classify_id("see NCT01234567")


def test_current_therapy_minimum_duration_is_not_washout():
    p = profile("P3-als")  # Riluzol seit 2026-06-01, laufend
    stable = therapy("specific_substance", substances=["riluzole"], timing="current",
                     tw={"relation": "more_than_ago", "amount": 4, "unit": "weeks", "reference": "enrollment"})
    assert run(p, crit(conditions=[stable])).met is TV.TRUE
    too_long = dict(stable, time_window={"relation": "more_than_ago", "amount": 12, "unit": "months", "reference": "enrollment"})
    assert run(p, crit(conditions=[too_long])).met is TV.FALSE
    # „stabile Riluzol-Dosis ≥ 4 Wochen ODER kein Riluzol“
    none = therapy("specific_substance", substances=["riluzole"], timing="current", negated=True)
    assert run(p, crit(conditions=[stable, none], logic="any")).met is TV.TRUE


def test_transport_roundtrip():
    from studienfinder.rules_schema import from_transport
    blank = {"negated": False, "label": "", "codes": [], "comparator": "none", "numbers": [], "unit": "",
             "allowed_values": [], "clinical_status": "none", "other_malignancy": False, "histology_include": [],
             "histology_exclude": [], "substances_scope": "none", "time_window": [], "stage_system": "none",
             "disease_status": "none", "marker": "", "biomarker_result": "none", "variant": "", "analyte": "none",
             "loinc": "", "score_scale": "none", "therapy_class": "none", "substances": [], "atc_codes": [],
             "timing": "none", "lines_comparator": "none", "lines_count": [], "setting": "", "outcome": "none",
             "reproductive_status": "none"}
    out = {"trial_notes": "", "cohorts": [], "criteria": [{
        "id": "I1", "type": "inclusion", "cohort_ids": [], "original_text": "x", "summary_de": "x", "category": "laboratory",
        "formalizability": "full", "logic": "all", "remainder_logic": "none", "not_formalized_reason": "none",
        "patient_question_de": "", "confidence": "high", "conditions": [
            dict(blank, kind="observation", label="Hb", analyte="hemoglobin", comparator="ge", numbers=[9], unit="g/dL"),
            dict(blank, kind="therapy", label="chemo", therapy_class="chemotherapy", timing="prior",
                 lines_comparator="ge", lines_count=[2], outcome="any",
                 time_window=[{"relation": "more_than_ago", "amount": 4, "unit": "weeks", "reference": "enrollment"}]),
        ]}]}
    structured, notes = from_transport(out)
    c = structured["criteria"][0]
    assert structured["cohorts"] == [] and c["cohorts"] == [] and c["review_status"] == "unreviewed"
    assert c["remainder_logic"] is None and c["patient_question_de"] is None and not notes
    o, t = c["conditions"]
    assert o == {"kind": "observation", "negated": False, "label": "Hb", "analyte": "hemoglobin", "loinc": None,
                 "comparator": "ge", "value": 9, "value_high": None, "unit": "g/dL"}
    assert t["lines_comparator"] == "ge" and t["lines_value"] == 2 and t["time_window"]["amount"] == 4 and t["setting"] is None
    assert t["substances_scope"] == "unspecified"


def test_other_malignancy_ignores_primary_and_its_metastases():
    p = profile("P1-nsclc-egfr")  # C34.1 (primär) + Knochenmetastasen C79.5
    other = crit("exclusion", [cond([{"system": "ICD-10-GM", "code": "C00-C97", "display": "Malignancy"}], status="any",
                                    other_malignancy=True)], category="comorbidity")
    r = run(p, other)
    assert r.met is TV.TRUE and r.conditions[0].assumed  # keine *andere* Krebserkrankung (Diagnosen vollständig)
    # Kriterium zur Grunderkrankung selbst zählt die Primärdiagnose weiterhin
    basket = crit(conditions=[cond([{"system": "ICD-10-GM", "code": "C00-C97", "display": "Solid tumour"}])],
                  category="primary_diagnosis")
    assert run(p, basket).met is TV.TRUE
    # ein zweites Malignom in der Vorgeschichte greift
    p["conditions"].append({"label": "Mammakarzinom 2010", "codes": [{"system": "ICD-10-GM", "code": "C50.9", "display": ""}],
                            "clinical_status": "resolved", "verification": "confirmed", "onset_date": "2010-01-01",
                            "abatement_date": "2011-01-01"})
    assert run(p, other).met is TV.FALSE


def test_variant_classes():
    from studienfinder.matching.engine import variant_satisfies
    assert variant_satisfies("EGFR", ["activating mutation"], "exon 19 deletion") is TV.TRUE
    assert variant_satisfies("EGFR", ["sensitizing mutation"], "exon 20 insertion") is TV.UNKNOWN
    assert variant_satisfies("EGFR", ["common mutation"], "L858R") is TV.TRUE
    assert variant_satisfies("EGFR", ["exon 20 insertion"], "exon 19 deletion") is TV.FALSE
    assert variant_satisfies("BRCA2", ["pathogenic germline mutation"], "germline, pathogenic") is TV.TRUE
    assert variant_satisfies("BRCA2", ["pathogenic germline mutation"], "") is TV.UNKNOWN  # Herkunft nicht angegeben
    assert variant_satisfies("KRAS", ["g12c"], "") is TV.UNKNOWN
    assert variant_satisfies("MET", ["exon 14 skipping"], "amplification") is TV.UNKNOWN  # keine Variantenschreibweise
    p1 = profile("P1-nsclc-egfr")
    ex = crit("exclusion", [{"kind": "biomarker", "negated": False, "label": "EGFR", "marker": "EGFR", "result": "mutated",
                             "variant": "activating mutation", "comparator": None, "value": None, "unit": None}])
    assert run(p1, ex).met is TV.FALSE  # Exon-19-Deletion ist aktivierend → Ausschluss greift


def test_named_substances_do_not_fall_back_to_broad_class():
    p = profile("P2-mamma-hr-pos")  # Ribociclib (L01EF02) = zielgerichtet, aber kein PARP-Hemmer
    parp = therapy("targeted_therapy", substances=["olaparib", "talazoparib"], atc=["L01XK01", "L01XK04"])
    r = run(p, crit("exclusion", [parp]))
    assert r.met is TV.UNKNOWN  # nicht fälschlich „ausgeschlossen“
    cdk = therapy("targeted_therapy", substances=["palbociclib", "ribociclib", "abemaciclib"])
    assert run(p, crit(conditions=[cdk])).met is TV.TRUE


def test_disease_area_filter_and_core_relevance():
    from studienfinder.matching.engine import match_trial, profile_areas
    p3 = profile("P3-als")
    assert "Nervous System Diseases" in profile_areas(p3)
    registry = {"nct_id": "NCTX", "title": "Koronar-Register", "mesh_terms": ["Coronary Artery Disease"],
                "mesh_ancestors": ["Heart Diseases", "Cardiovascular Diseases"], "sites_de": []}
    rs = {"criteria": [crit(form="none")]}
    assert match_trial(p3, registry, rs, REF).status == "area_mismatch"
    als_trial = dict(registry, mesh_ancestors=["Nervous System Diseases"])
    assert match_trial(p3, als_trial, rs, REF).status == "possibly_eligible"
    # Kern der Diagnose-Regel verneint, Rest „oder …“ offen → trotzdem nicht relevant
    peritoneal = crit(conditions=[cond([{"system": "ICD-10-GM", "code": "C78.6", "display": ""}])], form="partial",
                      remainder="or", category="primary_diagnosis")
    m = match_trial(p3, dict(registry, mesh_ancestors=[]), {"criteria": [peritoneal]}, REF)
    assert m.status == "diagnosis_mismatch"


def test_uncoded_procedures_and_her2_low():
    p = profile("P2-mamma-hr-pos")  # nur Brust-OP 2019
    bypass = crit("exclusion", [{**therapy("surgery"), "label": "Gastric bypass surgery"}])
    assert run(p, bypass).met is TV.UNKNOWN
    recent = crit("exclusion", [{**therapy("surgery", tw={"relation": "within_past", "amount": 4, "unit": "weeks", "reference": "enrollment"}),
                                 "label": "Gastric bypass surgery"}])
    assert run(p, recent).met is TV.TRUE  # OP 2019 liegt außerhalb des Fensters
    any_surgery = crit(conditions=[{**therapy("surgery"), "label": "Prior surgery"}])
    assert run(p, any_surgery).met is TV.TRUE
    major = crit("exclusion", [{**therapy("surgery", tw={"relation": "within_past", "amount": 4, "unit": "weeks", "reference": "enrollment"}),
                                "label": "Major surgery"}])
    assert run(p, major).met is TV.TRUE  # einzige OP 2019 → außerhalb des Fensters
    p["therapies"].append({"label": "Port-Anlage", "therapy_classes": ["surgery"], "start_date": "2026-11-20", "end_date": "2026-11-20"})
    assert run(p, major).met is TV.UNKNOWN  # kleine OP vor 2 Wochen: „major“ nicht entscheidbar
    her2pos = crit(conditions=[{"kind": "biomarker", "negated": False, "label": "HER2", "marker": "HER2", "result": "positive",
                                "variant": None, "comparator": None, "value": None, "unit": None}])
    assert run(p, her2pos).met is TV.FALSE


def test_therapy_setting_is_respected():
    p = profile("P2-mamma-hr-pos")  # Chemo nur adjuvant 2019; Letrozol + Ribociclib metastasiert
    chemo_adv = {**therapy("chemotherapy", lines=("le", 0)), "setting": "locally advanced or metastatic"}
    assert run(p, crit(conditions=[chemo_adv])).met is TV.TRUE  # adjuvante Chemo zählt nicht als Linie
    endo_met = {**therapy("endocrine_therapy"), "setting": "metastatic"}
    assert run(p, crit(conditions=[endo_met])).met is TV.TRUE
    route = {**therapy("chemotherapy"), "setting": "intravenous"}  # kein Setting im engeren Sinn → ignoriert
    assert run(p, crit(conditions=[route])).met is TV.TRUE


def test_single_named_cohort_is_not_forced():
    from studienfinder.matching.engine import match_trial
    p = profile("P2-mamma-hr-pos")
    trial = {"nct_id": "NCTY", "title": "x", "mesh_terms": [], "mesh_ancestors": ["Neoplasms"], "sites_de": []}
    breast = crit(conditions=[cond([{"system": "ICD-10-GM", "code": "C50", "display": ""}])], category="primary_diagnosis")
    stage1_only = {**crit(conditions=[obs("hemoglobin", "ge", 20, "g/dL")]), "id": "I2", "cohorts": ["C1"]}
    rs = {"cohorts": [{"id": "C1", "label": "Stage 1", "description_de": ""}], "criteria": [breast, stage1_only]}
    m = match_trial(p, trial, rs, REF)
    assert m.status != "not_eligible" and m.cohort is None


def test_variant_notations_decide_only_when_comparable():
    from studienfinder.matching.engine import variant_satisfies
    T, F, U = TV.TRUE, TV.FALSE, TV.UNKNOWN
    alts = ["exon 19 deletion", "l858r"]
    assert variant_satisfies("EGFR", ["g719x"], "g719a") is T  # X = beliebiger Austausch an Codon 719
    assert variant_satisfies("EGFR", ["g719a"], "g719x") is U  # Profil nennt nur das Codon
    assert variant_satisfies("EGFR", ["g719x"], "l858r") is F
    assert variant_satisfies("EGFR", alts, "e746_a750del") is T  # Exon-19-Deletion auf Proteinebene
    assert variant_satisfies("EGFR", alts, "l747_p753delinss") is T
    assert variant_satisfies("EGFR", alts, "g719a") is F  # weder Exon-19-Deletion noch L858R
    assert variant_satisfies("EGFR", alts, "p.leu858arg") is T  # Dreibuchstabencode
    assert variant_satisfies("EGFR", alts, "other") is U  # „Andere Mutation“ ohne Angabe
    assert variant_satisfies("EGFR", ["g719x"], "other") is U
    assert variant_satisfies("EGFR", ["exon 20 insertion"], "d770_n771inssvd") is T
    assert variant_satisfies("EGFR", ["exon 20 insertion"], "e746_a750del") is F
    assert variant_satisfies("EGFR", ["e746_a750del"], "l747_t751del") is F  # andere Deletion
    assert variant_satisfies("EGFR", ["e746_a750del"], "exon 19 deletion") is U  # Profil nennt nur das Exon
    assert variant_satisfies("ERBB2", ["exon 20 insertion"], "y772_a775dup") is U  # Exon-Grenzen unbekannt
    assert variant_satisfies("MET", ["exon 14 skipping"], "d1010h") is U  # Spleißstellen-Austausch kann Skipping auslösen
    assert variant_satisfies("CFTR", ["3849+10kb c>t"], "f508del") is U  # cDNA-Schreibweise nicht vergleichbar
    assert variant_satisfies("BRAF", ["v600"], "v600k") is T
    assert variant_satisfies("BRAF", ["v600e"], "v600k") is F
    assert variant_satisfies("EGFR", ["activating mutation"], "e746_a750del") is T


def test_variant_negation_and_origin():
    from studienfinder.matching.engine import variant_satisfies
    T, U = TV.TRUE, TV.UNKNOWN
    assert variant_satisfies("EGFR", ["without t790m"], "t790m") is U
    assert variant_satisfies("BRAF", ["non-v600"], "v600e") is U
    assert variant_satisfies("ESR1", ["any mutation"], "ctdna: keine esr1-mutation") is U
    assert variant_satisfies("BRCA1", ["germline"], "somatic") is U
    assert variant_satisfies("BRCA1", ["germline"], "germline") is T
    assert variant_satisfies("BRCA1", ["germline"], "") is U
    assert variant_satisfies("BRCA1", ["germline deleterious", "suspected deleterious"], "somatic") is U
    assert variant_satisfies("BRCA1", ["germline", "somatic"], "") is T  # beide Herkünfte: keine Einschränkung
    assert variant_satisfies("BRCA1", ["pathogenic"], "somatic") is T


def test_lines_between_is_unknown():
    p = profile("P2-mamma-hr-pos")
    r = run(p, crit(conditions=[therapy("chemotherapy", lines=("between", 1))]))
    assert r.met is TV.UNKNOWN and r.unknown_cause == "not_formalizable"
    assert r.conditions[0].reason == "„chemotherapy“: Zahl der Therapielinien als Bereich – nicht automatisch prüfbar"
    r = run(p, crit("exclusion", [therapy("chemotherapy", lines=("between", 1))]))
    assert r.met is TV.UNKNOWN


def test_condition_more_than_ago_uses_abatement_when_onset_missing():
    p = profile("P1-nsclc-egfr")
    p["conditions"].append({"label": "Schlaganfall", "codes": [{"system": "ICD-10-GM", "code": "I63.9", "display": ""}],
                            "clinical_status": "resolved", "verification": "confirmed", "abatement_date": "2015-03-01"})
    old_stroke = cond([{"system": "ICD-10-GM", "code": "I63", "display": ""}], status="any",
                      tw={"relation": "more_than_ago", "amount": 6, "unit": "months", "reference": "enrollment"})
    assert run(p, crit(conditions=[old_stroke])).met is TV.TRUE  # Ende 2015 ⇒ Beginn auch vor mehr als 6 Monaten
    p["conditions"][-1]["abatement_date"] = "2026-11-01"
    r = run(p, crit(conditions=[old_stroke]))
    assert r.met is TV.UNKNOWN  # Beginn unbekannt, Ende innerhalb des Fensters
    p["conditions"][-1]["onset_date"] = "2026-10-01"
    assert run(p, crit(conditions=[old_stroke])).met is TV.FALSE


def test_criterion_without_conditions_is_not_formalizable():
    p = profile("P1-nsclc-egfr")
    for type_ in ("inclusion", "exclusion"):
        for form, remainder in (("full", None), ("partial", "or"), ("partial", "and")):
            r = run(p, crit(type_, [], form=form, remainder=remainder))
            assert r.met is TV.UNKNOWN and r.unknown_cause == "not_formalizable"


def test_trial_without_evaluable_criteria_is_never_eligible():
    from studienfinder.matching.engine import NO_CRITERIA_NOTE, match_trial, rank
    p = profile("P1-nsclc-egfr")
    trial = {"nct_id": "NCTZ", "title": "x", "mesh_terms": [], "mesh_ancestors": ["Neoplasms"], "sites_de": []}
    m = match_trial(p, trial, {"criteria": []}, REF)
    assert m.status == "possibly_eligible" and m.results == [] and m.relevance_note == NO_CRITERIA_NOTE
    # leere Kohorte ohne gemeinsame Kriterien
    other = {**crit(conditions=[obs("hemoglobin", "ge", 20, "g/dL")]), "id": "I2", "cohorts": ["C1"]}
    rs = {"cohorts": [{"id": "C1", "label": "A", "description_de": ""}, {"id": "C2", "label": "B", "description_de": ""}],
          "criteria": [other]}
    m = match_trial(p, trial, rs, REF)
    assert m.cohort == "C2" and m.status == "possibly_eligible" and m.relevance_note == NO_CRITERIA_NOTE
    # vollständig erfüllte Studie ist „passend“ und steht vorn
    adult = crit(conditions=[{"kind": "age", "negated": False, "comparator": "ge", "value": 18, "unit": "years",
                              "value_high": None}])
    ok = match_trial(p, trial, {"criteria": [adult]}, REF)
    assert ok.status == "eligible" and ok.relevance_note is None
    assert [x.nct_id for x in rank([m, ok])] == ["NCTZ", "NCTZ"] and rank([m, ok])[0] is ok
