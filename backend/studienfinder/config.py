"""Zentrale Pfade und Konstanten der Pipeline."""

from __future__ import annotations

from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent
REPO_DIR = BACKEND_DIR.parent
DATA_DIR = BACKEND_DIR / "data"
RAW_DIR = DATA_DIR / "raw" / "ctgov"
DB_PATH = DATA_DIR / "studienfinder.sqlite"
TRIALS_JSONL = DATA_DIR / "trials.jsonl"
SAMPLE_DIR = DATA_DIR / "sample"
STRUCTURED_DIR = DATA_DIR / "structured"
EVAL_DIR = DATA_DIR / "evaluation"
TEXTS_DE_PATH = DATA_DIR / "display" / "texts_de.json"  # deutsche Kurztitel und Einzeiler (display_texts.py)
FIXTURES_DIR = BACKEND_DIR / "fixtures"
SCHEMA_DIR = REPO_DIR / "schema"
RULES_SCHEMA_PATH = SCHEMA_DIR / "criteria-rules.schema.json"

CTGOV_API = "https://clinicaltrials.gov/api/v2/studies"
