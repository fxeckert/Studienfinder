"""Veröffentlichungsformat für die App: signiertes Manifest, Studienpakete, Ortsliste, NOTICE.

Aufbau eines Release-Verzeichnisses (statisch, für Object Storage/CDN oder als Start-Snapshot im App-Bundle):

    manifest.json        Inhaltsverzeichnis (UTF-8, genau diese Bytes sind signiert)
    manifest.sig         Ed25519-Signatur über manifest.json, Base64 (64 Byte roh)
    packs/<sha256>.json.gz   Studien + Regeln, in Shards nach NCT-Endziffern (inhaltsadressiert)
    places/<sha256>.json.gz  Orte mit Koordinaten (aus den Zentrumsangaben des Registers), für die Entfernung
    NOTICE.txt           Quellen, Lizenzen, Verarbeitungshinweise (auch in der App unter „Quellen & Lizenzen“)

Schutz gegen Rollback und veraltete Daten: ``sequence`` steigt mit jedem Release; die App akzeptiert nur
höhere Werte und zeigt nach ``expires_at`` einen Hinweis „Datenstand veraltet“. ``app_status`` (Notabschaltung),
``notices`` (Banner) und ``suppressed_trials`` (Sperrliste für gemeldete Fehlregeln) sind sichtbare Funktionen
und werden in den Review Notes beschrieben (Guideline 2.5.2/2.5.19: reine Daten, feste Engine in der App).

Formatänderungen sind nur additiv: Ein neues Feld im Studieneintrag ist optional, ältere Apps ignorieren es.
Dafür steigt keine Versionsnummer (``pack_format_version``, ``rule_schema_version``, ``manifest_version``), sonst
würden ältere Apps ausgesperrt; die Manifest-Signatur deckt neue Inhalte über die sha256 der Pakete ab. Beispiel:
``display_texts`` (deutscher Kurztitel und Einzeiler, ``display_texts.py``) steht nur bei Studien mit gültigem Text.

Der private Signierschlüssel liegt nie im Repository. Entwicklung: ``backend/secrets/dev-signing.key``
(git-ignoriert, wird bei Bedarf erzeugt). Produktion: Schlüssel offline erzeugen, nur der öffentliche Schlüssel
kommt in die App (``key_id`` = erste 16 Hex-Zeichen von SHA-256 über den öffentlichen Schlüssel).
"""

from __future__ import annotations

import base64
import datetime as dt
import gzip
import hashlib
import json
import shutil
from pathlib import Path

from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey, Ed25519PublicKey

from . import display_texts, store
from .config import BACKEND_DIR, STRUCTURED_DIR, TEXTS_DE_PATH
from .matching.engine import MESH_AREAS
from .places import normalize_site, places_from_sites, repair_site_coordinates, repair_site_zips
from .rules_schema import SCHEMA_VERSION, validate_rule_set
from .sample import load_sample

MANIFEST_FORMAT = "studienfinder-manifest"
MANIFEST_VERSION = 1
PACK_FORMAT_VERSION = 1
DEFAULT_SHARDS = 16
VALIDITY_DAYS = 14
DEV_KEY_PATH = BACKEND_DIR / "secrets" / "dev-signing.key"
APP_VERSION_MIN = "1.0.0"

NOTICE_TEXT = """\
Studienfinder – Quellen, Lizenzen und Verarbeitung
==================================================

Datenstand der Studien: {data_as_of}
Release: {sequence} (erstellt {generated_at})

1. ClinicalTrials.gov (U.S. National Library of Medicine)
   Quelle der Studiendaten: https://clinicaltrials.gov
   Abgerufen über die öffentliche API v2 am {data_as_of}.
   Die Daten wurden verarbeitet und verändert:
   - Auswahl rekrutierender Studien mit mindestens einem Studienzentrum in Deutschland.
   - Normalisierung von Feldern (Zentren, Kontakte, Altersgrenzen, Krankheitsbereiche nach MeSH).
   - Die Ein- und Ausschlusskriterien wurden maschinell mit einem KI-Sprachmodell (Anthropic Claude)
     in prüfbare Regeln übersetzt und deutsche Kurzfassungen erzeugt. Diese Aufbereitung kann Fehler
     enthalten. Maßgeblich ist immer der Originaltext im Register und die Prüfung durch das Studienzentrum.
{display_texts_notice}   ClinicalTrials.gov ist nicht verantwortlich für diese Aufbereitung. Die NLM befürwortet weder diese App
   noch ihre Inhalte.

2. Ortskoordinaten
   Koordinaten der Studienzentren und der Ortsliste stammen aus den Zentrumsangaben von ClinicalTrials.gov.
   Ortsnamen wurden vereinheitlicht (deutsche Namen statt englischer oder umschriebener Schreibweisen).
   In Zentrumsnamen wurden umschriebene Umlaute eindeutiger deutscher Wörter zurückgeführt
   („Universität“ statt „Universitaet“).
   Liegt eine Zentrumskoordinate offensichtlich nicht am angegebenen Ort, wurde sie durch die Koordinate
   desselben Orts aus anderen Zentrumsangaben ersetzt oder, wenn es keine gibt, weggelassen.

3. Medizinische Klassifikationen
   Diagnosen werden mit Codes der ICD-10-GM bezeichnet (Bundesinstitut für Arzneimittel und
   Medizinprodukte, BfArM, im Auftrag des BMG). Wirkstoffgruppen orientieren sich an der ATC-Klassifikation
   (amtliche deutsche Fassung ATC-GM, BfArM). Die App enthält keine Texte dieser Klassifikationen, nur
   Codes und eigene laienverständliche Bezeichnungen.

Diese App ersetzt keine ärztliche Beratung. Sie trifft keine Aussage über Eignung, Nutzen oder Risiken
einer Studienteilnahme.
"""

# Nur wenn das Release Kurztexte enthält; ohne Texte bleibt die NOTICE wie vor dem Kurztext-Format.
DISPLAY_TEXTS_NOTICE = """\
   - Deutsche Kurztitel und Einzeiler je Studie: von KI erstellt aus den Registertexten, nicht fachlich
     geprüft.
"""


# --------------------------------------------------------------------------- Schlüssel


def load_or_create_dev_key(path: Path = DEV_KEY_PATH) -> Ed25519PrivateKey:
    if path.exists():
        key = serialization.load_pem_private_key(path.read_bytes(), password=None)
        assert isinstance(key, Ed25519PrivateKey)
        return key
    path.parent.mkdir(parents=True, exist_ok=True)
    key = Ed25519PrivateKey.generate()
    path.write_bytes(key.private_bytes(serialization.Encoding.PEM, serialization.PrivateFormat.PKCS8,
                                       serialization.NoEncryption()))
    path.chmod(0o600)
    return key


def public_key_raw(key: Ed25519PrivateKey | Ed25519PublicKey) -> bytes:
    pub = key.public_key() if isinstance(key, Ed25519PrivateKey) else key
    return pub.public_bytes(serialization.Encoding.Raw, serialization.PublicFormat.Raw)


def key_id(key: Ed25519PrivateKey | Ed25519PublicKey) -> str:
    return hashlib.sha256(public_key_raw(key)).hexdigest()[:16]


def verify(manifest_bytes: bytes, signature_b64: str, public_raw: bytes) -> bool:
    try:
        Ed25519PublicKey.from_public_bytes(public_raw).verify(base64.b64decode(signature_b64), manifest_bytes)
        return True
    except Exception:  # noqa: BLE001 – jede Abweichung heißt „ungültig“
        return False


# --------------------------------------------------------------------------- Pakete


def shard_of(nct_id: str, shards: int) -> int:
    return int(nct_id[-2:]) % shards


def _gz_json(obj: object) -> bytes:
    raw = json.dumps(obj, ensure_ascii=False, separators=(",", ":"), sort_keys=True, allow_nan=False).encode()
    return gzip.compress(raw, compresslevel=9, mtime=0)  # mtime=0: deterministisch, gleicher Inhalt = gleicher Hash


def trial_entry(trial: dict, rule_set: dict, texts: dict | None = None) -> dict:
    """Studie für die App: Registerdaten (nur was die App anzeigt/braucht) + Regelpaket v0.2. ``texts`` ist ein
    geprüfter Eintrag aus ``texts_de.json``; nur dann kommt das optionale Feld ``display_texts`` dazu."""
    elig = trial["eligibility"]
    gen = rule_set.get("generator", {})
    entry = {
        "nct_id": trial["nct_id"],
        "registry_ids": trial.get("registry_ids", {}),
        "title": trial["title"],
        "official_title": trial.get("official_title"),
        "acronym": trial.get("acronym"),
        "overall_status": trial.get("overall_status"),
        "start_date": trial.get("start_date"),
        "last_update": trial.get("last_update"),
        "study_type": trial.get("study_type"),
        "phases": trial.get("phases", []),
        "conditions": trial.get("conditions", []),
        "mesh_terms": trial.get("mesh_terms", []),
        "mesh_ancestors": [t for t in trial.get("mesh_ancestors", []) if t in MESH_AREAS],
        "interventions": trial.get("interventions", []),
        "sponsor": trial.get("sponsor"),
        "sponsor_class": trial.get("sponsor_class"),
        "brief_summary": trial.get("brief_summary"),
        "eligibility": {
            "sex": elig.get("sex"), "min_age_years": elig.get("min_age_years"), "max_age_years": elig.get("max_age_years"),
            "healthy_volunteers": elig.get("healthy_volunteers"), "criteria_text": elig.get("criteria_text", ""),
            "criteria_hash": elig.get("criteria_hash"),
        },
        "central_contacts": trial.get("central_contacts", []),
        # Anzeigedaten: deutscher Ortsname, bereinigter Zentrumsname, PLZ mit führender Null (siehe places.py)
        "sites_de": [
            {k: s.get(k) for k in ("facility", "city", "zip", "status", "lat", "lon", "contacts")}
            for s in map(normalize_site, trial.get("sites_de", []))
        ],
        "rules": {
            "schema_version": rule_set["schema_version"],
            "criteria_hash": rule_set["criteria_hash"],
            "generator": {k: gen.get(k) for k in ("model", "prompt_version", "generated_at", "migrated_from")},
            "cohorts": rule_set["cohorts"],
            "criteria": rule_set["criteria"],
            "trial_notes": rule_set.get("trial_notes", ""),
        },
    }
    if texts is not None:
        entry["display_texts"] = display_texts.public_texts(texts)
    return entry


def places_from_trials(trials: list[dict], notes: list[str] | None = None) -> list[dict]:
    """Ortsliste aus den Zentrumsangaben: ein Eintrag je normalisiertem Ortsnamen (Köln statt Cologne, Gießen statt
    Giessen/Giesen) mit allen PLZ und der mittleren Koordinate der plausiblen Zentren. Für „Wohnort wählen“ ohne
    Standortberechtigung und ohne externe Geodaten. Eine PLZ-Tabelle (GeoNames, CC BY 4.0) kann später dazukommen."""
    return places_from_sites((s for t in trials for s in t.get("sites_de", [])), notes)


def latest_ingest_date() -> str:
    try:
        con = store.connect()
        row = con.execute("SELECT run_at FROM ingest_runs ORDER BY run_at DESC LIMIT 1").fetchone()
        if row:
            return row[0][:10]
    except Exception:  # noqa: BLE001
        pass
    return dt.date.today().isoformat()


def collect(only_ok: bool = True, notes: list[str] | None = None,
            texts_path: Path | None = TEXTS_DE_PATH) -> tuple[list[dict], list[str]]:
    """Strukturierte Studien + Registerdaten zusammenführen. Gibt (Einträge, Befunde) zurück; Pakete mit
    Schemafehlern werden nicht veröffentlicht (Gate). Hinweise zu korrigierten Zentrumskoordinaten und nicht
    bestätigten PLZ landen in ``notes``.

    Deutsche Kurztexte kommen aus ``texts_path`` (``None`` oder ein fehlender Pfad: ohne Texte). Ein Text mit
    veraltetem ``source_hash``, unvollständiger Herkunftsangabe oder Lint-Befund wird weggelassen und in ``notes``
    vermerkt; das stoppt das Release nicht, die App zeigt dann den Registertitel."""
    trials = {t["nct_id"]: t for t in load_sample()}
    texts = display_texts.load_texts(texts_path)
    text_notes: list[str] = []
    if texts_path is not None and not Path(texts_path).exists():
        text_notes.append(f"Kurztexte: Datei fehlt ({texts_path}) – ohne Kurztexte")
    entries, problems = [], []
    for f in sorted(STRUCTURED_DIR.glob("NCT*.json")):
        data = json.loads(f.read_text())
        rs = data.get("rule_set")
        if only_ok and (not data.get("ok") or not rs):
            continue
        if rs["schema_version"] != SCHEMA_VERSION:
            problems.append(f"{data['nct_id']}: Schema {rs['schema_version']} ≠ {SCHEMA_VERSION}")
            continue
        schema_errors = [i for i in validate_rule_set(rs) if i.startswith("schema:")]
        if schema_errors:
            problems.append(f"{data['nct_id']}: {len(schema_errors)} Schemafehler – nicht veröffentlicht")
            continue
        trial = trials.get(data["nct_id"])
        if not trial:
            problems.append(f"{data['nct_id']}: Registerdaten fehlen")
            continue
        if trial["eligibility"].get("criteria_hash") != rs["criteria_hash"]:
            problems.append(f"{data['nct_id']}: Kriterientext hat sich geändert – Regeln veraltet, nicht veröffentlicht")
            continue
        text = texts.get(data["nct_id"])
        if text is not None:
            found = display_texts.findings(text, trial)
            if found:
                text_notes.append(f"{data['nct_id']}: Kurztext nicht veröffentlicht – {'; '.join(found)}")
                text = None
        entries.append(trial_entry(trial, rs, text))
    # PLZ und Koordinaten über alle Studien hinweg prüfen: Bestätigung bzw. Ersatzwert stammen aus anderen Zentren
    # desselben Orts.
    sites = [s for e in entries for s in e["sites_de"]]
    site_notes = repair_site_zips(sites) + repair_site_coordinates(sites)
    if texts_path is not None:
        with_text = sum(1 for e in entries if "display_texts" in e)
        text_notes.append(f"Kurztexte: {with_text} von {len(entries)} Studien mit deutschem Kurztext")
    if notes is not None:
        notes.extend(site_notes + text_notes)
    return entries, problems


def build_release(out_dir: Path, key: Ed25519PrivateKey, *, shards: int = DEFAULT_SHARDS, now: dt.datetime | None = None,
                  app_status: dict | None = None, notices: list[dict] | None = None,
                  suppressed: list[dict] | None = None, sequence: int | None = None,
                  texts_path: Path | None = TEXTS_DE_PATH, data_as_of: str | None = None) -> dict:
    """Release schreiben. ``texts_path`` wie bei ``collect``; ``data_as_of`` (YYYY-MM-DD) legt den Datenstand fest,
    sonst gilt der letzte Ingest-Lauf der Datenbank (bzw. heute). So bleibt ein Start-Snapshot reproduzierbar,
    auch wenn inzwischen neu geladen wurde."""
    now = now or dt.datetime.now(dt.UTC).replace(microsecond=0)
    if data_as_of is not None:
        data_as_of = dt.date.fromisoformat(data_as_of).isoformat()
    notes: list[str] = []
    entries, problems = collect(notes=notes, texts_path=texts_path)
    prev = out_dir / "manifest.json"
    prev_seq = json.loads(prev.read_text())["sequence"] if prev.exists() else 0
    seq = sequence if sequence is not None else prev_seq + 1
    if seq <= prev_seq:
        raise ValueError(f"sequence muss steigen (bisher {prev_seq}, neu {seq})")

    if out_dir.exists():
        for sub in ("packs", "places"):
            shutil.rmtree(out_dir / sub, ignore_errors=True)
    (out_dir / "packs").mkdir(parents=True, exist_ok=True)
    (out_dir / "places").mkdir(parents=True, exist_ok=True)

    data_as_of = data_as_of or latest_ingest_date()
    text_count = sum(1 for e in entries if "display_texts" in e)
    by_shard: dict[int, list[dict]] = {}
    for e in entries:
        by_shard.setdefault(shard_of(e["nct_id"], shards), []).append(e)
    packs = []
    for sh in sorted(by_shard):
        items = sorted(by_shard[sh], key=lambda e: e["nct_id"])
        blob = _gz_json({"format_version": PACK_FORMAT_VERSION, "rule_schema_version": SCHEMA_VERSION,
                         "shard": sh, "trials": items})
        digest = hashlib.sha256(blob).hexdigest()
        (out_dir / "packs" / f"{digest}.json.gz").write_bytes(blob)
        packs.append({"id": f"shard-{sh:02d}", "path": f"packs/{digest}.json.gz", "sha256": digest,
                      "bytes": len(blob), "trial_count": len(items)})

    places = places_from_trials([json.loads(json.dumps(e)) for e in entries], notes)
    pblob = _gz_json({"format_version": 1, "places": places})
    pdigest = hashlib.sha256(pblob).hexdigest()
    (out_dir / "places" / f"{pdigest}.json.gz").write_bytes(pblob)

    notice = NOTICE_TEXT.format(data_as_of=data_as_of, sequence=seq, generated_at=now.isoformat(),
                                display_texts_notice=DISPLAY_TEXTS_NOTICE if text_count else "")
    (out_dir / "NOTICE.txt").write_text(notice)

    manifest = {
        "format": MANIFEST_FORMAT,
        "manifest_version": MANIFEST_VERSION,
        "sequence": seq,
        "generated_at": now.isoformat(),
        "expires_at": (now + dt.timedelta(days=VALIDITY_DAYS)).isoformat(),
        "data_as_of": data_as_of,
        "rule_schema_version": SCHEMA_VERSION,
        "pack_format_version": PACK_FORMAT_VERSION,
        "min_app_version": APP_VERSION_MIN,
        "app_status": app_status or {"mode": "normal", "message_de": ""},
        "notices": notices or [],
        "suppressed_trials": suppressed or [],
        "trial_count": len(entries),
        "packs": packs,
        "places": {"path": f"places/{pdigest}.json.gz", "sha256": pdigest, "bytes": len(pblob), "count": len(places)},
        "notice_file": {"path": "NOTICE.txt", "sha256": hashlib.sha256(notice.encode()).hexdigest()},
        "sources": [{"name": "ClinicalTrials.gov", "url": "https://clinicaltrials.gov", "retrieved_at": data_as_of,
                     "terms_url": "https://clinicaltrials.gov/about-site/terms-conditions"}],
        "key_id": key_id(key),
    }
    mbytes = (json.dumps(manifest, ensure_ascii=False, indent=2, allow_nan=False) + "\n").encode()
    (out_dir / "manifest.json").write_bytes(mbytes)
    (out_dir / "manifest.sig").write_text(base64.b64encode(key.sign(mbytes)).decode() + "\n")
    assert verify(mbytes, (out_dir / "manifest.sig").read_text().strip(), public_key_raw(key))
    return {"manifest": manifest, "problems": problems, "notes": notes, "display_text_count": text_count}
