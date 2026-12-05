"""Veröffentlichungsformat: Signatur, Manipulation, Rollback-Schutz, Inhaltsadressierung, Kurztexte.

Tests ohne Kurztexte übergeben ``texts_path`` ausdrücklich (fehlende Datei oder leeres Dokument), nie den Standard:
der zeigt auf die versionierte, gefüllte ``data/display/texts_de.json``. Ebenso wird ``data_as_of`` gesetzt, damit
kein Test die lokale Datenbank braucht oder anlegt.
"""

import copy
import datetime as dt
import gzip
import hashlib
import json

import pytest
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey

from studienfinder import cli, display_texts
from studienfinder.config import FIXTURES_DIR, REPO_DIR, SAMPLE_DIR, STRUCTURED_DIR, TEXTS_DE_PATH
from studienfinder.conformance import REF, ser_match
from studienfinder.matching.engine import match_trial
from studienfinder.publish import DISPLAY_TEXTS_NOTICE, NOTICE_TEXT, build_release, collect, public_key_raw, shard_of, verify
from studienfinder.sample import load_sample

NOW = dt.datetime(2026, 12, 5, 12, 0, tzinfo=dt.UTC)
DATA_AS_OF = "2026-12-05"
FIXTURE_DIR = REPO_DIR / "ios" / "StudienfinderAppKit" / "Tests" / "CatalogTests" / "Fixtures" / "release"
APP_SNAPSHOT_DIR = REPO_DIR / "ios" / "Studienfinder" / "Resources" / "Snapshot"
FIXTURE_NOW = dt.datetime.fromisoformat("2026-12-04T23:58:47+00:00")
FIXTURE_DATA_AS_OF = "2026-12-04"
GENERATOR = {"model": "claude-opus-5-5", "prompt_version": "texts-v1", "generated_at": "2026-12-05T10:00:00+00:00"}
# Die 21 Schlüssel eines Studieneintrags vor dem Kurztext-Format
BASE_KEYS = {
    "nct_id", "registry_ids", "title", "official_title", "acronym", "overall_status", "start_date", "last_update",
    "study_type", "phases", "conditions", "mesh_terms", "mesh_ancestors", "interventions", "sponsor", "sponsor_class",
    "brief_summary", "eligibility", "central_contacts", "sites_de", "rules",
}
TEXTS = {
    "NCT06667076": ("Amivantamab-Kombinationen bei Lungenkrebs (EGFR)",
                    "Untersucht Amivantamab mit Lazertinib oder mit Chemotherapie bei Lungenkrebs mit EGFR-Mutation."),
    "NCT07322003": ("Pridopidine bei ALS", "Vergleicht Pridopidine mit Placebo bei Erwachsenen mit ALS."),
}


def pack_trials(out, manifest) -> list[dict]:
    return [t for p in manifest["packs"] for t in json.loads(gzip.decompress((out / p["path"]).read_bytes()))["trials"]]


def sample_trials() -> dict[str, dict]:
    return {t["nct_id"]: t for t in load_sample()}


def text_entry(nct: str, trial: dict, **changes) -> dict:
    short, one = TEXTS[nct]
    e = {"short_title_de": short, "one_liner_de": one, "origin": "ai_generated", "review_status": "unreviewed",
         "generator": dict(GENERATOR), "source_hash": display_texts.source_hash(trial)}
    e.update(changes)
    return e


def write_texts(path, trials: dict) -> None:
    display_texts.write_document(path, {"format_version": 1, "trials": trials})


@pytest.fixture(scope="module")
def release(tmp_path_factory):
    out = tmp_path_factory.mktemp("release")
    key = Ed25519PrivateKey.generate()
    res = build_release(out, key, now=NOW, texts_path=out.parent / "fehlt.json", data_as_of=DATA_AS_OF)
    return out, key, res


def test_signature_valid_and_tamper_detected(release):
    out, key, _ = release
    mbytes = (out / "manifest.json").read_bytes()
    sig = (out / "manifest.sig").read_text().strip()
    assert verify(mbytes, sig, public_key_raw(key))
    tampered = mbytes.replace(b'"mode": "normal"', b'"mode": "disabled"')
    assert tampered != mbytes and not verify(tampered, sig, public_key_raw(key))
    assert not verify(mbytes, sig, public_key_raw(Ed25519PrivateKey.generate()))


def test_packs_are_content_addressed_and_complete(release):
    out, _, res = release
    m = json.loads((out / "manifest.json").read_text())
    total = 0
    for p in m["packs"]:
        blob = (out / p["path"]).read_bytes()
        assert hashlib.sha256(blob).hexdigest() == p["sha256"] and len(blob) == p["bytes"]
        pack = json.loads(gzip.decompress(blob))
        assert pack["rule_schema_version"] == m["rule_schema_version"]
        for t in pack["trials"]:
            assert shard_of(t["nct_id"], 16) == pack["shard"]
            assert t["rules"]["cohorts"] is not None and t["eligibility"]["criteria_text"]
            for c in t["rules"]["criteria"]:
                for cond in c["conditions"]:
                    assert all(code["system"] in ("ICD-10-GM", "ORPHA", "OTHER") for code in cond.get("codes", []))
        total += len(pack["trials"])
    assert total == m["trial_count"] == 25
    assert m["expires_at"] > m["generated_at"] and m["sequence"] == 1
    assert m["data_as_of"] == DATA_AS_OF and m["sources"][0]["retrieved_at"] == DATA_AS_OF
    assert (out / "NOTICE.txt").read_text().startswith("Studienfinder")


def test_sequence_increases_and_output_is_deterministic(release):
    out, key, _ = release
    first = json.loads((out / "manifest.json").read_text())
    second = build_release(out, key, now=NOW, texts_path=None, data_as_of=DATA_AS_OF)["manifest"]
    assert second["sequence"] == first["sequence"] + 1
    assert [p["sha256"] for p in second["packs"]] == [p["sha256"] for p in first["packs"]]
    with pytest.raises(ValueError):
        build_release(out, key, now=NOW, sequence=1, texts_path=None, data_as_of=DATA_AS_OF)  # Rollback auf eine alte Nummer


def test_places_and_sites_use_german_names_without_duplicates(release):
    out, _, res = release
    m = json.loads((out / "manifest.json").read_text())
    places = json.loads(gzip.decompress((out / m["places"]["path"]).read_bytes()))["places"]
    names = [p["name"] for p in places]
    assert m["places"]["count"] == len(places)
    assert len({n.casefold() for n in names}) == len(names)
    assert not {"Cologne", "Munich", "Hanover", "Nuremberg", "Giesen", "Giessen", "Frankfurt"} & set(names)
    assert {"Köln", "München", "Hannover", "Nürnberg", "Gießen", "Frankfurt am Main"} <= set(names)
    by_name = {p["name"]: p for p in places}
    assert abs(by_name["München"]["lat"] - 48.14) < 0.1 and abs(by_name["Frankfurt am Main"]["lon"] - 8.68) < 0.1
    sites = [s for p in m["packs"] for t in json.loads(gzip.decompress((out / p["path"]).read_bytes()))["trials"]
             for s in t["sites_de"]]
    assert not [s["facility"] for s in sites if "ID#" in (s["facility"] or "")]
    assert not {"Cologne", "Munich", "Hanover", "Nuremberg", "Giesen", "Giessen", "Traunstrein"} & {s["city"] for s in sites}
    assert all(s["zip"] is None or len(s["zip"]) == 5 for s in sites)
    assert any("München" in n for n in res["notes"])  # korrigierte Registerkoordinaten werden gemeldet


# --------------------------------------------------------------------------- ohne Kurztexte: Format wie bisher


def test_without_texts_exactly_the_previous_keys(release, tmp_path):
    out, _, res = release
    m = json.loads((out / "manifest.json").read_text())
    assert all(set(t) == BASE_KEYS for t in pack_trials(out, m)) and len(BASE_KEYS) == 21
    assert res["display_text_count"] == 0 and "von KI erstellt" not in (out / "NOTICE.txt").read_text()
    assert any("Datei fehlt" in n for n in res["notes"])
    empty = tmp_path / "leer.json"
    write_texts(empty, {})
    entries, _ = collect(texts_path=empty)
    assert len(entries) == 25 and all(set(e) == BASE_KEYS for e in entries)
    entries_none, _ = collect(texts_path=None)
    assert entries_none == entries


def test_release_matches_ios_fixture_bytes(tmp_path):
    """Belegt „byte-identisch“: ``build_release`` aus dem Repo-Stand mit der versionierten Textdatei und den
    Parametern des Start-Snapshots (8.5 Schritt 5) ergibt dieselben Pakete, dieselbe Ortsliste, dasselbe Manifest und
    dieselbe NOTICE wie die Test-Fixture. Damit fällt auf, wenn Texte oder Studiendaten ohne neuen Snapshot geändert
    wurden. Nur der Signierschlüssel ist ein anderer (der Entwicklungsschlüssel wird hier nicht gelesen).
    Zusätzlich: Ohne Texte unterscheiden sich die Studieneinträge nur durch das fehlende ``display_texts``."""
    if not (FIXTURE_DIR / "manifest.json").exists() or not (SAMPLE_DIR / "index.json").exists() or not STRUCTURED_DIR.exists():
        pytest.skip("Fixture-Manifest oder Studiendaten (data/sample, data/structured) fehlen")
    fixture = json.loads((FIXTURE_DIR / "manifest.json").read_text())
    fixture_trials = pack_trials(FIXTURE_DIR, fixture)
    assert sum("display_texts" in t for t in fixture_trials) == len(fixture_trials) == 25
    out = tmp_path / "release"
    res = build_release(out, Ed25519PrivateKey.generate(), now=FIXTURE_NOW, sequence=1,
                        texts_path=TEXTS_DE_PATH, data_as_of=FIXTURE_DATA_AS_OF)
    assert res["display_text_count"] == 25
    m = res["manifest"]
    assert [(p["id"], p["sha256"], p["bytes"]) for p in m["packs"]] == \
        [(p["id"], p["sha256"], p["bytes"]) for p in fixture["packs"]]
    assert m["places"] == fixture["places"]
    for p in fixture["packs"]:
        assert (out / p["path"]).read_bytes() == (FIXTURE_DIR / p["path"]).read_bytes()
    assert (out / m["places"]["path"]).read_bytes() == (FIXTURE_DIR / fixture["places"]["path"]).read_bytes()
    assert {k: v for k, v in m.items() if k != "key_id"} == {k: v for k, v in fixture.items() if k != "key_id"}
    assert (out / "NOTICE.txt").read_bytes() == (FIXTURE_DIR / "NOTICE.txt").read_bytes()

    plain = tmp_path / "ohne-texte"
    res_plain = build_release(plain, Ed25519PrivateKey.generate(), now=FIXTURE_NOW, sequence=1,
                              texts_path=tmp_path / "fehlt.json", data_as_of=FIXTURE_DATA_AS_OF)
    assert res_plain["display_text_count"] == 0
    stripped = sorted(({k: v for k, v in t.items() if k != "display_texts"} for t in fixture_trials),
                      key=lambda t: t["nct_id"])
    assert sorted(pack_trials(plain, res_plain["manifest"]), key=lambda t: t["nct_id"]) == stripped
    assert res_plain["manifest"]["places"] == fixture["places"]


def test_app_snapshot_equals_test_fixture():
    """Start-Snapshot im App-Bundle und Test-Fixture sind dasselbe Release (P6 erneuert beide gemeinsam)."""
    if not (FIXTURE_DIR / "manifest.json").exists() or not (APP_SNAPSHOT_DIR / "manifest.json").exists():
        pytest.skip("Snapshot oder Fixture fehlt")
    for name in ("manifest.json", "manifest.sig", "NOTICE.txt"):
        assert (APP_SNAPSHOT_DIR / name).read_bytes() == (FIXTURE_DIR / name).read_bytes(), name
    fixture = json.loads((FIXTURE_DIR / "manifest.json").read_text())
    for path in [p["path"] for p in fixture["packs"]] + [fixture["places"]["path"]]:
        assert (APP_SNAPSHOT_DIR / path.split("/")[-1]).read_bytes() == (FIXTURE_DIR / path).read_bytes(), path


# --------------------------------------------------------------------------- mit Kurztexten


def test_texts_only_for_affected_trials(tmp_path):
    trials = sample_trials()
    path = tmp_path / "texts.json"
    write_texts(path, {nct: text_entry(nct, trials[nct]) for nct in TEXTS})
    out = tmp_path / "release"
    res = build_release(out, Ed25519PrivateKey.generate(), now=NOW, texts_path=path, data_as_of=DATA_AS_OF)
    by_id = {t["nct_id"]: t for t in pack_trials(out, res["manifest"])}
    assert res["display_text_count"] == 2 and len(by_id) == 25
    for nct, t in by_id.items():
        if nct in TEXTS:
            assert set(t) == BASE_KEYS | {"display_texts"}
            d = t["display_texts"]
            assert (d["short_title_de"], d["one_liner_de"]) == TEXTS[nct]
            assert d["origin"] == "ai_generated" and d["review_status"] == "unreviewed"
            assert d["generator"]["model"] == "claude-opus-5-5" and d["generator"] == GENERATOR
            assert "source_hash" not in d
        else:
            assert set(t) == BASE_KEYS, nct
    notice = (out / "NOTICE.txt").read_text()
    assert "Deutsche Kurztitel und Einzeiler je Studie: von KI erstellt" in notice
    assert notice == NOTICE_TEXT.format(data_as_of=DATA_AS_OF, sequence=1, generated_at=NOW.isoformat(),
                                        display_texts_notice=DISPLAY_TEXTS_NOTICE)
    assert any("2 von 25 Studien" in n for n in res["notes"])


@pytest.mark.parametrize(("changes", "expected"), [
    ({"source_hash": "0000000000000000"}, "source_hash veraltet"),
    ({"short_title_de": "Neue Hoffnung bei ALS"}, "verbotenes Muster"),
    ({"one_liner_de": "Vergleicht Pridopidine mit Placebo. Für Erwachsene mit ALS."}, "mehr als ein Satz"),
    ({"origin": "human"}, "origin"),
    ({"short_title_de": "", "one_liner_de": ""}, "Kurztitel fehlt"),  # Gerüst
])
def test_stale_or_failing_text_is_omitted_with_note(tmp_path, changes, expected):
    trials = sample_trials()
    path = tmp_path / "texts.json"
    write_texts(path, {
        "NCT06667076": text_entry("NCT06667076", trials["NCT06667076"]),
        "NCT07322003": text_entry("NCT07322003", trials["NCT07322003"], **changes),
    })
    notes: list[str] = []
    entries, problems = collect(notes=notes, texts_path=path)
    by_id = {e["nct_id"]: e for e in entries}
    assert problems == [] and len(entries) == 25  # kein Release-Stopp
    assert "display_texts" in by_id["NCT06667076"] and "display_texts" not in by_id["NCT07322003"]
    assert any(n.startswith("NCT07322003: Kurztext nicht veröffentlicht") and expected in n for n in notes), notes


def test_stale_hash_when_only_interventions_change(tmp_path, monkeypatch):
    trials = sample_trials()
    path = tmp_path / "texts.json"
    write_texts(path, {"NCT07322003": text_entry("NCT07322003", trials["NCT07322003"])})
    changed = copy.deepcopy(list(trials.values()))
    for t in changed:
        if t["nct_id"] == "NCT07322003":
            t["interventions"] = [*t["interventions"], {"type": "DRUG", "name": "Riluzol"}]
    monkeypatch.setattr("studienfinder.publish.load_sample", lambda: changed)
    notes: list[str] = []
    entries, _ = collect(notes=notes, texts_path=path)
    assert not any("display_texts" in e for e in entries)
    assert any("NCT07322003" in n and "source_hash veraltet" in n for n in notes)


def test_engine_ignores_display_texts():
    """``ser_match`` für P1–P3 ist mit und ohne ``display_texts`` gleich (die Engine liest das Feld nicht)."""
    entries, _ = collect(texts_path=None)
    with_texts = copy.deepcopy(entries)
    for t in with_texts:
        t["display_texts"] = {"short_title_de": "Kurztitel einer Studie", "one_liner_de": "Untersucht etwas bei etwas.",
                              "origin": "ai_generated", "review_status": "unreviewed", "generator": dict(GENERATOR)}
    for pid in ("P1-nsclc-egfr", "P2-mamma-hr-pos", "P3-als"):
        profile = json.loads((FIXTURES_DIR / "patients" / f"{pid}.json").read_text())
        plain = [ser_match(match_trial(profile, t, t["rules"], REF)) for t in entries]
        texted = [ser_match(match_trial(profile, t, t["rules"], REF)) for t in with_texts]
        assert plain == texted, pid


# --------------------------------------------------------------------------- Kommandozeile


def publish_args(tmp_path, *extra) -> list[str]:
    return ["publish", "--out", str(tmp_path / "out"), "--key", str(tmp_path / "test.key"), "--sequence", "1",
            "--generated-at", "2026-12-04T23:58:47+00:00", *extra]


def test_cli_publish_passes_texts_and_data_as_of(tmp_path, monkeypatch):
    seen: dict = {}

    def fake_build_release(out_dir, key, **kwargs):
        seen.update(kwargs)
        raise SystemExit(0)

    monkeypatch.setattr("studienfinder.publish.build_release", fake_build_release)
    with pytest.raises(SystemExit):
        cli.main(publish_args(tmp_path, "--no-texts", "--data-as-of", "2026-12-04"))
    assert seen["texts_path"] is None and seen["data_as_of"] == "2026-12-04"
    with pytest.raises(SystemExit):
        cli.main(publish_args(tmp_path, "--texts", str(tmp_path / "t.json")))
    assert seen["texts_path"] == tmp_path / "t.json" and seen["data_as_of"] is None
    with pytest.raises(SystemExit):
        cli.main(publish_args(tmp_path))
    assert seen["texts_path"] == TEXTS_DE_PATH


@pytest.mark.parametrize("extra", [("--no-texts", "--texts", "x.json"), ("--data-as-of", "04.12.2026")])
def test_cli_publish_rejects_invalid_options(tmp_path, extra):
    with pytest.raises(SystemExit) as exc:
        cli.main(publish_args(tmp_path, *extra))
    assert exc.value.code == 2


def test_cli_publish_runs_with_tmp_paths(tmp_path, capsys):
    trials = sample_trials()
    texts = tmp_path / "texts.json"
    write_texts(texts, {"NCT07322003": text_entry("NCT07322003", trials["NCT07322003"])})
    assert cli.main(publish_args(tmp_path, "--no-texts", "--data-as-of", "2026-12-04")) == 0
    m = json.loads((tmp_path / "out" / "manifest.json").read_text())
    assert m["data_as_of"] == "2026-12-04" and not any("display_texts" in t for t in pack_trials(tmp_path / "out", m))
    assert "Kurztexte: 0 von 25" in capsys.readouterr().out
    assert cli.main(publish_args(tmp_path, "--texts", str(texts), "--data-as-of", "2026-12-04", "--sequence", "2")) == 0
    m = json.loads((tmp_path / "out" / "manifest.json").read_text())
    assert [t["nct_id"] for t in pack_trials(tmp_path / "out", m) if "display_texts" in t] == ["NCT07322003"]
    assert "Kurztexte: 1 von 25" in capsys.readouterr().out


def test_cli_texts_stub_and_check(tmp_path, capsys):
    path = tmp_path / "display" / "texts.json"
    assert cli.main(["texts", "check", "--texts", str(path)]) == 2  # Datei fehlt
    write_texts(path, {})
    assert cli.main(["texts", "check", "--texts", str(path)]) == 0
    assert "0 Texte ohne Befund, 0 mit Befund; 25 von 25 Studien ohne Eintrag" in capsys.readouterr().out
    assert cli.main(["texts", "stub", "--texts", str(path)]) == 0
    doc = display_texts.load_document(path)
    assert len(doc["trials"]) == 25 and all(display_texts.is_stub(e) for e in doc["trials"].values())
    capsys.readouterr()
    assert cli.main(["texts", "check", "--texts", str(path)]) == 1  # Gerüste: Texte fehlen
    assert "0 Texte ohne Befund, 25 mit Befund; 0 von 25 Studien ohne Eintrag" in capsys.readouterr().out
    trials = sample_trials()
    doc["trials"]["NCT07322003"] = text_entry("NCT07322003", trials["NCT07322003"])
    doc["trials"]["NCT99999999"] = text_entry("NCT07322003", trials["NCT07322003"])  # Studie nicht im Katalog
    display_texts.write_document(path, doc)
    assert cli.main(["texts", "stub", "--texts", str(path)]) == 0  # nichts zu ergänzen, nichts überschrieben
    assert display_texts.load_document(path) == doc
    capsys.readouterr()
    assert cli.main(["texts", "check", "--texts", str(path)]) == 1
    out = capsys.readouterr().out
    assert "1 Texte ohne Befund, 24 mit Befund" in out and "NCT99999999  Hinweis" in out
