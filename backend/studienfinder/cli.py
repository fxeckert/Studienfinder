"""Kommandozeile der Pipeline.

    uv run studienfinder ingest            # ClinicalTrials.gov laden, normalisieren, speichern
    uv run studienfinder ingest --offline  # nur Normalisierung der letzten Rohdaten
    uv run studienfinder stats             # Kennzahlen des aktuellen Bestands
    uv run studienfinder sample            # Stichprobe für die LLM-Strukturierung ziehen
    uv run studienfinder structure         # Stichprobe per Claude strukturieren (API-Key nötig)
    uv run studienfinder evaluate          # automatische Qualitätsmetriken der Strukturierung
    uv run studienfinder match             # Matching-Demo mit fiktiven Testpatienten
    uv run studienfinder migrate           # Regelpakete und Testprofile auf das aktuelle Format heben
    uv run studienfinder publish           # signiertes Release (Manifest, Pakete, NOTICE) erzeugen
    uv run studienfinder publish --no-texts --data-as-of 2026-12-04   # ohne Kurztexte, fester Datenstand
    uv run studienfinder texts check       # deutsche Kurztexte prüfen (Lint, source_hash, Herkunft)
    uv run studienfinder texts stub        # Gerüste für Studien ohne Kurztext anlegen
    uv run studienfinder conformance       # erwartete Ergebnisse für die Swift-Engine erzeugen
    uv run studienfinder compare --run data/structured-v2   # Probelauf gegen die Stufe-1-Prüfurteile vergleichen
"""

from __future__ import annotations

import argparse
import base64
import collections
import json
import sys
from pathlib import Path


def cmd_ingest(args: argparse.Namespace) -> None:
    from . import store
    from .ingest import ctgov

    if args.offline:
        raw_dir = ctgov.latest_raw_dir()
        print(f"Normalisiere vorhandene Rohdaten aus {raw_dir}")
    else:
        print("Lade ClinicalTrials.gov (rekrutierend, Standort Deutschland) …")
        raw_dir = ctgov.fetch_pages()
    meta = json.loads((raw_dir / "meta.json").read_text())
    trials = [ctgov.normalize_study(s) for s in ctgov.iter_raw_studies(raw_dir)]
    con = store.connect()
    result = store.replace_all(con, trials, raw_dir, meta.get("total_count"))
    print(
        f"Gespeichert: {result['n_trials']} Studien, davon {result['n_visible']} mit mindestens einem "
        f"rekrutierenden deutschen Zentrum (API meldete {meta.get('total_count')})."
    )


def cmd_stats(args: argparse.Namespace) -> None:
    from . import store

    con = store.connect()
    trials = store.load_trials(con)
    n = len(trials)
    visible = [t for t in trials if t["visible"]]
    no_de = [t for t in trials if t["n_sites_de"] == 0]
    only_unknown = [t for t in trials if not t["visible"] and t["n_unknown_status_sites_de"] > 0]
    site_status = collections.Counter(s["status"] or "(fehlt)" for t in trials for s in t["sites_de"])
    id_types = collections.Counter(k for t in trials for k in t["registry_ids"] if k != "nct")
    study_types = collections.Counter(t["study_type"] for t in trials)
    no_text = [t for t in trials if not t["eligibility"]["criteria_text"]]
    lengths = sorted(len(t["eligibility"]["criteria_text"]) for t in trials)
    print(f"Studien gesamt:                          {n}")
    print(f"  mit rekrutierendem DE-Zentrum (sichtbar): {len(visible)}")
    print(f"  ohne DE-Standort im Datensatz:            {len(no_de)}")
    print(f"  nur DE-Zentren ohne Statusangabe:         {len(only_unknown)}")
    print(f"  ohne Kriterientext:                       {len(no_text)}")
    print(f"Studientyp: {dict(study_types)}")
    print(f"Status deutscher Zentren: {dict(site_status)}")
    print(f"Studien mit Sekundär-IDs je Typ: {dict(id_types)}")
    if lengths:
        print(
            f"Länge Kriterientext (Zeichen): Median {lengths[len(lengths)//2]}, "
            f"90%-Quantil {lengths[int(len(lengths)*0.9)]}, Max {lengths[-1]}"
        )
    dups = store.duplicate_clusters(con)
    print(f"Registernummern, die auf mehrere NCT-Einträge zeigen: {len(dups)}")
    for id_type, value, ncts in dups[:10]:
        print(f"  {id_type} {value}: {', '.join(ncts)}")


def cmd_sample(args: argparse.Namespace) -> None:
    from .sample import draw_sample

    draw_sample(seed=args.seed)


def cmd_structure(args: argparse.Namespace) -> None:
    from .structuring.structurer import structure_sample

    structure_sample(only=args.only, force=args.force, effort=args.effort, out_dir=Path(args.out) if args.out else None)


def cmd_evaluate(args: argparse.Namespace) -> None:
    from .evaluation.quality import run_evaluation, summarize_manual_review
    from .evaluation.review_sheets import SHEETS_DIR, write_sheets

    run_evaluation()
    summarize_manual_review()
    n = len(write_sheets())
    print(f"Prüfbögen für die manuelle Prüfung: {n} unter {SHEETS_DIR}")


def cmd_match(args: argparse.Namespace) -> None:
    from .matching.demo import run_demo

    run_demo(patient_ids=args.patient, verbose=args.verbose)


def cmd_migrate(args: argparse.Namespace) -> None:
    from .config import FIXTURES_DIR, STRUCTURED_DIR
    from .migrations import migrate_profile_v01, migrate_rule_set_v01
    from .rules_schema import validate_rule_set, write_schema_file

    write_schema_file()
    for f in sorted(STRUCTURED_DIR.glob("NCT*.json")):
        data = json.loads(f.read_text())
        if not data.get("rule_set"):
            continue
        new, notes = migrate_rule_set_v01(data["rule_set"])
        data["rule_set"] = new
        data["validation_issues"] = validate_rule_set(new)
        data.setdefault("meta", {})["migration_notes"] = notes
        f.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
        print(f"{data['nct_id']}: {len(notes)} Hinweise, {len(data['validation_issues'])} Befunde")
    for f in sorted((FIXTURES_DIR / "patients").glob("*.json")):
        p = migrate_profile_v01(json.loads(f.read_text()))
        f.write_text(json.dumps(p, ensure_ascii=False, indent=2) + "\n")


def cmd_publish(args: argparse.Namespace) -> None:
    import datetime as dt
    from pathlib import Path

    from .publish import DEV_KEY_PATH, build_release, key_id, load_or_create_dev_key, public_key_raw

    key = load_or_create_dev_key(Path(args.key) if args.key else DEV_KEY_PATH)
    now = dt.datetime.fromisoformat(args.generated_at) if args.generated_at else None
    if now is not None and now.tzinfo is None:
        raise SystemExit("--generated-at braucht eine Zeitzone, z. B. 2026-12-04T23:58:47+00:00")
    texts_path = None if args.no_texts else Path(args.texts)
    res = build_release(Path(args.out), key, shards=args.shards, now=now, sequence=args.sequence,
                        texts_path=texts_path, data_as_of=args.data_as_of)
    m = res["manifest"]
    print(f"Release {m['sequence']} → {args.out}: {m['trial_count']} Studien in {len(m['packs'])} Paketen, "
          f"{m['places']['count']} Orte, Datenstand {m['data_as_of']}, gültig bis {m['expires_at']}")
    print(f"Kurztexte: {res['display_text_count']} von {m['trial_count']} Studien"
          + (" (ohne Textdatei veröffentlicht)" if texts_path is None else f" aus {texts_path}"))
    print(f"Schlüssel {key_id(key)}; öffentlicher Schlüssel (Base64): {base64.b64encode(public_key_raw(key)).decode()}")
    for p in res["problems"]:
        print("  nicht veröffentlicht:", p)
    for n in res.get("notes", []):
        print("  Hinweis:", n)


def _data_as_of(value: str) -> str:
    import datetime as dt

    try:
        return dt.date.fromisoformat(value).isoformat()
    except ValueError as e:
        raise argparse.ArgumentTypeError(f"Datum im Format JJJJ-MM-TT erwartet, nicht {value!r}") from e


def _catalog_trials() -> list[dict]:
    """Die Studien, die ``publish`` veröffentlichen würde (Registerdaten wie im Paket)."""
    from .publish import collect

    entries, _ = collect(texts_path=None)
    return entries


def cmd_texts_check(args: argparse.Namespace) -> int:
    from . import display_texts as dtx

    path = Path(args.texts)
    if not path.exists():
        print(f"Kurztexte: Datei fehlt ({path})")
        return 2
    try:
        texts = dtx.load_texts(path)
    except ValueError as e:
        print(f"Kurztexte: {e}")
        return 2
    trials = {t["nct_id"]: t for t in _catalog_trials()}
    print(f"Kurztexte: {path}")
    ok = bad = stale = 0
    for nct in sorted(texts):
        trial = trials.get(nct)
        if trial is None:
            stale += 1
            print(f"  {nct}  Hinweis: Studie nicht im Katalog, Eintrag wird nicht verwendet")
            continue
        found = dtx.findings(texts[nct], trial)
        if found:
            bad += 1
            print(f"  {nct}  Befund: {'; '.join(found)}")
        else:
            ok += 1
            print(f"  {nct}  ok (source_hash {dtx.source_hash(trial)})")
    missing = sorted(set(trials) - set(texts))
    print(f"{ok} Texte ohne Befund, {bad} mit Befund; {len(missing)} von {len(trials)} Studien ohne Eintrag"
          + (f", {stale} Einträge ohne Studie" if stale else ""))
    if missing:
        print("  ohne Eintrag (Gerüst mit „studienfinder texts stub“):", ", ".join(missing))
    return 1 if bad else 0


def cmd_texts_stub(args: argparse.Namespace) -> int:
    from . import display_texts as dtx

    path = Path(args.texts)
    try:
        doc = dtx.load_document(path)
    except ValueError as e:
        print(f"Kurztexte: {e}")
        return 2
    added = dtx.add_stubs(doc, _catalog_trials())
    if added or not path.exists():
        dtx.write_document(path, doc)
    print(f"Kurztexte: {len(added)} Gerüste angelegt in {path}" + (f" ({', '.join(added)})" if added else ""))
    print(f"  {len(doc['trials'])} Einträge insgesamt; leere Texte gelten als „fehlt“ und werden nicht veröffentlicht")
    return 0


def cmd_conformance(args: argparse.Namespace) -> None:
    from .conformance import OUT_DIR, generate

    stats = generate(n_random=args.random)
    print(f"Konformitätsfälle → {OUT_DIR}: {json.dumps(stats, ensure_ascii=False)}")


def cmd_compare(args: argparse.Namespace) -> None:
    from .evaluation.compare_runs import compare

    compare(Path(args.run))


def main(argv: list[str] | None = None) -> int:
    from .config import TEXTS_DE_PATH

    parser = argparse.ArgumentParser(prog="studienfinder", description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="cmd", required=True)

    p = sub.add_parser("ingest", help="ClinicalTrials.gov laden und normalisieren")
    p.add_argument("--offline", action="store_true", help="keine Netzabfrage, letzte Rohdaten verwenden")
    p.set_defaults(func=cmd_ingest)

    p = sub.add_parser("stats", help="Kennzahlen des Bestands")
    p.set_defaults(func=cmd_stats)

    p = sub.add_parser("sample", help="Stichprobe ziehen")
    p.add_argument("--seed", type=int, default=20261204)
    p.set_defaults(func=cmd_sample)

    p = sub.add_parser("structure", help="Stichprobe per Claude strukturieren")
    p.add_argument("--only", nargs="*", help="nur diese NCT-IDs")
    p.add_argument("--force", action="store_true", help="vorhandene Ergebnisse überschreiben")
    p.add_argument("--effort", default="high", choices=["low", "medium", "high", "xhigh", "max"])
    p.add_argument("--out", default=None, help="Zielordner für Probeläufe, z. B. data/structured-v2 (Standard: data/structured)")
    p.set_defaults(func=cmd_structure)

    p = sub.add_parser("evaluate", help="Qualitätsmetriken der Strukturierung")
    p.set_defaults(func=cmd_evaluate)

    p = sub.add_parser("match", help="Matching-Demo mit fiktiven Testpatienten")
    p.add_argument("--patient", nargs="*", help="nur diese Profil-IDs")
    p.add_argument("--verbose", "-v", action="store_true", help="alle Kriterien je Studie zeigen")
    p.set_defaults(func=cmd_match)

    p = sub.add_parser("publish", help="signiertes Release erzeugen")
    p.add_argument("--out", default=str(Path(__file__).resolve().parent.parent / "dist" / "release"))
    p.add_argument("--key", default=None, help="PEM-Datei des privaten Ed25519-Schlüssels (Standard: Entwicklungsschlüssel)")
    p.add_argument("--shards", type=int, default=16)
    p.add_argument("--sequence", type=int, default=None, help="Release-Nummer (Standard: bisherige + 1; muss steigen)")
    p.add_argument("--generated-at", default=None,
                   help="Erstellungszeitpunkt ISO 8601 mit Zeitzone (Standard: jetzt), z. B. für reproduzierbare Test-Fixtures")
    texts = p.add_mutually_exclusive_group()
    texts.add_argument("--texts", default=str(TEXTS_DE_PATH),
                       help="deutsche Kurztexte (Standard: data/display/texts_de.json); fehlt die Datei, ohne Kurztexte")
    texts.add_argument("--no-texts", action="store_true", help="ohne deutsche Kurztexte veröffentlichen")
    p.add_argument("--data-as-of", type=_data_as_of, default=None,
                   help="Datenstand JJJJ-MM-TT (Standard: letzter Ingest-Lauf der Datenbank)")
    p.set_defaults(func=cmd_publish)

    p = sub.add_parser("texts", help="deutsche Kurztitel und Einzeiler prüfen oder Gerüste anlegen")
    texts_sub = p.add_subparsers(dest="texts_cmd", required=True)
    q = texts_sub.add_parser("check", help="Lint, source_hash und Herkunft aller Einträge; Exit-Code ≠ 0 bei Befund")
    q.add_argument("--texts", default=str(TEXTS_DE_PATH), help="Textdatei (Standard: data/display/texts_de.json)")
    q.set_defaults(func=cmd_texts_check)
    q = texts_sub.add_parser("stub", help="Gerüste mit aktuellem source_hash für Studien ohne Eintrag anlegen")
    q.add_argument("--texts", default=str(TEXTS_DE_PATH), help="Textdatei (Standard: data/display/texts_de.json)")
    q.set_defaults(func=cmd_texts_stub)

    p = sub.add_parser("conformance", help="Konformitätsfälle für die Swift-Engine erzeugen")
    p.add_argument("--random", type=int, default=40, help="Anzahl zufälliger Profile")
    p.set_defaults(func=cmd_conformance)

    p = sub.add_parser("compare", help="Probelauf (z. B. Prompt v2) mit den Stufe-1-Prüfurteilen vergleichen")
    p.add_argument("--run", required=True)
    p.set_defaults(func=cmd_compare)

    p = sub.add_parser("migrate", help="Regelpakete/Testprofile auf das aktuelle Format heben")
    p.set_defaults(func=cmd_migrate)

    args = parser.parse_args(argv)
    return args.func(args) or 0


if __name__ == "__main__":
    sys.exit(main())
