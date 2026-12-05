"""Deutsche Kurztexte: Quell-Hash, Datei, Lint-Regeln aus Bauplan 8.5, Herkunftsangaben."""

import copy
import json

import pytest

from studienfinder import display_texts as dtx
from studienfinder.config import TEXTS_DE_PATH

TRIAL = {
    "nct_id": "NCT06667076",
    "title": "A Study of Amivantamab in Combination With Lazertinib",
    "official_title": "A Phase 2b, Open-Label, Two-cohort Study of Subcutaneous Amivantamab",
    "acronym": "COPERNICUS",
    "brief_summary": "The primary purpose of the study is to assess how well amivantamab works.",
    "conditions": ["Carcinoma, Non-Small-Cell Lung"],
    "interventions": [{"type": "DRUG", "name": "Amivantamab"}, {"type": "DRUG", "name": "Lazertinib"}],
    "sponsor": "Janssen Research & Development, LLC",
    "study_type": "INTERVENTIONAL",
}
GENERATOR = {"model": "claude-opus-5-5", "prompt_version": "texts-v1", "generated_at": "2026-12-05T10:00:00+00:00"}


def entry(**changes) -> dict:
    e = {
        "short_title_de": "Amivantamab-Kombinationen bei Lungenkrebs (EGFR)",
        "one_liner_de": "Untersucht Amivantamab mit Lazertinib oder mit Chemotherapie bei EGFR-Lungenkrebs.",
        "origin": "ai_generated", "review_status": "unreviewed", "generator": dict(GENERATOR),
        "source_hash": dtx.source_hash(TRIAL),
    }
    e.update(changes)
    return e


def labels(found: list[str]) -> str:
    return " | ".join(found)


# --------------------------------------------------------------------------- source_hash


def test_source_hash_is_short_stable_and_covers_interventions():
    h = dtx.source_hash(TRIAL)
    assert len(h) == 16 and int(h, 16) >= 0 and h == dtx.source_hash(copy.deepcopy(TRIAL))
    changed = copy.deepcopy(TRIAL)
    changed["interventions"][1]["name"] = "Osimertinib"  # nur die Interventionen ändern sich
    assert dtx.source_hash(changed) != h
    for field in ("title", "official_title", "brief_summary", "conditions"):
        other = copy.deepcopy(TRIAL)
        other[field] = other[field] + ["x"] if isinstance(other[field], list) else other[field] + " x"
        assert dtx.source_hash(other) != h, field


def test_source_hash_ignores_fields_outside_the_source_and_missing_lists():
    other = dict(TRIAL, sponsor="Andere", acronym="X", phases=["PHASE3"])
    assert dtx.source_hash(other) == dtx.source_hash(TRIAL)
    no_lists = {k: v for k, v in TRIAL.items() if k not in ("conditions", "interventions")}
    assert dtx.source_hash(no_lists) == dtx.source_hash(dict(no_lists, conditions=None, interventions=[]))


# --------------------------------------------------------------------------- Datei


def test_load_texts_missing_or_none_is_empty(tmp_path):
    assert dtx.load_texts(tmp_path / "fehlt.json") == {}
    assert dtx.load_texts(None) == {}


@pytest.mark.parametrize("content", ["{", "[]", '{"format_version": 2, "trials": {}}', '{"format_version": 1, "trials": []}'])
def test_load_texts_rejects_unknown_format(tmp_path, content):
    path = tmp_path / "texts.json"
    path.write_text(content)
    with pytest.raises(ValueError):
        dtx.load_texts(path)


def test_stubs_are_added_only_for_missing_trials_and_written_canonically(tmp_path):
    path = tmp_path / "display" / "texts.json"
    doc = dtx.load_document(path)
    other = dict(TRIAL, nct_id="NCT00000001")
    doc["trials"]["NCT06667076"] = entry(source_hash="veraltet")
    assert dtx.add_stubs(doc, [other, TRIAL]) == ["NCT00000001"]
    assert doc["trials"]["NCT06667076"]["source_hash"] == "veraltet"  # vorhandener Eintrag bleibt, auch veraltet
    stub = doc["trials"]["NCT00000001"]
    assert stub["short_title_de"] == stub["one_liner_de"] == "" and stub["source_hash"] == dtx.source_hash(other)
    assert dtx.is_stub(stub) and not dtx.is_stub(doc["trials"]["NCT06667076"])
    dtx.write_document(path, doc)
    text = path.read_text()
    assert text.endswith("\n") and "Lungenkrebs" in text  # UTF-8 ohne \u-Escapes
    reread = json.loads(text)
    assert list(reread["trials"]) == ["NCT00000001", "NCT06667076"]
    assert list(reread["trials"]["NCT00000001"]) == list(dtx.ENTRY_KEYS)
    assert dtx.dump_document(reread) == text
    assert "Kurztitel fehlt" in dtx.lint(stub) and "Einzeiler fehlt" in dtx.lint(stub)


# --------------------------------------------------------------------------- Lint: Form


def test_valid_entry_has_no_findings():
    assert dtx.findings(entry(), TRIAL) == []
    assert dtx.lint(entry(), TRIAL) == []


@pytest.mark.parametrize("value", ["", "   ", None])
def test_missing_texts(value):
    assert "Kurztitel fehlt" in dtx.lint(entry(short_title_de=value))
    assert "Einzeiler fehlt" in dtx.lint(entry(one_liner_de=value))


def test_text_must_be_string():
    assert "Kurztitel ist kein Text" in dtx.lint(entry(short_title_de=["Amivantamab bei Lungenkrebs"]))


@pytest.mark.parametrize(("key", "length", "ok"), [
    ("short_title_de", 14, False), ("short_title_de", 15, True), ("short_title_de", 50, True), ("short_title_de", 51, False),
    ("one_liner_de", 29, False), ("one_liner_de", 30, True), ("one_liner_de", 110, True), ("one_liner_de", 111, False),
])
def test_length_limits(key, length, ok):
    if key == "short_title_de":
        text = ("Amivantamab bei Lungenkrebs" + "a" * 60)[:length]
    else:
        text = ("Untersucht Amivantamab bei Lungenkrebs" + "a" * 120)[:length - 1] + "."
    assert len(text) == length
    found = [f for f in dtx.lint(entry(**{key: text})) if "Zeichen" in f]
    assert (found == []) == ok, found


def test_surrounding_whitespace():
    assert any("Leerraum" in f for f in dtx.lint(entry(short_title_de=" Amivantamab bei Lungenkrebs")))
    assert not any("Leerraum" in f for f in dtx.lint(entry()))


@pytest.mark.parametrize("text", [
    "Untersucht Amivantamab bei Lungenkrebs",   # kein Punkt
    "Untersucht Amivantamab bei Lungenkrebs..",  # kein einzelner Punkt
])
def test_one_liner_must_end_with_single_period(text):
    assert any("Punkt" in f for f in dtx.lint(entry(one_liner_de=text)))


@pytest.mark.parametrize(("text", "ok"), [
    ("Untersucht Amivantamab. Prüft Lazertinib bei Lungenkrebs.", False),
    ("Untersucht Amivantamab bei Lungenkrebs; prüft Lazertinib.", False),
    ("Untersucht Amivantamab bei Lungenkrebs, z. B. mit Lazertinib.", False),  # Abkürzung zählt als Satzgrenze
    ("Untersucht Amivantamab, Lazertinib und Pemetrexed bei Lungenkrebs.", True),
    ("Untersucht 2.5 mg Amivantamab bei Lungenkrebs mit Mutation C->T.", True),
])
def test_one_liner_is_exactly_one_sentence(text, ok):
    found = [f for f in dtx.lint(entry(one_liner_de=text)) if "Satz" in f]
    assert (found == []) == ok, found


@pytest.mark.parametrize("key", ["short_title_de", "one_liner_de"])
@pytest.mark.parametrize("brk", ["\n", "\r\n", " "])
def test_no_line_breaks(key, brk):
    text = entry()[key].replace(" bei ", f" bei{brk}", 1)
    assert any("Zeilenumbruch" in f for f in dtx.lint(entry(**{key: text})))


@pytest.mark.parametrize(("text", "ok"), [
    ("Amivantamab bei Lungenkrebs \U0001F3AF", False), ("Amivantamab bei Lungenkrebs ❤️", False),
    ("Amivantamab bei Lungenkrebs ⭐", False), ("Amivantamab bei Lungenkrebs (EGFR)", True),
    ("Amivantamab bei Lungenkrebs (HER2-positiv)", True),
])
def test_no_emoji(text, ok):
    found = [f for f in dtx.lint(entry(short_title_de=text)) if "Emoji" in f]
    assert (found == []) == ok


@pytest.mark.parametrize(("start", "ok"), [
    ("Untersucht", True), ("Vergleicht", True), ("Prüft", True), ("Beobachtet", True), ("Erfasst", True),
    ("Testet", False), ("Behandelt", False), ("Bietet", False),
])
def test_one_liner_starts_with_neutral_verb(start, ok):
    found = [f for f in dtx.lint(entry(one_liner_de=f"{start} Amivantamab mit Docetaxel bei Lungenkrebs.")) if "beginnt" in f]
    assert (found == []) == ok


def test_observational_study_is_observed_not_treated():
    obs = dict(TRIAL, study_type="OBSERVATIONAL")
    assert any("beginnt" in f for f in dtx.lint(entry(one_liner_de="Untersucht Gefäßbilder bei Herzkatheter-Untersuchungen."), obs))
    assert dtx.lint(entry(one_liner_de="Erfasst Gefäßbilder bei Herzkatheter-Untersuchungen und spätere Herzereignisse."), obs) == []
    assert dtx.lint(entry(one_liner_de="Beobachtet über längere Zeit Menschen nach einer Operation."), obs) == []
    treated = dtx.lint(entry(one_liner_de="Beobachtet Menschen, die mit Amivantamab behandelt werden."), obs)
    assert any("behandelt" in f for f in treated)
    # Bei interventionellen Studien ist „behandelt“ kein eigener Befund (Startverb bleibt Pflicht)
    assert not any("Beobachtungsstudie" in f for f in dtx.lint(entry(one_liner_de="Untersucht, wie Amivantamab behandelt wird."), TRIAL))


# --------------------------------------------------------------------------- Lint: verbotene Muster

# (Muster, Treffer mit Beugung, ähnliches erlaubtes Wort)
FORBIDDEN_CASES = [
    (r"%", "50 %", "50 Prozent der Dosis"),
    (r"!", "Achtung!", "Achtung"),
    (r"\bphase", "Phase 3", "Prophase"),
    (r"\bwirksam", "wirksamer", "Wirkstoff"),
    (r"\bverbesser", "verbessert", "Besserung"),
    (r"\bhilf", "hilft", "Schilfrohr"),
    (r"\bhelf", "Helfer", "behelfsmäßig"),
    (r"\bheilung", "Heilung", "Abheilung"),
    (r"\bheilt", "heilt", "Heilpflanze"),
    (r"\bheilen", "heilen", "Heilpflanze"),
    (r"\bneue?[nrsm]?\b", "neuen", "neuroendokrin"),
    (r"\binnovativ", "innovative", "Inno8"),
    (r"\bvielversprech", "vielversprechende", "versprechen"),
    (r"\bbeste[nrms]?\b", "besten", "Bestrahlung"),
    (r"\btop\b", "Top", "Topotecan"),
    (r"\bchance", "Chancen", "Chemotherapie"),
    (r"\bempf(oh|ehl)", "empfohlene", "empfindlich"),
    (r"\beinzigartig", "einzigartige", "einzige"),
    (r"\bdurchbruch", "Durchbruch", "Durchblutung"),
    (r"\bhoffnung", "Hoffnungen", "Hofgarten"),
    (r"\berfolgreich", "erfolgreiche", "Nachverfolgung"),
    (r"\bschonend", "schonende", "Schonung"),
    (r"\bsicher\b", "sicher", "Sicherheit"),
    (r"\bverträglich\b", "verträglich", "Verträglichkeit"),
    (r"\bkostenlos", "kostenlose", "Kosten"),
    (r"\bgratis\b", "gratis", "Grat"),
    (r"\bvergütung", "Vergütung", "Vergleich"),
    (r"\baufwandsentschädigung", "Aufwandsentschädigungen", "Aufwand"),
    (r"\bgeeignet", "geeignete", "gegen"),
    (r"\bpasst zu", "passt zu", "KI-angepasste"),
    (r"\bfür sie\b", "für Sie", "für sieben"),
]


def test_forbidden_cases_cover_every_pattern():
    assert [c[0] for c in FORBIDDEN_CASES] == dtx.FORBIDDEN_PATTERNS


@pytest.mark.parametrize(("pattern", "hit", "allowed"), FORBIDDEN_CASES)
@pytest.mark.parametrize("key", ["short_title_de", "one_liner_de"])
def test_forbidden_patterns(pattern, hit, allowed, key):
    def found_for(word: str) -> list[str]:
        text = f"Amivantamab {word} bei Lungenkrebs" if key == "short_title_de" else \
            f"Untersucht Amivantamab {word} bei Lungenkrebs."
        return [f for f in dtx.lint(entry(**{key: text})) if f"Muster {pattern} " in f]

    assert found_for(hit), (pattern, hit)
    assert found_for(hit.upper()), (pattern, hit.upper())  # ohne Beachtung der Groß-/Kleinschreibung
    assert not found_for(allowed), (pattern, allowed)


@pytest.mark.parametrize(("text", "ok"), [
    ("Amivantamab für Ihre Lungenkrebs-Behandlung", False), ("Sie erhalten Amivantamab bei Lungenkrebs", False),
    ("Amivantamab bei Lungenkrebs in Ihrem Zentrum", False), ("Amivantamab bei Lungenkrebs und ihre Partner", True),
    ("Amivantamab bei Lungenkrebs, wie sie Ärzte kennen", True),
])
def test_no_direct_address(text, ok):
    found = [f for f in dtx.lint(entry(short_title_de=text)) if "Anrede" in f]
    assert (found == []) == ok, found


@pytest.mark.parametrize(("sponsor", "text", "ok"), [
    ("Janssen Research & Development, LLC", "Untersucht Amivantamab von Janssen Research & Development, LLC.", False),
    ("Janssen Research & Development, LLC", "Untersucht Amivantamab von Janssen bei Lungenkrebs.", False),
    ("Hoffmann-La Roche", "Vergleicht RO7771950 von Roche mit Tucatinib bei Brustkrebs.", False),
    ("Hoffmann-La Roche", "Vergleicht RO7771950 mit Tucatinib bei Brustkrebs (HER2-positiv).", True),
    ("Technische Universität Dresden", "Untersucht Gilteritinib an einer Universität bei Leukämie.", True),
    ("University of Ulm", "Vergleicht kalorienreiche mit bedarfsgerechter Ernährung bei ALS.", True),
    (None, "Untersucht Amivantamab bei Lungenkrebs.", True),
])
def test_no_sponsor(sponsor, text, ok):
    found = [f for f in dtx.lint(entry(one_liner_de=text), dict(TRIAL, sponsor=sponsor)) if "Sponsor" in f]
    assert (found == []) == ok, found


def test_short_title_does_not_repeat_acronym():
    assert any("Akronym" in f for f in dtx.lint(entry(short_title_de="COPERNICUS: Amivantamab bei Lungenkrebs"), TRIAL))
    assert any("Akronym" in f for f in dtx.lint(entry(short_title_de="Copernicus mit Amivantamab bei Lungenkrebs"), TRIAL))
    assert not any("Akronym" in f for f in dtx.lint(entry(), TRIAL))
    hipec = dict(TRIAL, acronym="CRS/HIPEC")  # nur das ganze Akronym zählt, nicht ein Verfahrensname daraus
    assert not any("Akronym" in f for f in dtx.lint(entry(short_title_de="Operation und HIPEC bei Bauchfellkrebs"), hipec))


# --------------------------------------------------------------------------- Herkunft und Hash


@pytest.mark.parametrize(("changes", "expected"), [
    ({"origin": "human"}, "origin"),
    ({"origin": None}, "origin"),
    ({"review_status": "confirmed"}, "review_status"),
    ({"generator": None}, "generator fehlt"),
    ({"generator": {"prompt_version": "texts-v1", "generated_at": "2026-12-05T10:00:00+00:00"}}, "generator.model fehlt"),
    ({"generator": {"model": "claude-opus-5-5", "generated_at": "2026-12-05T10:00:00+00:00"}}, "generator.prompt_version fehlt"),
    ({"generator": {"model": "claude-opus-5-5", "prompt_version": "texts-v1", "generated_at": ""}}, "generator.generated_at fehlt"),
    ({"generator": dict(GENERATOR, generated_at="2026-12-05T10:00:00")}, "Zeitzone"),
    ({"generator": dict(GENERATOR, generated_at="gestern")}, "Zeitzone"),
])
def test_metadata_findings(changes, expected):
    found = dtx.findings(entry(**changes), TRIAL)
    assert any(expected in f for f in found), found


def test_stale_or_missing_source_hash():
    stale = copy.deepcopy(TRIAL)
    stale["interventions"].append({"type": "DRUG", "name": "Docetaxel"})
    assert any("source_hash veraltet" in f for f in dtx.findings(entry(), stale))
    assert "source_hash fehlt" in dtx.findings(entry(source_hash=""), TRIAL)
    assert dtx.findings("kein Objekt", TRIAL) == ["Eintrag ist kein Objekt"]


def test_public_texts_keep_source_hash_in_backend():
    pub = dtx.public_texts(entry(generator=dict(GENERATOR, extra="x")))
    assert set(pub) == {"short_title_de", "one_liner_de", "origin", "review_status", "generator"}
    assert pub["generator"] == GENERATOR and "source_hash" not in pub


# --------------------------------------------------------------------------- versionierte Datei


def test_committed_texts_file_is_well_formed():
    """Die versionierte Datei hat das Format aus 8.2; jeder ausgefüllte Text hält Lint und Herkunftsregeln ein.
    Ein veralteter source_hash ist hier kein Fehler (dann fällt die App auf den Registertitel zurück; ``studienfinder
    texts check`` meldet ihn)."""
    if not TEXTS_DE_PATH.exists():
        pytest.skip("data/display/texts_de.json fehlt")
    doc = dtx.load_document(TEXTS_DE_PATH)
    assert TEXTS_DE_PATH.read_text() == dtx.dump_document(doc)  # kanonische Schreibweise
    for nct, e in doc["trials"].items():
        assert nct.startswith("NCT") and set(e) == set(dtx.ENTRY_KEYS), nct
        if not dtx.is_stub(e):
            assert dtx.lint(e) + dtx.metadata_findings(e) == [], nct
