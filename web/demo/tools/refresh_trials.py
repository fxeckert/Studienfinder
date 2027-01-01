"""Holt den aktuellen Registerstand der Studien für die Web-Demo.

Regeln und deutsche Kurzfassungen der Kriterien kommen aus dem Repository, alles andere frisch aus ClinicalTrials.gov.
Eine Studie fällt aus der Demo, wenn sie keine Teilnehmenden mehr sucht oder wenn sich ihre Kriterien geändert haben.
Namen, Telefonnummern und E-Mail-Adressen von Ansprechpersonen werden nicht übernommen, ebenso wenig die deutschen
Kurztexte: Sie brauchen vor der Veröffentlichung eine menschliche Durchsicht (docs/ui-weg-bauplan.md, E5).

Aufruf: uv run --project backend python web/demo/tools/refresh_trials.py
"""

from __future__ import annotations

import datetime as dt
import json
import sys
from pathlib import Path

import httpx

from studienfinder.ingest.ctgov import normalize_study
from studienfinder.places import repair_site_coordinates, repair_site_zips
from studienfinder.publish import collect, trial_entry

ZIEL = Path(__file__).resolve().parents[1] / "data" / "trials.json"
REGISTER = "https://clinicaltrials.gov/api/v2/studies"

# Studien mit einem bekannten Fehler in der Auswertung. Sie fehlen in der Demo, bis er behoben ist.
ZURUECKGEHALTEN = {
    "NCT06302777": "Die Auswertung ordnet diese Herzstudie wegen eines Bluthochdrucks auch Menschen mit Lungenkrebs zu.",
    "NCT06617884": "In der Regel zu Ataxie fehlt ein Diagnosecode. Dadurch erscheint die Studie auch bei Menschen mit ALS.",
}

# Sprachfehler in den deutschen Kurzfassungen, bis sie in backend/data/structured behoben sind.
BERICHTIGT = {
    ("NCT05384626", "E1"): "Andere bekannte Treiber-Genveränderung im Tumor außer ALK",
    ("NCT06429176", "E4"): "CF-Behandlung vor Studienbeginn nicht stabil",
    ("NCT06429176", "E13"): "CF-Behandlung vor Studienbeginn nicht stabil",
    ("NCT07413939", "E3"): "Bedeutsame Herz-Kreislauf-Erkrankung (z. B. Herzschwäche, KHK)",
}


def holen(nct_ids: list[str]) -> dict[str, dict]:
    """Alle Studien in einer Anfrage. Einzelabrufe weist das Register nach kurzer Zeit ab (429)."""
    with httpx.Client(transport=httpx.HTTPTransport(retries=3), timeout=60) as client:
        antwort = client.get(REGISTER, params={"filter.ids": ",".join(nct_ids), "pageSize": len(nct_ids)})
    antwort.raise_for_status()
    studien = [normalize_study(s) for s in antwort.json()["studies"]]
    return {s["nct_id"]: s for s in studien}


def grund_zum_weglassen(alt: dict, neu: dict) -> str | None:
    if neu["overall_status"] != "RECRUITING":
        return "Sucht laut Register keine Teilnehmenden mehr."
    if not neu["visible"]:
        return "Kein Zentrum in Deutschland nimmt laut Register derzeit Teilnehmende auf."
    felder = ("criteria_hash", "sex", "min_age_years", "max_age_years")
    if any(alt["eligibility"].get(f) != neu["eligibility"].get(f) for f in felder):
        return "Die Kriterien im Register haben sich geändert und müssen neu aufbereitet werden."
    return None


def verschlanken(studie: dict) -> dict:
    """Ohne Ansprechpersonen und ohne Felder, die weder die Engine noch die Seite liest."""
    for feld in ("central_contacts", "official_title", "registry_ids", "sponsor_class", "start_date"):
        studie.pop(feld, None)
    for zentrum in studie["sites_de"]:
        zentrum.pop("contacts", None)
    for feld in ("generator", "trial_notes"):
        studie["rules"].pop(feld, None)
    for kriterium in studie["rules"]["criteria"]:
        kriterium.pop("patient_question_de", None)
        kriterium["summary_de"] = BERICHTIGT.get((studie["nct_id"], kriterium["id"]), kriterium["summary_de"])
    return studie


def main() -> int:
    bestand, befunde = collect(texts_path=None)
    if befunde:
        print("\n".join(befunde), file=sys.stderr)
        return 1
    frisch = holen([s["nct_id"] for s in bestand])

    studien, fehlen = [], []
    for alt in bestand:
        nct_id = alt["nct_id"]
        neu = frisch.get(nct_id)
        grund = ZURUECKGEHALTEN.get(nct_id) or ("Steht nicht mehr im Register." if neu is None else grund_zum_weglassen(alt, neu))
        if grund:
            fehlen.append({"nct_id": nct_id, "title": (neu or alt)["title"], "grund": grund})
        else:
            studien.append(verschlanken(trial_entry(neu, alt["rules"])))
    zentren = [z for s in studien for z in s["sites_de"]]
    for hinweis in repair_site_zips(zentren) + repair_site_coordinates(zentren):
        print(hinweis)

    stand = dt.datetime.now(dt.UTC).date().isoformat()
    ZIEL.write_text(
        json.dumps({"stand": stand, "trials": studien, "fehlen": fehlen}, ensure_ascii=False, indent=1) + "\n",
        encoding="utf-8",
    )
    print(f"{len(studien)} Studien, Stand {stand}. Nicht enthalten: {', '.join(f['nct_id'] for f in fehlen) or 'keine'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
