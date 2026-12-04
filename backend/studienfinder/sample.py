"""Geschichtete Stichprobe für die LLM-Strukturierung (deterministisch über einen Seed).

Die Schichten bilden den Produktfokus ab (Onkologie, seltene Erkrankungen) und
enthalten bewusst Studien, die zu den fiktiven Testpatienten passen könnten
(NSCLC mit EGFR-Bezug, HR+/HER2- Mammakarzinom, ALS). Sonst würde die Matching-Demo
nur Ausschlüsse zeigen.
"""

from __future__ import annotations

import json
import random

from . import store
from .config import SAMPLE_DIR

MAX_CRITERIA_CHARS = 15000  # extreme Ausreißer (bis 20k Zeichen) nicht in die Stichprobe

ONCOLOGY_MESH = ("neoplasm", "carcinoma", "lymphoma", "leukemia", "myeloma", "sarcoma", "glioma", "melanoma")
RARE_KEYWORDS = (
    "cystic fibrosis", "duchenne", "hemophilia", "haemophilia", "spinal muscular atrophy", "huntington",
    "fabry", "pompe", "sickle cell", "paroxysmal nocturnal", "amyloidosis", "pulmonary arterial hypertension",
    "myasthenia gravis", "phenylketonuria", "gaucher", "friedreich", "neuromyelitis", "iga nephropathy",
)

# (Schicht, Anzahl, Filter, optionaler Pflichtbegriff im Kriterientext für mind. eine Studie)
STRATA = [
    ("nsclc", 5, lambda t: _has(t, "non-small cell lung", "nsclc", "non-small-cell lung"), "EGFR"),
    ("mammakarzinom", 4, lambda t: _has(t, "breast neoplasms", "breast cancer"), "HER2-negative"),
    ("onkologie_sonstige", 4, lambda t: _is_onco(t) and not _has(t, "lung", "breast"), None),
    ("als", 3, lambda t: _has(t, "amyotrophic"), None),
    ("selten_sonstige", 3, lambda t: _has(t, *RARE_KEYWORDS) and not _is_onco(t), None),
    ("andere", 6, lambda t: not _is_onco(t) and not _has(t, "amyotrophic", *RARE_KEYWORDS), None),
]


def _hay(t: dict) -> str:
    return " ".join(t["conditions"] + t["mesh_terms"] + [t["title"] or ""]).lower()


def _has(t: dict, *keywords: str) -> bool:
    hay = _hay(t)
    return any(k.lower() in hay for k in keywords)


def _is_onco(t: dict) -> bool:
    return any(k in m.lower() for m in t["mesh_terms"] + t["mesh_ancestors"] for k in ONCOLOGY_MESH)


def draw_sample(seed: int = 20261204) -> list[dict]:
    rng = random.Random(seed)
    trials = [
        t for t in store.load_trials(store.connect(), visible_only=True)
        if len(t["eligibility"]["criteria_text"]) <= MAX_CRITERIA_CHARS
    ]
    chosen: list[dict] = []
    taken: set[str] = set()
    for name, n, pred, must in STRATA:
        pool = [t for t in trials if pred(t) and t["nct_id"] not in taken]
        # Interventionelle Studien bevorzugen (für Patienten das Hauptinteresse), aber nicht ausschließlich.
        interventional = [t for t in pool if t["study_type"] == "INTERVENTIONAL"]
        observational = [t for t in pool if t["study_type"] != "INTERVENTIONAL"]
        rng.shuffle(interventional)
        rng.shuffle(observational)
        picks: list[dict] = []
        if must:
            with_kw = [t for t in interventional if must.lower() in t["eligibility"]["criteria_text"].lower()]
            picks += with_kw[:1]
        n_obs = 1 if name in ("andere", "onkologie_sonstige") and observational else 0
        for t in interventional:
            if len(picks) >= n - n_obs:
                break
            if t not in picks:
                picks.append(t)
        picks += observational[: n - len(picks)]
        for t in picks:
            taken.add(t["nct_id"])
            chosen.append({**t, "sample_stratum": name})

    SAMPLE_DIR.mkdir(parents=True, exist_ok=True)
    for old in SAMPLE_DIR.glob("NCT*.json"):
        old.unlink()
    for t in chosen:
        (SAMPLE_DIR / f"{t['nct_id']}.json").write_text(json.dumps(t, ensure_ascii=False, indent=2))
    index = [
        {"nct_id": t["nct_id"], "stratum": t["sample_stratum"], "study_type": t["study_type"],
         "title": t["title"], "criteria_chars": len(t["eligibility"]["criteria_text"])}
        for t in chosen
    ]
    (SAMPLE_DIR / "index.json").write_text(json.dumps({"seed": seed, "trials": index}, ensure_ascii=False, indent=2))
    print(f"Stichprobe: {len(chosen)} Studien (Seed {seed})")
    for row in index:
        print(f"  {row['nct_id']}  {row['stratum']:<20} {row['study_type']:<14} {row['criteria_chars']:>6} Z.  {row['title'][:70]}")
    return chosen


def load_sample() -> list[dict]:
    index = json.loads((SAMPLE_DIR / "index.json").read_text())
    return [json.loads((SAMPLE_DIR / f"{row['nct_id']}.json").read_text()) for row in index["trials"]]
