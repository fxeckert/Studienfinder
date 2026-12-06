"""Kriterien aus den Registerfeldern (Alter, Geschlecht): Originaltext aus Feld und Wert, kein Platzhalter."""

import json

from studienfinder.config import STRUCTURED_DIR
from studienfinder.ingest.ctgov import normalize_study
from studienfinder.structuring.structurer import registry_criteria, registry_field_text


def trial(**elig) -> dict:
    base = {"min_age_years": None, "max_age_years": None, "sex": "ALL"}
    return {"nct_id": "NCT00000000", "eligibility": {**base, **elig}}


def test_age_text_uses_registry_values_as_delivered():
    t = trial(min_age_years=18.0, max_age_years=0.5, minimum_age="18 Years", maximum_age="6 Months")
    [s1] = registry_criteria(t, [])
    assert s1["id"] == "S1" and s1["category"] == "demographics"
    assert s1["original_text"] == "Minimum Age: 18 Years; Maximum Age: 6 Months"
    assert not s1["original_text"].startswith("Registry:")


def test_age_text_without_raw_fields_uses_the_same_notation():
    """Vor dem Feld ``minimum_age`` normalisierte Daten: Schreibweise aus dem Jahreswert."""
    [s1] = registry_criteria(trial(min_age_years=18.0), [])
    assert s1["original_text"] == "Minimum Age: 18 Years" and s1["summary_de"] == "Mindestalter 18 Jahre"
    [s1] = registry_criteria(trial(max_age_years=17.0, maximum_age=" 17 Years "), [])
    assert s1["original_text"] == "Maximum Age: 17 Years" and s1["summary_de"] == "Höchstalter 17 Jahre"


def test_sex_text_names_the_registry_field():
    [s2] = registry_criteria(trial(sex="FEMALE"), [])
    assert (s2["id"], s2["original_text"], s2["summary_de"]) == ("S2", "Sex: Female", "Nur Frauen")
    [s2] = registry_criteria(trial(sex="MALE"), [])
    assert (s2["original_text"], s2["summary_de"]) == ("Sex: Male", "Nur Männer")
    assert registry_criteria(trial(sex="ALL"), []) == []


def test_no_registry_criterion_when_the_text_has_its_own_condition():
    llm = [{"cohorts": [], "conditions": [{"kind": "age"}, {"kind": "sex"}]}]
    assert registry_criteria(trial(min_age_years=18.0, sex="FEMALE"), llm) == []
    assert registry_field_text({"sex": "FEMALE"}, "sex") == "Sex: Female"


def test_ingest_keeps_raw_age_fields():
    study = {"protocolSection": {
        "identificationModule": {"nctId": "NCT00000000", "briefTitle": "Fiktive Studie"},
        "eligibilityModule": {"eligibilityCriteria": "Inclusion: adults", "sex": "ALL",
                              "minimumAge": "18 Years", "maximumAge": "6 Months"},
    }}
    elig = normalize_study(study)["eligibility"]
    assert (elig["minimum_age"], elig["maximum_age"]) == ("18 Years", "6 Months")
    assert (elig["min_age_years"], elig["max_age_years"]) == (18.0, 0.5)


def test_published_rule_sets_still_carry_the_old_placeholders():
    """Bestand: Die versionierten Regelpakete (und damit der Start-Snapshot) tragen noch die Platzhalter. Erkennbar
    sind diese Kriterien nur über ID S1/S2 und Kategorie ``demographics``, nie über den Text allein."""
    seen = 0
    for f in sorted(STRUCTURED_DIR.glob("NCT*.json")):
        for c in json.loads(f.read_text()).get("rule_set", {}).get("criteria", []):
            if c["id"] in ("S1", "S2"):
                seen += 1
                assert c["category"] == "demographics" and c["original_text"].startswith("Registry:")
    assert seen > 0
