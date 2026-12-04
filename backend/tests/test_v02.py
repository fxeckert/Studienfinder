"""Tests für Regelformat v0.2: Histologie, „beim Screening“, Wirkstofflisten, feine Therapieklassen,
Herabstufung ungeprüfter Nein-Urteile, Kohortenkatalog und Migration v0.1 → v0.2."""

import copy
import datetime as dt
import json

from test_engine import cond, crit, obs, profile, therapy

from studienfinder.config import FIXTURES_DIR, STRUCTURED_DIR
from studienfinder.matching.engine import TV, Evaluator, evaluate_criterion, match_trial
from studienfinder.migrations import migrate_profile_v01, migrate_rule_set_v01
from studienfinder.rules_schema import SCHEMA_VERSION, validate_rule_set
from studienfinder.terminology import classes_from_atc, therapy_class_closure

REF = dt.date(2026, 12, 4)
C34 = [{"system": "ICD-10-GM", "code": "C34", "display": ""}]
C50 = [{"system": "ICD-10-GM", "code": "C50", "display": ""}]
TRIAL = {"nct_id": "NCTZ", "title": "t", "mesh_terms": [], "mesh_ancestors": ["Neoplasms"], "sites_de": []}


def run(p, c, downgrade=True):
    return evaluate_criterion(Evaluator(p, REF, downgrade_unreviewed=downgrade), c)


# --------------------------------------------------------------------------- Histologie


def test_histology_only_condition_checks_primary_diagnosis():
    p = profile("P1-nsclc-egfr")  # Adenokarzinom
    nec = crit(conditions=[cond([], include=["neuroendocrine"])], category="primary_diagnosis")
    r = run(p, nec, downgrade=False)
    assert r.met is TV.FALSE
    nonsq = crit(conditions=[cond([], include=["non_squamous"])], category="primary_diagnosis")
    assert run(p, nonsq).met is TV.TRUE


def test_histology_ambiguous_group_membership_is_unknown():
    p = profile("P1-nsclc-egfr")
    p["conditions"][0]["histology"] = "adenosquamous_carcinoma"  # „nicht-plattenepithelial“? offen
    r = run(p, crit(conditions=[cond(C34, include=["non_squamous"])]))
    assert r.met is TV.UNKNOWN
    p["conditions"][0]["histology"] = "other"
    assert run(p, crit(conditions=[cond(C34, include=["adenocarcinoma"])])).met is TV.UNKNOWN


def test_histology_ignored_for_other_conditions():
    p = profile("P1-nsclc-egfr")
    # Histologie nur dort, wo sie steht: Komorbidität ohne Histologie-Einschränkung bleibt unberührt
    assert run(p, crit(conditions=[cond(C34)])).met is TV.TRUE


# --------------------------------------------------------------------------- at_screening


def test_at_screening_counts_only_new_events():
    p = profile("P1-nsclc-egfr")
    at_scr = {"relation": "at_screening", "amount": None, "unit": None, "reference": "screening"}
    p["conditions"].append({"label": "Pneumonie", "codes": [{"system": "ICD-10-GM", "code": "J18.9", "display": ""}],
                            "clinical_status": "active", "verification": "confirmed", "onset_date": "2026-11-25"})
    infection = crit("exclusion", [cond([{"system": "ICD-10-GM", "code": "J18", "display": ""}], tw=at_scr)])
    assert run(p, infection).met is TV.FALSE  # neu aufgetreten (9 Tage) → Ausschluss greift
    p["conditions"][-1]["onset_date"] = "2025-01-10"
    assert run(p, infection).met is TV.TRUE  # alte, bekannte Erkrankung zählt nicht als „beim Screening“
    del p["conditions"][-1]["onset_date"]
    assert run(p, infection).met is TV.UNKNOWN


def test_at_screening_for_therapy_means_currently():
    p = profile("P3-als")  # Riluzol seit 2026-06-01, laufend
    at_scr = {"relation": "at_screening", "amount": None, "unit": None, "reference": "screening"}
    ril = therapy("specific_substance", substances=["riluzole"], tw=at_scr, timing="prior_or_current")
    assert run(p, crit(conditions=[ril])).met is TV.TRUE


# --------------------------------------------------------------------------- feine Therapieklassen & Wirkstofflisten


def test_fine_therapy_classes_from_atc_and_multi_parents():
    egfr = classes_from_atc(["L01EB04"])  # Osimertinib
    assert {"egfr_tki", "tyrosine_kinase_inhibitor", "targeted_therapy"} <= egfr
    tuc = classes_from_atc(["L01EH03"])  # Tucatinib: HER2-TKI = TKI und HER2-gerichtet
    assert {"her2_tki", "tyrosine_kinase_inhibitor", "her2_targeted"} <= tuc
    tdxd = classes_from_atc(["L01FD04"])  # Trastuzumab deruxtecan
    assert {"anti_her2_antibody", "her2_targeted"} <= tdxd
    assert "pd1_pdl1_inhibitor" in classes_from_atc(["L01FF02"])
    assert "immunotherapy" in therapy_class_closure({"pd1_pdl1_inhibitor"})
    assert "cdk46_inhibitor" in classes_from_atc(["L01EF02"]) and "aromatase_inhibitor" in classes_from_atc(["L02BG04"])


def test_fine_class_criteria_against_profile():
    p = profile("P2-mamma-hr-pos")  # Letrozol (L02BG04) + Ribociclib (L01EF02)
    assert run(p, crit(conditions=[therapy("cdk46_inhibitor")])).met is TV.TRUE
    assert run(p, crit(conditions=[therapy("aromatase_inhibitor")])).met is TV.TRUE
    assert run(p, crit(conditions=[therapy("parp_inhibitor")])).met is TV.FALSE
    assert run(p, crit(conditions=[therapy("her2_targeted")])).met is TV.FALSE


def test_substances_scope():
    p = profile("P2-mamma-hr-pos")  # Ribociclib
    named = ["palbociclib", "abemaciclib"]
    exhaustive = therapy("cdk46_inhibitor", substances=named, scope="exhaustive")
    examples = therapy("cdk46_inhibitor", substances=named, scope="examples")
    unspecified = therapy("cdk46_inhibitor", substances=named, scope="unspecified")
    assert run(p, crit(conditions=[exhaustive])).met is TV.FALSE
    assert run(p, crit(conditions=[examples])).met is TV.TRUE  # „z. B.“ bei enger Klasse: jeder CDK4/6-Hemmer
    assert run(p, crit(conditions=[unspecified])).met is TV.UNKNOWN
    # „z. B.“ bei grober Klasse (targeted_therapy) bleibt offen
    broad = therapy("targeted_therapy", substances=["olaparib"], scope="examples")
    assert run(p, crit(conditions=[broad])).met is TV.UNKNOWN


# --------------------------------------------------------------------------- Herabstufung ungeprüfter Nein-Urteile


def test_unreviewed_false_is_downgraded_only_in_risky_categories():
    p = profile("P2-mamma-hr-pos")
    parp_prior = crit(conditions=[therapy("parp_inhibitor")], category="prior_therapy")
    r = run(p, parp_prior)
    assert r.met is TV.UNKNOWN and r.unknown_cause == "unreviewed" and r.core is TV.FALSE
    assert run(p, dict(parp_prior, review_status="confirmed")).met is TV.FALSE
    assert run(p, parp_prior, downgrade=False).met is TV.FALSE
    lab = crit(conditions=[obs("hemoglobin", "ge", 14, "g/dL")], category="laboratory")
    assert run(p, lab).met is TV.FALSE  # Laborwerte: kein Herabstufen


def test_downgraded_diagnosis_still_marks_mismatch():
    p = profile("P1-nsclc-egfr")
    breast = crit(conditions=[cond(C50)], category="primary_diagnosis")
    m = match_trial(p, TRIAL, {"cohorts": [], "criteria": [breast]}, REF)
    assert m.status == "diagnosis_mismatch"
    assert m.results[0].met is TV.UNKNOWN and m.results[0].unknown_cause == "unreviewed"


# --------------------------------------------------------------------------- Kohortenkatalog


def _cohort_rs(*criteria, cohorts=("C1", "C2")):
    return {"cohorts": [{"id": k, "label": f"Kohorte {k}", "description_de": ""} for k in cohorts], "criteria": list(criteria)}


def test_cohort_with_matching_diagnosis_wins_over_downgraded_one():
    p = profile("P1-nsclc-egfr")
    nsclc = {**crit(conditions=[cond(C34)], category="primary_diagnosis"), "id": "I1", "cohorts": ["C1"]}
    hb = {**crit(conditions=[obs("hemoglobin", "ge", 25, "g/dL")], category="laboratory"), "id": "I2", "cohorts": ["C1"]}
    breast = {**crit(conditions=[cond(C50)], category="primary_diagnosis"), "id": "I3", "cohorts": ["C2"]}
    m = match_trial(p, TRIAL, _cohort_rs(nsclc, hb, breast), REF)
    # C2 hätte nur „offen“ (herabgestuft), C1 ein echtes „nein“ beim Labor. Trotzdem gilt C1: die Diagnose passt.
    assert m.cohort == "C1" and m.status in ("not_eligible", "possibly_eligible")


def test_empty_cohort_from_catalog_is_a_candidate():
    p = profile("P1-nsclc-egfr")
    common = {**crit(conditions=[cond(C34)], category="primary_diagnosis"), "id": "I1"}
    hb = {**crit(conditions=[obs("hemoglobin", "ge", 25, "g/dL")], category="laboratory"), "id": "I2", "cohorts": ["C1"]}
    m = match_trial(p, TRIAL, _cohort_rs(common, hb), REF)
    assert m.cohort == "C2"  # C2 hat keine eigenen Kriterien, gilt aber als eigene Kohorte


def test_cohort_tie_uses_catalog_order():
    p = profile("P1-nsclc-egfr")
    common = {**crit(conditions=[cond(C34)], category="primary_diagnosis"), "id": "I1"}
    m = match_trial(p, TRIAL, _cohort_rs(common, cohorts=("C2", "C1")), REF)
    assert m.cohort == "C2"


def test_validation_catches_unknown_cohort_reference():
    rs = json.loads((STRUCTURED_DIR / "NCT04108936.json").read_text())["rule_set"]
    rs = copy.deepcopy(rs)
    rs["criteria"][0]["cohorts"] = ["C99"]
    assert any("C99" in i for i in validate_rule_set(rs))


# --------------------------------------------------------------------------- Migration


def _v01_rule_set():
    def c(cid, category, conds, cohort=None):
        return {"id": cid, "type": "inclusion", "cohort": cohort, "original_text": "", "summary_de": "", "category": category,
                "formalizability": "full", "logic": "all", "conditions": conds, "remainder_logic": None,
                "not_formalized_reason": None, "patient_question_de": None, "confidence": "high"}
    lung = {"kind": "condition", "negated": False, "label": "NSCLC", "clinical_status": "active", "time_window": None,
            "codes": [{"system": "ICD-10-GM", "code": "C34", "display": ""}, {"system": "ICD-O-3-M", "code": "8070/3", "display": ""},
                      {"system": "SNOMED-CT", "code": "254637007", "display": ""}]}
    other = {"kind": "condition", "negated": False, "label": "Other malignancy", "clinical_status": "any", "time_window": None,
             "codes": [{"system": "ICD-10-GM", "code": "C00-C97", "display": ""}]}
    tki = {"kind": "therapy", "negated": False, "label": "EGFR TKI", "therapy_class": "targeted_therapy",
           "substances": ["osimertinib"], "atc_codes": [], "timing": "prior", "time_window": None,
           "lines_comparator": None, "lines_value": None, "setting": None, "outcome": "any"}
    bm = {"kind": "biomarker", "negated": False, "label": "PD-L1", "marker": "PD-L1", "result": "other", "variant": None,
          "comparator": "ge", "value": 50, "unit": "%"}
    return {"schema_version": "0.1.0", "nct_id": "NCT00000000", "criteria_hash": "x",
            "generator": {"model": "m", "effort": "high", "generated_at": "2026-12-01T00:00:00+00:00"},
            "criteria": [c("I1", "primary_diagnosis", [lung]), c("I2", "prior_therapy", [tki], "Part B"),
                         c("I3", "biomarker", [bm], "Part A"), {**c("E1", "comorbidity", [other]), "type": "exclusion"}],
            "trial_notes": ""}


def test_migrate_rule_set_v01():
    new, notes = migrate_rule_set_v01(_v01_rule_set())
    assert new["schema_version"] == SCHEMA_VERSION and not validate_rule_set(new)
    assert new["cohorts"] == [{"id": "C1", "label": "Part B", "description_de": ""}, {"id": "C2", "label": "Part A", "description_de": ""}]
    by_id = {c["id"]: c for c in new["criteria"]}
    lung = by_id["I1"]["conditions"][0]
    assert lung["codes"] == [{"system": "ICD-10-GM", "code": "C34", "display": ""}]
    assert lung["histology_include"] == ["squamous_cell_carcinoma"] and lung["other_malignancy"] is False
    assert by_id["E1"]["conditions"][0]["other_malignancy"] is True
    assert by_id["I2"]["cohorts"] == ["C1"] and by_id["I2"]["conditions"][0]["substances_scope"] == "unspecified"
    assert by_id["I3"]["conditions"][0]["value_high"] is None
    assert all(c["review_status"] == "unreviewed" for c in new["criteria"])
    assert new["generator"]["migrated_from"] == "0.1.0" and any("SNOMED" in n for n in notes)
    # idempotent
    again, notes2 = migrate_rule_set_v01(new)
    assert again == new and notes2 == []


def test_migrate_profile_v01():
    old = {"conditions": [{"label": "x", "primary": True, "codes": [
        {"system": "ICD-10-GM", "code": "C34.1", "display": ""}, {"system": "ICD-O-3-M", "code": "8140/3", "display": ""},
        {"system": "SNOMED-CT", "code": "254637007", "display": ""}]}]}
    new = migrate_profile_v01(old)
    assert new["conditions"][0]["codes"] == [{"system": "ICD-10-GM", "code": "C34.1", "display": ""}]
    assert new["conditions"][0]["histology"] == "adenocarcinoma"


def test_all_shipped_rule_sets_are_v02_and_fixtures_clean():
    for f in sorted(STRUCTURED_DIR.glob("NCT*.json")):
        rs = json.loads(f.read_text())["rule_set"]
        assert rs["schema_version"] == SCHEMA_VERSION
        issues = [i for i in validate_rule_set(rs) if i.startswith("schema:")]
        assert not issues, (f.name, issues)
        for c in rs["criteria"]:
            for cnd in c["conditions"]:
                for code in cnd.get("codes", []):
                    assert code["system"] in ("ICD-10-GM", "ORPHA", "OTHER")
    for f in (FIXTURES_DIR / "patients").glob("*.json"):
        p = json.loads(f.read_text())
        assert all(code["system"] in ("ICD-10-GM", "ORPHA", "OTHER") for pc in p["conditions"] for code in pc["codes"])
