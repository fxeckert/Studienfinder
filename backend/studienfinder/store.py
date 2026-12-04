"""Lokale Ablage der normalisierten Studien (SQLite).

Im Prototyp reicht SQLite; das Schema ist so gehalten, dass es 1:1 nach PostgreSQL
übertragbar ist (siehe docs/architektur.md). Die Tabelle ``registry_ids`` ist der
Dedup-Index: Jede bekannte Registernummer zeigt auf genau einen Studien-Cluster.
"""

from __future__ import annotations

import datetime as dt
import json
import sqlite3
from collections.abc import Iterable
from pathlib import Path

from .config import DB_PATH, TRIALS_JSONL

SCHEMA = """
CREATE TABLE IF NOT EXISTS trials (
    nct_id TEXT PRIMARY KEY,
    title TEXT,
    overall_status TEXT,
    study_type TEXT,
    visible INTEGER NOT NULL,
    n_recruiting_sites_de INTEGER NOT NULL,
    criteria_hash TEXT,
    last_update TEXT,
    doc TEXT NOT NULL,
    ingested_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS registry_ids (
    id_type TEXT NOT NULL,
    id_value TEXT NOT NULL,
    nct_id TEXT NOT NULL REFERENCES trials(nct_id) ON DELETE CASCADE,
    PRIMARY KEY (id_type, id_value, nct_id)
);
CREATE INDEX IF NOT EXISTS idx_registry_ids_value ON registry_ids(id_value);
CREATE TABLE IF NOT EXISTS sites (
    nct_id TEXT NOT NULL REFERENCES trials(nct_id) ON DELETE CASCADE,
    facility TEXT, city TEXT, zip TEXT, status TEXT, lat REAL, lon REAL
);
CREATE INDEX IF NOT EXISTS idx_sites_nct ON sites(nct_id);
CREATE TABLE IF NOT EXISTS ingest_runs (
    run_at TEXT NOT NULL, raw_dir TEXT NOT NULL, total_count INTEGER,
    n_trials INTEGER, n_visible INTEGER
);
"""


def connect(path: Path = DB_PATH) -> sqlite3.Connection:
    path.parent.mkdir(parents=True, exist_ok=True)
    con = sqlite3.connect(path)
    con.execute("PRAGMA foreign_keys = ON")
    con.executescript(SCHEMA)
    return con


def replace_all(con: sqlite3.Connection, trials: Iterable[dict], raw_dir: Path, total_count: int | None) -> dict:
    """Ersetzt den Bestand vollständig (Snapshot-Semantik: nicht mehr rekrutierende Studien fallen raus)."""
    now = dt.datetime.now(dt.UTC).isoformat(timespec="seconds")
    trials = list(trials)
    with con:
        con.execute("DELETE FROM sites")
        con.execute("DELETE FROM registry_ids")
        con.execute("DELETE FROM trials")
        for t in trials:
            con.execute(
                "INSERT INTO trials VALUES (?,?,?,?,?,?,?,?,?,?)",
                (
                    t["nct_id"], t["title"], t["overall_status"], t["study_type"], int(t["visible"]),
                    t["n_recruiting_sites_de"], t["eligibility"]["criteria_hash"], t["last_update"],
                    json.dumps(t, ensure_ascii=False), now,
                ),
            )
            for id_type, values in t["registry_ids"].items():
                for v in values:
                    con.execute("INSERT OR IGNORE INTO registry_ids VALUES (?,?,?)", (id_type, v, t["nct_id"]))
            for s in t["sites_de"]:
                con.execute(
                    "INSERT INTO sites VALUES (?,?,?,?,?,?,?)",
                    (t["nct_id"], s["facility"], s["city"], s["zip"], s["status"], s["lat"], s["lon"]),
                )
        n_visible = sum(1 for t in trials if t["visible"])
        con.execute(
            "INSERT INTO ingest_runs VALUES (?,?,?,?,?)", (now, str(raw_dir), total_count, len(trials), n_visible)
        )
    with TRIALS_JSONL.open("w") as fh:
        for t in trials:
            fh.write(json.dumps(t, ensure_ascii=False) + "\n")
    return {"n_trials": len(trials), "n_visible": n_visible}


def load_trials(con: sqlite3.Connection, visible_only: bool = False) -> list[dict]:
    sql = "SELECT doc FROM trials" + (" WHERE visible = 1" if visible_only else "") + " ORDER BY nct_id"
    return [json.loads(row[0]) for row in con.execute(sql)]


def duplicate_clusters(con: sqlite3.Connection) -> list[tuple[str, str, list[str]]]:
    """Registernummern (außer NCT), die auf mehr als eine NCT-Studie zeigen."""
    rows = con.execute(
        """SELECT id_type, id_value, GROUP_CONCAT(nct_id) FROM registry_ids
           WHERE id_type != 'nct' GROUP BY id_type, id_value HAVING COUNT(DISTINCT nct_id) > 1"""
    ).fetchall()
    return [(r[0], r[1], r[2].split(",")) for r in rows]
