"""Matching-Engine: wertet Regelpakete gegen ein Patientenprofil aus (dreiwertige Logik).

Dieser Python-Code ist die Referenzimplementierung für die spätere Swift-Engine auf dem
iPhone. Deshalb: reine Funktionen, keine Abhängigkeiten außer ``terminology``, keine
Netzaufrufe. Jede Entscheidung trägt eine deutsche Begründung für die Erklärung in der App.

Wahrheitswerte (Kleene-Logik):
    TRUE     Bedingung erfüllt
    FALSE    Bedingung nicht erfüllt
    UNKNOWN  Profil enthält die nötige Information nicht (oder Kriterium nicht formalisierbar)

Offene Welt vs. geschlossene Welt: Fehlt eine Diagnose oder Therapie im Profil, gilt sie
nur dann als „nicht vorhanden“, wenn der Patient den Abschnitt als vollständig bestätigt
hat (``completeness``). Solche Schlüsse werden als *angenommen* markiert.
"""

from __future__ import annotations

import datetime as dt
import itertools
import math
import re
from dataclasses import dataclass, field
from enum import Enum

from .. import terminology as term


class TV(Enum):
    TRUE = "erfüllt"
    FALSE = "nicht erfüllt"
    UNKNOWN = "unbekannt"


def t_not(v: TV) -> TV:
    return {TV.TRUE: TV.FALSE, TV.FALSE: TV.TRUE, TV.UNKNOWN: TV.UNKNOWN}[v]


def t_and(values: list[TV]) -> TV:
    if any(v is TV.FALSE for v in values):
        return TV.FALSE
    if all(v is TV.TRUE for v in values):
        return TV.TRUE
    return TV.UNKNOWN


def t_or(values: list[TV]) -> TV:
    if any(v is TV.TRUE for v in values):
        return TV.TRUE
    if values and all(v is TV.FALSE for v in values):
        return TV.FALSE
    return TV.UNKNOWN


@dataclass
class CondResult:
    value: TV
    reason: str
    missing: str | None = None  # welche Angabe im Profil fehlt (für „Bitte ergänzen“)
    assumed: bool = False  # FALSE nur über die Vollständigkeitsannahme


@dataclass
class CriterionResult:
    criterion: dict
    met: TV  # Kriterium aus Sicht der Eignung erfüllt? (Ausschluss bereits invertiert)
    unknown_cause: str | None  # "missing_info" | "not_formalizable" | "unreviewed" | None
    conditions: list[CondResult] = field(default_factory=list)
    core: TV | None = None  # Ergebnis der prüfbaren Bedingungen allein (ohne nicht formalisierten Rest)

    @property
    def missing(self) -> list[str]:
        return sorted({c.missing for c in self.conditions if c.missing and c.value is TV.UNKNOWN})


# Status je Studie (Codes; deutsche Anzeige in App/Demo)
STATUSES = ["eligible", "possibly_eligible", "not_eligible", "diagnosis_mismatch", "area_mismatch"]
STATUS_DE = {
    "eligible": "passend", "possibly_eligible": "möglicherweise passend", "not_eligible": "nicht passend",
    "diagnosis_mismatch": "Grunderkrankung passt wahrscheinlich nicht", "area_mismatch": "anderer Krankheitsbereich",
}


@dataclass
class TrialMatch:
    nct_id: str
    title: str
    status: str  # siehe STATUSES
    cohort: str | None  # Kohorten-ID aus dem Katalog
    results: list[CriterionResult]
    nearest_site: dict | None = None
    relevance_note: str | None = None

    @property
    def diagnosis_confirmed(self) -> bool:
        return any(r.core is TV.TRUE for r in self.results
                   if r.criterion["type"] == "inclusion" and r.criterion["category"] == "primary_diagnosis")

    def count(self, value: TV) -> int:
        return sum(1 for r in self.results if r.met is value)


# --------------------------------------------------------------------------- Hilfsfunktionen

def years_between(d1: dt.date, d2: dt.date) -> float:
    return (d2 - d1).days / 365.25


def parse_date(s: str | None) -> dt.date | None:
    if not s:
        return None
    parts = s.split("-")
    try:
        if len(parts) == 1:
            return dt.date(int(parts[0]), 7, 1)
        if len(parts) == 2:
            return dt.date(int(parts[0]), int(parts[1]), 15)
        return dt.date.fromisoformat(s)
    except ValueError:
        return None


AT_SCREENING_DAYS = 30  # „tritt beim Screening auf“: neu aufgetreten in den letzten 30 Tagen


def window_days(tw: dict) -> float:
    if tw["relation"] == "at_screening":
        return AT_SCREENING_DAYS
    return tw["amount"] * {"days": 1, "weeks": 7, "months": 30.44, "years": 365.25}[tw["unit"]]


def fmt_window(tw: dict) -> str:
    """Zeitfenster auf Deutsch: „4 Wochen“, „1 Monat“."""
    if tw["relation"] == "at_screening":
        return f"{AT_SCREENING_DAYS} Tagen (Screening)"
    one, many = {"days": ("Tag", "Tagen"), "weeks": ("Woche", "Wochen"), "months": ("Monat", "Monaten"),
                 "years": ("Jahr", "Jahren")}[tw["unit"]]
    return f"{tw['amount']:g} {one if tw['amount'] == 1 else many}"


def compare(op: str, x: float, v: float, vh: float | None = None) -> bool:
    if op == "between" and vh is None:
        # Bereich ohne Obergrenze ist fehlerhaft codiert – kein stilles „nicht erfüllt“ (Swift: UNBEKANNT)
        raise ValueError("between ohne Obergrenze")
    eps = 1e-9
    return {
        "lt": x < v - eps, "le": x <= v + eps, "gt": x > v + eps, "ge": x >= v - eps,
        "eq": abs(x - v) <= eps, "between": vh is not None and v - eps <= x <= vh + eps,
    }[op]


def compare_interval(op: str, lo: float, hi: float, v: float, vh: float | None) -> TV:
    """Vergleich, wenn der Profilwert nur als Intervall bekannt ist (z. B. ECOG → Karnofsky)."""
    a, b = compare(op, lo, v, vh), compare(op, hi, v, vh)
    if a and b:
        return TV.TRUE
    if not a and not b and not (op == "between" and lo <= v and hi >= (vh or v)):
        return TV.FALSE
    return TV.UNKNOWN


OP_DE = {"lt": "<", "le": "≤", "gt": ">", "ge": "≥", "eq": "=", "between": "zwischen"}


def fmt_threshold(c: dict, unit: str | None = None) -> str:
    unit = unit if unit is not None else (c.get("unit") or "")
    if c["comparator"] == "between":
        return f"{c['value']:g}–{c['value_high']:g} {unit}".strip()
    return f"{OP_DE[c['comparator']]} {c['value']:g} {unit}".strip()


def haversine_km(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    r = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


# --------------------------------------------------------------------------- Codes

def _icd_norm(code: str) -> str:
    return code.strip().upper().replace(" ", "")


def icd_matches(criterion_code: str, profile_code: str) -> bool:
    """ICD-10-GM hierarchisch: C34 trifft C34.1; Bereiche wie C00-C97 werden auf Kategorieebene geprüft."""
    c, p = _icd_norm(criterion_code), _icd_norm(profile_code)
    if "-" in c:
        lo, hi = c.split("-", 1)
        return lo[:3] <= p[:3] <= hi[:3]
    return p.startswith(c)


def is_secondary_neoplasm(code: str) -> bool:
    """C77–C79: Metastasen (sekundäre Neubildungen) – gehören zur Grunderkrankung, nicht „anderes Malignom“."""
    return "C77" <= _icd_norm(code)[:3] <= "C79"


def disease_code_match(crit_codes: list[dict], prof_codes: list[dict]) -> TV | None:
    """Vergleicht die Codes einer Kriteriums-Bedingung mit einem Profileintrag (Krankheitsachse).

    ICD-10-GM hierarchisch (Präfix, Bereiche), ORPHA exakt. Ein ORPHA-Treffer genügt; ein ICD-Vergleich
    entscheidet, wenn beide Seiten ICD-Codes haben. Rückgabe ``None``: kein gemeinsames Codesystem.
    """
    def by(system: str, codes: list[dict]) -> list[str]:
        return [c["code"] for c in codes if c.get("system") == system]

    c_icd, p_icd = by("ICD-10-GM", crit_codes), by("ICD-10-GM", prof_codes)
    c_orpha, p_orpha = by("ORPHA", crit_codes), by("ORPHA", prof_codes)
    if c_orpha and p_orpha and set(map(_orpha, c_orpha)) & set(map(_orpha, p_orpha)):
        return TV.TRUE
    if c_icd and p_icd:
        return TV.TRUE if any(icd_matches(c, p) for c in c_icd for p in p_icd) else TV.FALSE
    if c_orpha and p_orpha:
        return TV.FALSE
    return None


def _histology_expand(values: list[str]) -> tuple[set[str], set[str]]:
    """(sicher enthaltene Typen, Typen mit offener Zugehörigkeit)."""
    sure, ambiguous = set(), set()
    for v in values:
        sure |= term.HISTOLOGY_GROUPS.get(v, {v})
        ambiguous |= term.HISTOLOGY_AMBIGUOUS.get(v, set())
    return sure, ambiguous - sure


def histology_check(include: list[str], exclude: list[str], histology: str | None) -> TV:
    """Eigene Histologie-Achse (statt ICD-O-3). Fehlt die Angabe oder ist sie „other“: unbekannt."""
    if not include and not exclude:
        return TV.TRUE
    if not histology or histology == "other":
        return TV.UNKNOWN
    parts = []
    if include:
        sure, amb = _histology_expand(include)
        parts.append(TV.TRUE if histology in sure else TV.UNKNOWN if histology in amb else TV.FALSE)
    if exclude:
        sure, amb = _histology_expand(exclude)
        parts.append(TV.FALSE if histology in sure else TV.UNKNOWN if histology in amb else TV.TRUE)
    return t_and(parts)


def fmt_histology(values: list[str]) -> str:
    return " oder ".join(term.HISTOLOGY_DE.get(v, v) for v in values)


def _orpha(code: str) -> str:
    return code.replace("ORPHA:", "").strip()


# --------------------------------------------------------------------------- Bedingungen

class Evaluator:
    def __init__(self, profile: dict, ref_date: dt.date, max_obs_age_days: int = 180, downgrade_unreviewed: bool = True):
        self.p = profile
        self.ref = ref_date
        self.max_obs_age = max_obs_age_days
        self.complete = profile.get("completeness", {})
        self.downgrade_unreviewed = downgrade_unreviewed
        self.criterion: dict = {}

    # Einstieg ---------------------------------------------------------------
    def condition(self, c: dict) -> CondResult:
        fn = getattr(self, f"_{c['kind']}")
        r = fn(c)
        if c.get("negated"):
            r = CondResult(t_not(r.value), f"NICHT[{r.reason}]", r.missing, r.assumed)
        return r

    # Einzelne Arten -----------------------------------------------------------
    def _age(self, c: dict) -> CondResult:
        bd = parse_date(self.p.get("birth_date"))
        if not bd:
            return CondResult(TV.UNKNOWN, "Geburtsdatum fehlt", "Geburtsdatum")
        age = years_between(bd, self.ref) * (12 if c["unit"] == "months" else 1)
        ok = compare(c["comparator"], age, c["value"], c.get("value_high"))
        unit = "Monate" if c["unit"] == "months" else "Jahre"
        return CondResult(TV.TRUE if ok else TV.FALSE, f"Alter {age:.0f} {unit}, gefordert {fmt_threshold(c, unit)}")

    def _sex(self, c: dict) -> CondResult:
        sex = self.p.get("sex")
        if not sex:
            return CondResult(TV.UNKNOWN, "Geschlecht fehlt", "Geschlecht")
        return CondResult(TV.TRUE if sex in c["values"] else TV.FALSE, f"Geschlecht {sex}")

    def _condition(self, c: dict) -> CondResult:
        label = c.get("label", "Diagnose")
        inc, exc = c.get("histology_include") or [], c.get("histology_exclude") or []
        if not c.get("codes"):
            if inc or exc:
                return self._histology_only(c, label, inc, exc)
            return CondResult(TV.UNKNOWN, f"„{label}“ ohne Codierung – nicht automatisch prüfbar", None)
        hits: list[tuple[TV, dict]] = []
        comparable = False
        histology_mismatch = False
        other_malignancy = bool(c.get("other_malignancy"))
        for pc in self.p.get("conditions", []):
            if other_malignancy and self._belongs_to_primary(pc):
                continue  # „anderes Malignom“: eigene Tumorerkrankung und ihre Metastasen zählen nicht
            m = disease_code_match(c["codes"], pc.get("codes", []))
            if m is None:
                continue
            comparable = True
            if m is TV.FALSE:
                continue
            # Status/Zeitfenster prüfen
            refuted = pc.get("verification") == "refuted"
            if refuted:
                hits.append((TV.FALSE, pc))
                continue
            status_ok = self._clinical_status_ok(c["clinical_status"], pc)
            tw = c.get("time_window")
            tw_ok = self._condition_time_ok(tw, pc) if tw else TV.TRUE
            hist_ok = histology_check(inc, exc, pc.get("histology"))
            histology_mismatch = histology_mismatch or hist_ok is TV.FALSE
            hits.append((t_and([m, status_ok, tw_ok, hist_ok]), pc))
        positives = [pc for v, pc in hits if v is TV.TRUE]
        if positives:
            return CondResult(TV.TRUE, f"„{label}“: im Profil ({positives[0].get('label', '')})")
        unknowns = [pc for v, pc in hits if v is TV.UNKNOWN]
        if unknowns:
            pc = unknowns[0]
            if (inc or exc) and histology_check(inc, exc, pc.get("histology")) is TV.UNKNOWN:
                return CondResult(TV.UNKNOWN, f"„{label}“: Gewebeart bei „{pc.get('label', '')}“ nicht angegeben oder nicht eindeutig", "Gewebeart (Histologie)")
            return CondResult(TV.UNKNOWN, f"„{label}“: Profileintrag „{pc.get('label', '')}“ passt evtl. (Details prüfen)", f"Details zu {pc.get('label', 'Diagnose')}")
        if any(pc.get("verification") == "refuted" for v, pc in hits):
            return CondResult(TV.FALSE, f"„{label}“: laut Profil ausgeschlossen")
        if hits and histology_mismatch:
            hist = term.HISTOLOGY_DE.get(hits[0][1].get("histology") or "", hits[0][1].get("histology"))
            return CondResult(TV.FALSE, f"„{label}“: Gewebeart {hist} passt nicht")
        if hits:  # Treffer, aber Status/Zeitfenster passt nicht
            return CondResult(TV.FALSE, f"„{label}“: im Profil, aber Status/Zeitraum passt nicht")
        if not comparable and self.p.get("conditions"):
            systems = ", ".join(sorted({x["system"] for x in c["codes"]}))
            return CondResult(TV.UNKNOWN, f"„{label}“: nur als {systems} codiert – mit Profil nicht vergleichbar", None)
        if self.complete.get("conditions"):
            return CondResult(TV.FALSE, f"„{label}“: nicht im Profil (Diagnosen als vollständig bestätigt)", assumed=True)
        return CondResult(TV.UNKNOWN, f"„{label}“: keine Angabe", label)

    def _histology_only(self, c: dict, label: str, inc: list[str], exc: list[str]) -> CondResult:
        """Bedingung schränkt nur die Gewebeart der Grunderkrankung ein (z. B. „neuroendokrine Histologie“)."""
        prim = self._primary_conditions()
        if not prim:
            return CondResult(TV.UNKNOWN, f"„{label}“: Grunderkrankung nicht im Profil", "Grunderkrankung")
        pc = prim[0]
        v = histology_check(inc, exc, pc.get("histology"))
        want = fmt_histology(inc) if inc else "nicht " + fmt_histology(exc)
        if v is TV.UNKNOWN:
            missing = "Gewebeart (Histologie)" if not pc.get("histology") or pc.get("histology") == "other" else None
            return CondResult(TV.UNKNOWN, f"„{label}“: Gewebeart {'fehlt' if missing else 'nicht eindeutig zuordenbar'} (gefordert {want})", missing)
        hist = term.HISTOLOGY_DE.get(pc["histology"], pc["histology"])
        return CondResult(v, f"Gewebeart {hist}, gefordert {want}")

    def _belongs_to_primary(self, pc: dict) -> bool:
        if pc.get("primary"):
            return True
        return any(x.get("system") == "ICD-10-GM" and is_secondary_neoplasm(x["code"]) for x in pc.get("codes", []))

    def _clinical_status_ok(self, wanted: str, pc: dict) -> TV:
        status = pc.get("clinical_status")
        if wanted == "any":
            return TV.TRUE
        if not status:
            return TV.UNKNOWN
        if wanted == "active":
            return TV.TRUE if status == "active" else TV.FALSE
        return TV.TRUE if status in ("resolved", "remission", "inactive") else TV.FALSE

    def _condition_time_ok(self, tw: dict, pc: dict) -> TV:
        ref_day = parse_date(pc.get("abatement_date")) if pc.get("clinical_status") == "resolved" else None
        onset = parse_date(pc.get("onset_date"))
        anchor = ref_day or onset
        if not anchor:
            return TV.UNKNOWN
        days = (self.ref - anchor).days
        if tw["relation"] == "at_screening":
            # „tritt beim Screening auf“: nur neu aufgetretene Ereignisse (bekannte, ältere zählen nicht)
            if not onset:
                return TV.UNKNOWN
            return TV.TRUE if (self.ref - onset).days <= AT_SCREENING_DAYS else TV.FALSE
        if tw["relation"] == "within_past":
            # aktive Erkrankung reicht in jedes Fenster hinein
            if pc.get("clinical_status") == "active" and not pc.get("abatement_date"):
                return TV.TRUE
            return TV.TRUE if days <= window_days(tw) else TV.FALSE
        if onset:
            return TV.TRUE if (self.ref - onset).days >= window_days(tw) else TV.FALSE
        # Beginn unbekannt, Erkrankung abgeschlossen: Ende vor dem Fenster belegt, dass auch der Beginn davor lag
        return TV.TRUE if days >= window_days(tw) else TV.UNKNOWN

    def _primary_conditions(self) -> list[dict]:
        prim = [pc for pc in self.p.get("conditions", []) if pc.get("primary")]
        return prim or [pc for pc in self.p.get("conditions", []) if pc.get("clinical_status") == "active"][:1]

    def _stage(self, c: dict) -> CondResult:
        for pc in self._primary_conditions():
            for st in pc.get("stages", []):
                if st.get("system") != c["system"]:
                    continue
                ok = any(stage_matches(v, st["value"]) for v in c["values"])
                return CondResult(TV.TRUE if ok else TV.FALSE, f"Stadium {st['value']} ({c['system']}), gefordert {'/'.join(c['values'])}")
        return CondResult(TV.UNKNOWN, f"Stadium nach {c['system']} nicht im Profil", f"Stadium ({c['system']})")

    def _disease_status(self, c: dict) -> CondResult:
        status = c["status"]
        names = {
            "metastatic": "metastasiert", "locally_advanced": "lokal fortgeschritten", "advanced": "fortgeschritten",
            "unresectable": "nicht operabel", "recurrent_or_relapsed": "Rezidiv", "refractory": "refraktär",
            "progressive": "Progress dokumentiert", "measurable_disease": "messbare Erkrankung (RECIST)",
            "evaluable_disease": "beurteilbare Erkrankung", "newly_diagnosed": "neu diagnostiziert",
            "in_remission": "in Remission", "symptomatic": "symptomatisch",
        }
        name = names.get(status, status)
        for pc in self._primary_conditions():
            ds = pc.get("disease_status", {})
            if status == "advanced" and (ds.get("metastatic") or ds.get("locally_advanced")):
                return CondResult(TV.TRUE, f"{name}: ja")
            if status in ds:
                return CondResult(TV.TRUE if ds[status] else TV.FALSE, f"{name}: {'ja' if ds[status] else 'nein'}")
            # Ableitung: UICC-Stadium IV ⇒ metastasiert/fortgeschritten
            if status in ("metastatic", "advanced") and any(
                st.get("system") == "UICC_AJCC" and _roman_part(st.get("value", "")) == "IV" for st in pc.get("stages", [])
            ):
                return CondResult(TV.TRUE, f"{name}: abgeleitet aus Stadium IV")
            if status == "advanced" and ds.get("metastatic") is False and ds.get("locally_advanced") is False:
                return CondResult(TV.FALSE, f"{name}: nein")
        return CondResult(TV.UNKNOWN, f"{name}: keine Angabe", name)

    def _biomarker(self, c: dict) -> CondResult:
        marker = term.normalize_marker(c["marker"])
        label = c.get("label") or c["marker"]
        biomarkers = self.p.get("biomarkers", [])
        if marker == "HR":  # Hormonrezeptor = ER oder PR
            er = next((b for b in biomarkers if term.normalize_marker(b["marker"]) == "ER"), None)
            pr = next((b for b in biomarkers if term.normalize_marker(b["marker"]) == "PR"), None)
            pos = [b for b in (er, pr) if b and b["result"] in ("positive", "low", "overexpressed")]
            neg = [b for b in (er, pr) if b and b["result"] == "negative"]
            if c["result"] == "positive":
                if pos:
                    return CondResult(TV.TRUE, "Hormonrezeptor positiv (ER/PR)")
                if len(neg) == 2:
                    return CondResult(TV.FALSE, "Hormonrezeptor negativ (ER und PR)")
            elif c["result"] == "negative":
                if pos:
                    return CondResult(TV.FALSE, "Hormonrezeptor positiv (ER/PR)")
                if len(neg) == 2:
                    return CondResult(TV.TRUE, "Hormonrezeptor negativ (ER und PR)")
            return CondResult(TV.UNKNOWN, "Hormonrezeptorstatus unvollständig", "Hormonrezeptorstatus (ER/PR)")
        found = [b for b in biomarkers if term.normalize_marker(b["marker"]) == marker]
        if not found:
            return CondResult(TV.UNKNOWN, f"{label}: nicht getestet/keine Angabe", f"Biomarker {c['marker']}")
        b = found[0]
        want = c["result"]
        if term.normalize_marker(c["marker"]) == "HER2" and b["result"] == "low" and want in ("positive", "amplified", "overexpressed"):
            return CondResult(TV.FALSE, f"{label}: HER2-low gilt nicht als HER2-positiv")
        if b["result"] in term.BIOMARKER_RESULT_CONTRADICTS.get(want, set()):
            return CondResult(TV.FALSE, f"{label}: Befund „{b['result']}“, gefordert „{want}“")
        if b["result"] not in term.BIOMARKER_RESULT_SATISFIES.get(want, {want}):
            return CondResult(TV.UNKNOWN, f"{label}: Befund „{b['result']}“ nicht eindeutig vergleichbar mit „{want}“", f"Biomarker {c['marker']} (Detailbefund)")
        if c.get("variant"):
            alts = [a.strip().lower() for a in re.split(r"\bor\b|,|/|;", c["variant"]) if a.strip()]
            pv = (b.get("variant") or "").lower()
            v = variant_satisfies(term.normalize_marker(c["marker"]), alts, pv)
            if v is TV.UNKNOWN:
                if not pv:
                    return CondResult(TV.UNKNOWN, f"{label}: Variante nicht angegeben (gefordert {c['variant']})", f"Variante {c['marker']}")
                return CondResult(TV.UNKNOWN, f"{label}: Variante {b.get('variant')} – ob „{c['variant']}“ zutrifft, ist nicht automatisch entscheidbar", None)
            if v is TV.FALSE:
                return CondResult(TV.FALSE, f"{label}: Variante {b.get('variant')}, gefordert {c['variant']}")
        if c.get("comparator"):
            if b.get("value") is None:
                return CondResult(TV.UNKNOWN, f"{label}: Messwert fehlt", f"Messwert {c['marker']}")
            if (term.normalize_unit(b.get("unit")) or "") != (term.normalize_unit(c.get("unit")) or ""):
                return CondResult(TV.UNKNOWN, f"{label}: Einheit {b.get('unit')} ≠ {c.get('unit')}", f"Messwert {c['marker']} ({c.get('unit')})")
            ok = compare(c["comparator"], b["value"], c["value"], c.get("value_high"))
            return CondResult(TV.TRUE if ok else TV.FALSE, f"{label}: {b['value']:g} {b.get('unit') or ''}, gefordert {fmt_threshold(c)}")
        return CondResult(TV.TRUE, f"{label}: {b['result']}{' (' + b['variant'] + ')' if b.get('variant') else ''}")

    def _observation(self, c: dict) -> CondResult:
        key = c["analyte"]
        if key == "other" and c.get("loinc"):
            key = term.LOINC_TO_ANALYTE.get(c["loinc"], "other")
        label = c.get("label") or key
        if key == "other":
            return CondResult(TV.UNKNOWN, f"{label}: Messgröße nicht im Katalog", None)
        obs = sorted(
            (o for o in self.p.get("observations", []) if o.get("analyte") == key or term.LOINC_TO_ANALYTE.get(o.get("loinc", "")) == key),
            key=lambda o: o.get("date", ""), reverse=True,
        )
        name = term.ANALYTES[key].label_de if key in term.ANALYTES else label
        if not obs:
            return CondResult(TV.UNKNOWN, f"{name}: kein Wert im Profil", f"{name} ({fmt_threshold(c)})")
        o = obs[0]
        d = parse_date(o.get("date"))
        if d and (self.ref - d).days > self.max_obs_age:
            return CondResult(TV.UNKNOWN, f"{name}: letzter Wert vom {d.isoformat()} ist veraltet", f"{name} (aktueller Wert)")
        unit = c["unit"]
        if unit in ("xULN", "xLLN"):
            ref = o.get("ref_high") if unit == "xULN" else o.get("ref_low")
            if not ref:
                return CondResult(TV.UNKNOWN, f"{name}: Normgrenze fehlt für Vergleich {fmt_threshold(c)}", f"Normbereich {name}")
            ratio = o["value"] / ref
            ok = compare(c["comparator"], ratio, c["value"], c.get("value_high"))
            return CondResult(TV.TRUE if ok else TV.FALSE, f"{name}: {o['value']:g} {o.get('unit', '')} = {ratio:.2f}×{'ONG' if unit == 'xULN' else 'UNG'}, gefordert {fmt_threshold(c, '× ' + ('ONG' if unit == 'xULN' else 'UNG'))}")
        crit_v = term.to_canonical(key, c["value"], unit)
        crit_vh = term.to_canonical(key, c["value_high"], unit) if c.get("value_high") is not None else None
        prof_v = term.to_canonical(key, o["value"], o.get("unit"))
        if crit_v is None or prof_v is None:
            return CondResult(TV.UNKNOWN, f"{name}: Einheiten nicht umrechenbar ({o.get('unit')} vs. {unit})", f"{name} in {unit}")
        ok = compare(c["comparator"], prof_v, crit_v, crit_vh)
        return CondResult(TV.TRUE if ok else TV.FALSE, f"{name}: {o['value']:g} {o.get('unit', '')}, gefordert {fmt_threshold(c)}")

    def _score(self, c: dict) -> CondResult:
        scale = c["scale"]
        label = c.get("label") or scale
        scores = sorted(self.p.get("scores", []), key=lambda s: s.get("date", ""), reverse=True)
        direct = [s for s in scores if s["scale"] == scale]
        if direct:
            s = direct[0]
            ok = compare(c["comparator"], s["value"], c["value"], c.get("value_high"))
            return CondResult(TV.TRUE if ok else TV.FALSE, f"{scale} {s['value']:g}, gefordert {fmt_threshold(c, '')}")
        if scale in ("ECOG", "KARNOFSKY"):
            other = "KARNOFSKY" if scale == "ECOG" else "ECOG"
            alt = [s for s in scores if s["scale"] == other]
            if alt:
                s = alt[0]
                if scale == "KARNOFSKY":
                    lo, hi = term.ECOG_TO_KPS[int(s["value"])]
                    v = compare_interval(c["comparator"], lo, hi, c["value"], c.get("value_high"))
                    return CondResult(v, f"ECOG {s['value']:g} ≈ Karnofsky {lo}–{hi}, gefordert {fmt_threshold(c, '')}", None if v is not TV.UNKNOWN else "Karnofsky-Index")
                ecog = term.kps_to_ecog(s["value"])
                ok = compare(c["comparator"], ecog, c["value"], c.get("value_high"))
                return CondResult(TV.TRUE if ok else TV.FALSE, f"Karnofsky {s['value']:g} ≈ ECOG {ecog}, gefordert {fmt_threshold(c, '')}")
        return CondResult(TV.UNKNOWN, f"{label}: keine Angabe", f"{label}")

    def _therapy(self, c: dict) -> CondResult:
        label = c.get("label") or c["therapy_class"]
        if c["therapy_class"] in ("drug_class_other", "other") and not c.get("substances") and not c.get("atc_codes"):
            return CondResult(TV.UNKNOWN, f"„{label}“: Wirkstoffgruppe nicht automatisch prüfbar", None)
        matching, maybe = [], []
        for t in self.p.get("therapies", []):
            hit = self._therapy_matches(c, t)
            if hit is TV.FALSE:
                continue
            if not self._timing_ok(c["timing"], t):
                continue
            if c.get("outcome") not in (None, "any") and t.get("outcome") != c["outcome"]:
                continue
            want = setting_groups(c.get("setting"))
            if want:
                have = setting_groups(t.get("setting"))
                if have and not (have & want):
                    continue  # z. B. adjuvante Chemo zählt nicht als Linie „im metastasierten Stadium“
                if not have:
                    hit = TV.UNKNOWN if hit is TV.TRUE else hit
            (matching if hit is TV.TRUE else maybe).append(t)
        # maybe: gleiche Therapieklasse, aber nicht sicher die gemeinte (andere Wirkstoffe der Klasse oder
        # Eingriff ohne Codes, z. B. „Magenbypass“ vs. Brust-OP) – ergibt höchstens „unbekannt“
        maybe_note = (f"„{label}“: {maybe[0].get('label')} gehört zur selben Klasse, ob gemeint, ist offen" if maybe else "")

        tw = c.get("time_window")
        if tw and tw["relation"] == "more_than_ago" and c["timing"] == "current":
            # Laufende Therapie „seit mindestens X“ (z. B. stabile Dosis ≥ 4 Wochen): Beginn vor dem Fenster
            days = window_days(tw)
            started = [t for t in matching if parse_date(t.get("start_date"))]
            long_enough = [t for t in started if (self.ref - parse_date(t["start_date"])).days >= days]
            if long_enough:
                return CondResult(TV.TRUE, f"„{label}“: {long_enough[0].get('label')} seit mehr als {fmt_window(tw)}")
            if maybe:
                return CondResult(TV.UNKNOWN, maybe_note, None)
            if started and len(started) == len(matching):
                return CondResult(TV.FALSE, f"„{label}“: {started[0].get('label')} erst seit weniger als {fmt_window(tw)}")
            if matching:
                return CondResult(TV.UNKNOWN, f"„{label}“: Beginn der Therapie unbekannt", "Therapiebeginn")
            if self.complete.get("therapies"):
                return CondResult(TV.FALSE, f"„{label}“: nicht im Profil (Therapien als vollständig bestätigt)", assumed=True)
            return CondResult(TV.UNKNOWN, f"„{label}“: keine Angabe", "Vortherapien")
        if tw and tw["relation"] == "more_than_ago":
            # Auswaschphase: erfüllt, wenn keine passende Therapie innerhalb des Fensters liegt
            days = window_days(tw)
            recent = [t for t in matching if self._therapy_within(t, days)]
            if recent:
                return CondResult(TV.FALSE, f"„{label}“: {recent[0].get('label')} innerhalb der letzten {fmt_window(tw)}")
            if any(self._therapy_within(t, days) for t in maybe):
                return CondResult(TV.UNKNOWN, maybe_note, None)
            if matching or maybe or self.complete.get("therapies"):
                return CondResult(TV.TRUE, f"„{label}“: keine Gabe in den letzten {fmt_window(tw)}", assumed=not (matching or maybe))
            return CondResult(TV.UNKNOWN, f"„{label}“: Vortherapien unvollständig", "Vortherapien")
        if tw and tw["relation"] in ("within_past", "at_screening"):
            matching = [t for t in matching if self._therapy_within(t, window_days(tw))]
            maybe = [t for t in maybe if self._therapy_within(t, window_days(tw))]
        if not matching and maybe:
            return CondResult(TV.UNKNOWN, maybe_note, None)

        if c.get("lines_comparator"):
            if c["lines_comparator"] == "between":  # Regelformat ohne Obergrenze für die Zahl der Linien
                return CondResult(TV.UNKNOWN, f"„{label}“: Zahl der Therapielinien als Bereich – nicht automatisch prüfbar", None)
            lines = {t.get("line") or i for i, t in enumerate(matching)}
            n = len(lines)
            if not matching and not self.complete.get("therapies"):
                return CondResult(TV.UNKNOWN, f"„{label}“: Vortherapien unvollständig", "Vortherapien")
            ok = compare(c["lines_comparator"], n, c["lines_value"], None)
            return CondResult(TV.TRUE if ok else TV.FALSE, f"„{label}“: {n} passende Therapielinie(n), gefordert {OP_DE[c['lines_comparator']]} {c['lines_value']:g}")
        if matching:
            return CondResult(TV.TRUE, f"„{label}“: im Profil ({matching[0].get('label')})")
        if self.complete.get("therapies"):
            return CondResult(TV.FALSE, f"„{label}“: nicht im Profil (Therapien als vollständig bestätigt)", assumed=True)
        return CondResult(TV.UNKNOWN, f"„{label}“: keine Angabe", "Vortherapien")

    def _therapy_matches(self, c: dict, t: dict) -> TV:
        """TRUE: genannter Wirkstoff/ATC trifft bzw. reines Klassen-Kriterium trifft.
        UNKNOWN: Wirkstoffe genannt, keiner trifft, aber dieselbe Klasse (Beispiel-Liste oder andere Gruppe?).
        FALSE: weder Wirkstoff noch Klasse."""
        subs = {s.lower() for s in t.get("substances", [])}
        atcs = [a.upper() for a in t.get("atc_codes", [])]
        classes = term.therapy_class_closure(set(t.get("therapy_classes", []))) | term.classes_from_atc(atcs)
        class_hit = c["therapy_class"] in classes
        if c["therapy_class"] in PROCEDURE_CLASSES and not c.get("substances") and not c.get("atc_codes"):
            # Eingriffe sind nicht codiert: „Magenbypass“ und „Brust-OP“ sind beide „surgery“
            return (TV.UNKNOWN if class_hit and not _generic_procedure(c.get("label", "")) else TV.TRUE) if class_hit else TV.FALSE
        if c.get("substances") or c.get("atc_codes"):
            if any(s.lower() in subs for s in c.get("substances", [])):
                return TV.TRUE
            if any(a.startswith(ca.upper()) for ca in c.get("atc_codes", []) for a in atcs):
                return TV.TRUE
            if c["therapy_class"] in ("specific_substance", "drug_class_other", "other"):
                return TV.FALSE
            scope = c.get("substances_scope") or "unspecified"
            if scope == "exhaustive":
                return TV.FALSE  # abschließende Liste: andere Wirkstoffe der Klasse sind nicht gemeint
            if scope == "examples" and class_hit and c["therapy_class"] in term.FINE_THERAPY_CLASSES:
                return TV.TRUE  # „z. B. Osimertinib“ bei enger Klasse (EGFR-TKI): jeder Wirkstoff der Klasse
            return TV.UNKNOWN if class_hit else TV.FALSE
        return TV.TRUE if class_hit else TV.FALSE

    def _timing_ok(self, timing: str, t: dict) -> bool:
        start, end = parse_date(t.get("start_date")), parse_date(t.get("end_date"))
        ongoing = end is None or end >= self.ref
        if timing == "current":
            return ongoing and (start is None or start <= self.ref)
        if timing == "prior":
            return start is None or start <= self.ref
        return True

    def _therapy_within(self, t: dict, days: float) -> bool:
        end = parse_date(t.get("end_date"))
        last = self.ref if end is None or end >= self.ref else end
        return (self.ref - last).days <= days

    def _reproductive_status(self, c: dict) -> CondResult:
        status = c["status"]
        names = {"pregnant": "schwanger", "breastfeeding": "stillend", "childbearing_potential": "gebärfähig", "postmenopausal": "postmenopausal"}
        if self.p.get("sex") == "male" and status != "postmenopausal":
            return CondResult(TV.FALSE, f"{names[status]}: nein (männlich)")
        rep = self.p.get("reproductive", {})
        if status in rep:
            return CondResult(TV.TRUE if rep[status] else TV.FALSE, f"{names[status]}: {'ja' if rep[status] else 'nein'}")
        return CondResult(TV.UNKNOWN, f"{names[status]}: keine Angabe", names[status])


_SETTING_ADVANCED = ("metasta", "advanced", "unresectable", "inoperable", "recurren", "relapse", "palliativ", "refractory")
_SETTING_EARLY = ("adjuvant", "neoadjuvant", "perioperativ", "curative", "early", "localized", "kurativ")


def setting_groups(text: str | None) -> set[str]:
    """Behandlungs-Setting grob: „advanced“ (metastasiert, lokal fortgeschritten, palliativ) oder „early“
    (neo-/adjuvant, kurativ). Andere Angaben (Applikationsweg, Körperregion) werden ignoriert."""
    t = (text or "").lower()
    out = set()
    if any(k in t for k in _SETTING_ADVANCED):
        out.add("advanced")
    if any(k in t for k in _SETTING_EARLY):
        out.add("early")
    return out


PROCEDURE_CLASSES = {"surgery", "radiotherapy"}
_GENERIC_PROCEDURE_RE = re.compile(
    r"^\s*(any\s+|prior\s+|previous\s+|recent\s+)?(surgery|surgical procedure|operation|radiotherapy|"
    r"radiation( therapy)?|irradiation)\s*$", re.IGNORECASE)


def _generic_procedure(label: str) -> bool:
    """„Surgery“, „Radiotherapy“ – ohne Organ/Art/Größe; dann zählt jede OP bzw. Bestrahlung.
    „Major surgery“ zählt nicht: ob eine OP „groß“ war, steht nicht im Profil."""
    return bool(_GENERIC_PROCEDURE_RE.match(label or ""))


def _variant_norm(s: str) -> str:
    s = s.lower()
    for a, b in (("exon", "ex"), ("deletion", "del"), ("insertion", "ins"), ("substitution", ""),
                 ("mutation", ""), ("p.", ""), (" ", ""), ("-", ""), ("_", "")):
        s = s.replace(a, b)
    return s


# Erkannte Schreibweisen konkreter Varianten (nach _variant_norm). Nur zwischen erkannten Schreibweisen ist ein
# „nicht erfüllt“ sicher; sonst (Freitext, „other“, cDNA, Assay-Namen) bleibt der Vergleich „unbekannt“.
_DIGITS = "0123456789"
_AA1 = "acdefghiklmnpqrstvwy"
_AA3 = {"ala": "a", "arg": "r", "asn": "n", "asp": "d", "cys": "c", "gln": "q", "glu": "e", "gly": "g", "his": "h",
        "ile": "i", "leu": "l", "lys": "k", "met": "m", "phe": "f", "pro": "p", "ser": "s", "thr": "t", "trp": "w",
        "tyr": "y", "val": "v"}
_IND_KINDS = (("delins", "del"), ("del", "del"), ("ins", "ins"), ("dup", "ins"))
_EXON_KINDS = {"": None, "del": "del", "dels": "del", "ins": "ins", "inss": "ins", "skipping": "skipping", "skip": "skipping"}
# Exon-Grenzen (Codons), um Deletionen/Insertionen auf Proteinebene einem Exon-Ereignis zuzuordnen
# (E746_A750del = Exon-19-Deletion, D770_N771insSVD = Exon-20-Insertion)
GENE_EXONS = {"EGFR": ((18, 688, 728), (19, 729, 761), (20, 762, 823), (21, 824, 875))}
# Verneinungen in einer Variantenangabe („without T790M“, „non-V600“, „keine ESR1-Mutation“) – nie als Treffer werten
_NEGATION_WORDS = {"without", "non", "not", "no", "excluding", "except", "negative", "absent", "absence", "wildtype",
                   "kein", "keine", "ohne", "nicht"}
_NEGATION_PAIRS = {("other", "than"), ("wild", "type")}
# Herkunft (Keimbahn/somatisch): erfüllt nur, wenn das Profil dieselbe Herkunft nennt
_ORIGIN_WORDS = {"germline": ("germline", "keimbahn"), "somatic": ("somatic", "somatisch")}


def _ascii_words(s: str) -> list[str]:
    """Wörter aus ASCII-Buchstaben/-Ziffern; jedes andere Zeichen trennt."""
    words, cur = [], ""
    for ch in s:
        if ch.isascii() and ch.isalnum():
            cur += ch
        elif cur:
            words.append(cur)
            cur = ""
    if cur:
        words.append(cur)
    return words


def _negated(s: str) -> bool:
    w = _ascii_words(s)
    return any(x in _NEGATION_WORDS for x in w) or any(pair in _NEGATION_PAIRS for pair in itertools.pairwise(w))


def _origins(s: str) -> set[str]:
    return {o for o, words in _ORIGIN_WORDS.items() if any(x in s for x in words)}


def _strip_origin(s: str) -> str:
    for words in _ORIGIN_WORDS.values():
        for x in words:
            s = s.replace(x, "")
    return s


def _read_residue(s: str, i: int) -> tuple[str, int, int] | None:
    """Aminosäure (Ein- oder Dreibuchstabencode) mit Position ab Index i → (Aminosäure, Position, nächster Index)."""
    if i + 1 < len(s) and s[i] in _AA1 and s[i + 1] in _DIGITS:
        aa, j = s[i], i + 1
    elif i + 3 < len(s) and s[i:i + 3] in _AA3 and s[i + 3] in _DIGITS:
        aa, j = _AA3[s[i:i + 3]], i + 3
    else:
        return None
    k = j
    while k < len(s) and s[k] in _DIGITS:
        k += 1
    return (aa, int(s[j:k]), k) if k - j <= 5 else None


def variant_notation(v: str) -> tuple | None:
    """Erkannte Schreibweise einer normalisierten Variante (siehe _variant_norm):
    ("sub", Ausgangs-AS, Position, Ziel-AS)  Austausch: l858r, leu858arg, g719x (x = beliebig), v600 (= v600x), r1443*
    ("ind", von, bis, "del" | "ins")         Deletion/Insertion auf Proteinebene: e746a750del, l747p753delinss, a767v769dup
    ("exon", Exon, "del" | "ins" | "skipping" | None)  Exon-Ereignis: ex19del, ex20ins, ex14skipping, ex19 (beliebig)
    None: nicht erkannt."""
    if v.startswith("ex"):
        k = 2
        while k < len(v) and v[k] in _DIGITS:
            k += 1
        if 2 < k <= 5 and v[k:] in _EXON_KINDS:
            return ("exon", int(v[2:k]), _EXON_KINDS[v[k:]])
        return None
    first = _read_residue(v, 0)
    if first is None:
        return None
    ref, pos, i = first
    rest = v[i:]
    if rest in ("", "x"):
        return ("sub", ref, pos, "x")
    if rest in ("*", "ter"):
        return ("sub", ref, pos, "*")
    if len(rest) == 1 and rest in _AA1:
        return ("sub", ref, pos, rest)
    if rest in _AA3:
        return ("sub", ref, pos, _AA3[rest])
    end = pos
    second = _read_residue(v, i)
    if second is not None:
        end, i = second[1], second[2]
        rest = v[i:]
    for prefix, kind in _IND_KINDS:
        if rest.startswith(prefix) and all(ch in _AA1 or ch == "x" for ch in rest[len(prefix):]):
            return ("ind", pos, end, kind) if pos <= end else None
    return None


def _exon_event(marker: str, n: tuple) -> tuple | None:
    if n[0] == "exon":
        return n
    if n[0] == "ind":
        for exon, lo, hi in GENE_EXONS.get(marker, ()):
            if lo <= n[1] and n[2] <= hi:
                return ("exon", exon, n[3])
    return None


def _compare_notations(marker: str, a: tuple, p: tuple) -> TV:
    """Geforderte Variante a gegen Profilvariante p, beide in erkannter Schreibweise."""
    if a[0] == "sub" and p[0] == "sub":
        if a[2] != p[2]:
            return TV.FALSE  # andere Position
        if a[1] != p[1]:
            return TV.UNKNOWN  # widersprüchliche Ausgangsaminosäure
        if a[3] == "x" or a[3] == p[3]:
            return TV.TRUE  # „G719X“: jeder Austausch an Position 719
        return TV.UNKNOWN if p[3] == "x" else TV.FALSE
    if a[0] == "sub" or p[0] == "sub":
        other = p if a[0] == "sub" else a
        # Ein Austausch ist keine Deletion/Insertion; Exon-Skipping kann aber durch einen Austausch entstehen
        return TV.FALSE if other[0] == "ind" or other[2] in ("del", "ins") else TV.UNKNOWN
    if a[0] == "ind" and p[0] == "ind":
        return TV.UNKNOWN if a[1:] == p[1:] else TV.FALSE  # gleiche Position, nur andere Schreibweise: offen
    ea, ep = _exon_event(marker, a), _exon_event(marker, p)
    if ea is None or ep is None:
        return TV.UNKNOWN
    if ea[1] != ep[1]:
        return TV.FALSE  # anderes Exon
    if a[0] == "ind":  # bestimmte Deletion/Insertion gefordert, Profil nennt nur das Exon-Ereignis
        return TV.FALSE if ep[2] in ("del", "ins") and ep[2] != ea[2] else TV.UNKNOWN
    if ea[2] is None or ea[2] == ep[2]:
        return TV.TRUE
    if ep[2] is None or "skipping" in (ea[2], ep[2]):
        return TV.UNKNOWN
    return TV.FALSE


def _concrete_variant(marker: str, a: str, pv: str, p_notation: tuple | None) -> TV:
    """Konkrete Variante (normalisiert) gegen die normalisierte Profilvariante."""
    if not a or not pv:
        return TV.UNKNOWN
    if a == pv:
        return TV.TRUE
    a_notation = variant_notation(a)
    if a_notation is not None and p_notation is not None:
        return _compare_notations(marker, a_notation, p_notation)
    return TV.TRUE if a in pv or pv in a else TV.UNKNOWN


# Variantenklassen: Das LLM schreibt oft „activating mutation“ statt konkreter Varianten. Die Tabellen
# nennen die Varianten, die sicher dazugehören (normalisierte Präfixe). Nicht gelistet ⇒ „unbekannt“.
_EGFR_COMMON = ["ex19del", "l858r"]
_EGFR_SENSITIZING = _EGFR_COMMON + ["g719", "l861q", "s768i"]
ACTIVATING_VARIANTS = {
    "EGFR": _EGFR_SENSITIZING + ["ex20ins"], "KRAS": ["g12", "g13", "q61"], "NRAS": ["g12", "g13", "q61"],
    "BRAF": ["v600"], "ERBB2": ["ex20ins", "s310", "l755", "v777"], "PIK3CA": ["e542", "e545", "h1047"],
}
VARIANT_CLASSES = {
    "activating": ACTIVATING_VARIANTS, "actionable": ACTIVATING_VARIANTS, "targetable": ACTIVATING_VARIANTS,
    "driver": ACTIVATING_VARIANTS, "oncogenic": ACTIVATING_VARIANTS,
    "sensitizing": {"EGFR": _EGFR_SENSITIZING}, "sensitising": {"EGFR": _EGFR_SENSITIZING},
    "common": {"EGFR": _EGFR_COMMON}, "classical": {"EGFR": _EGFR_COMMON}, "classic": {"EGFR": _EGFR_COMMON},
}
# Begriffe ohne Einschränkung der Variante (Befund „mutiert“ im Profil genügt). Herkunft (germline/somatic) zählt
# nicht dazu: Sie muss im Profil stehen.
GENERIC_VARIANT_TERMS = ("any", "pathogenic", "deleterious", "mutation", "mutated", "alteration", "loss of function",
                         "loss-of-function")


def variant_satisfies(marker: str, alts: list[str], profile_variant: str) -> TV:
    """Erfüllt die Profilvariante eine der geforderten Alternativen? (Eingaben kleingeschrieben.)

    Konkrete Varianten (mit Ziffern): gleiche Schreibweise oder Teilstring ⇒ TRUE. FALSE nur, wenn beide Seiten in einer
    erkannten, vergleichbaren Schreibweise stehen (variant_notation: L858R/G719X, E746_A750del, „exon 19 deletion“);
    sonst UNKNOWN. Klassen („activating“) über Tabellen; generische Begriffe genügen. Verneinte Angaben („without
    T790M“, „non-V600“) und eine geforderte Herkunft (germline/somatic), die das Profil nicht nennt, ergeben
    höchstens UNKNOWN."""
    if _negated(profile_variant):
        return TV.UNKNOWN
    wanted = set().union(*(_origins(a) for a in alts))
    origin_ok = len(wanted) != 1 or bool(wanted & _origins(profile_variant))  # „germline or somatic“: egal
    pv = _variant_norm(_strip_origin(profile_variant))
    p_notation = variant_notation(pv)
    p_exon = _exon_event(marker, p_notation) if p_notation is not None and p_notation[0] == "ind" else None
    p_forms = [pv] + ([f"ex{p_exon[1]}{p_exon[2]}"] if p_exon is not None else [])
    undecided = found = False
    for alt in alts:
        if _negated(alt):
            undecided = True
            continue
        a = _strip_origin(alt)
        if not _ascii_words(a) and _origins(alt):  # nur die Herkunft („germline“): jede Variante dieser Herkunft
            found = True
            break
        if re.search(r"\d", a):  # konkrete Variante: Exon 19, L858R, G12C, V600E
            v = _concrete_variant(marker, _variant_norm(a), pv, p_notation)
            if v is TV.TRUE:
                found = True
                break
            undecided = undecided or v is TV.UNKNOWN
            continue
        table = next((t for k, t in VARIANT_CLASSES.items() if k in a), None)
        if table is not None:
            known = table.get(marker)
            if known and pv and any(f.startswith(k) or k in f for f in p_forms for k in known):
                found = True
                break
            undecided = True
            continue
        if any(g in a for g in GENERIC_VARIANT_TERMS):
            found = True
            break
        undecided = True
    if found:
        return TV.TRUE if origin_ok else TV.UNKNOWN
    return TV.UNKNOWN if undecided else TV.FALSE


def _roman_part(value: str) -> str:
    m = re.match(r"^(IV|V|I{1,3}|0)", value.strip().upper())
    return m.group(1) if m else value.strip().upper()


def stage_matches(criterion_value: str, profile_value: str) -> bool:
    """'III' trifft 'IIIB'; 'IIIB' trifft nur 'IIIB'; 'I' trifft nicht 'IV'; 'M1' trifft 'M1a'."""
    c, p = criterion_value.strip().upper(), profile_value.strip().upper()
    if c == p:
        return True
    if re.match(r"^(IV|V|I{1,3}|0)", c) and re.match(r"^(IV|V|I{1,3}|0)", p):
        return _roman_part(c) == _roman_part(p) and p.startswith(c)
    return p.startswith(c) and not p[len(c):len(c) + 1].isdigit()


# --------------------------------------------------------------------------- Krankheitsbereiche (MeSH)
#
# Grober Vorfilter für Studien, deren Kriterien die Grunderkrankung nicht prüfbar festlegen (z. B. Register
# mit „OCT vor Koronareingriff“). Studie: MeSH-Oberbegriffe (C-Baum) aus dem Register; Profil: ICD-10-Kapitel
# der aktiven Diagnosen. Kein Filter, wenn eine Seite unbekannt ist.

MESH_AREAS = {
    "Infections", "Neoplasms", "Musculoskeletal Diseases", "Digestive System Diseases", "Stomatognathic Diseases",
    "Respiratory Tract Diseases", "Otorhinolaryngologic Diseases", "Nervous System Diseases", "Eye Diseases",
    "Urogenital Diseases", "Female Urogenital Diseases and Pregnancy Complications", "Male Urogenital Diseases",
    "Cardiovascular Diseases", "Hemic and Lymphatic Diseases",
    "Congenital, Hereditary, and Neonatal Diseases and Abnormalities", "Skin and Connective Tissue Diseases",
    "Nutritional and Metabolic Diseases", "Endocrine System Diseases", "Immune System Diseases",
    "Disorders of Environmental Origin", "Wounds and Injuries", "Mental Disorders", "Chemically-Induced Disorders",
    "Occupational Diseases",
}
_CONGENITAL = "Congenital, Hereditary, and Neonatal Diseases and Abnormalities"
_UROGENITAL = {"Urogenital Diseases", "Female Urogenital Diseases and Pregnancy Complications", "Male Urogenital Diseases"}
# (von, bis) auf Kategorieebene → Bereiche
ICD_AREAS = [
    ("A00", "B99", {"Infections"}),
    ("C00", "D48", {"Neoplasms"}),
    ("D50", "D89", {"Hemic and Lymphatic Diseases", "Immune System Diseases"}),
    ("E00", "E69", {"Endocrine System Diseases", "Nutritional and Metabolic Diseases"}),
    ("E70", "E90", {"Nutritional and Metabolic Diseases", _CONGENITAL}),
    ("F00", "F03", {"Mental Disorders", "Nervous System Diseases"}),
    ("F04", "F99", {"Mental Disorders"}),
    ("G00", "G99", {"Nervous System Diseases"}),
    ("H00", "H59", {"Eye Diseases"}),
    ("H60", "H95", {"Otorhinolaryngologic Diseases"}),
    ("I00", "I99", {"Cardiovascular Diseases"}),
    ("J00", "J99", {"Respiratory Tract Diseases"}),
    ("K00", "K14", {"Stomatognathic Diseases", "Digestive System Diseases"}),
    ("K20", "K93", {"Digestive System Diseases"}),
    ("L00", "L99", {"Skin and Connective Tissue Diseases"}),
    ("M00", "M99", {"Musculoskeletal Diseases", "Skin and Connective Tissue Diseases"}),
    ("N00", "N99", _UROGENITAL),
    ("O00", "O99", {"Female Urogenital Diseases and Pregnancy Complications"}),
    ("P00", "P96", {_CONGENITAL}),
    ("Q00", "Q99", {_CONGENITAL}),
    ("S00", "T35", {"Wounds and Injuries"}),
    ("T36", "T65", {"Chemically-Induced Disorders"}),
]


def icd_areas(code: str) -> set[str]:
    k = _icd_norm(code)[:3]
    return set().union(*[areas for lo, hi, areas in ICD_AREAS if lo <= k <= hi]) if k else set()


def profile_areas(profile: dict) -> set[str] | None:
    """Bereiche aller aktiven, nicht verneinten Diagnosen; None, wenn eine davon nicht zuordenbar ist."""
    out: set[str] = set()
    for pc in profile.get("conditions", []):
        if pc.get("verification") == "refuted" or pc.get("clinical_status") not in (None, "active"):
            continue
        icd = [c["code"] for c in pc.get("codes", []) if c.get("system") == "ICD-10-GM"]
        areas = set().union(*[icd_areas(c) for c in icd]) if icd else set()
        if not areas:
            if pc.get("primary"):
                return None  # Grunderkrankung ohne zuordenbaren Code: lieber nicht filtern
            continue
        out |= areas
    return out or None


def trial_areas(trial: dict) -> set[str]:
    return {t for t in trial.get("mesh_terms", []) + trial.get("mesh_ancestors", []) if t in MESH_AREAS}


# --------------------------------------------------------------------------- Kriterien & Studien

# Hinweis für Studien ohne auswertbare Kriterien (Status „möglicherweise passend“, nie „passend“)
NO_CRITERIA_NOTE = "Kriterien der Studie nicht automatisch prüfbar"

# Kategorien, in denen ein ungeprüftes LLM-„nein“ nur „offen“ ergibt (Stufe 1: höchste Fehlerraten)
DOWNGRADE_CATEGORIES = {"primary_diagnosis", "prior_therapy"}


def evaluate_criterion(ev: Evaluator, crit: dict) -> CriterionResult:
    if crit["formalizability"] == "none" or not crit["conditions"]:
        # ohne Bedingungen gäbe t_and([]) ein leeres „erfüllt“ (bei Ausschluss: „ausgeschlossen“)
        return CriterionResult(crit, TV.UNKNOWN, "not_formalizable")
    ev.criterion = crit
    conds = [ev.condition(c) for c in crit["conditions"]]
    vals = [r.value for r in conds]
    core = t_and(vals) if crit["logic"] == "all" else t_or(vals)
    value = core
    if crit["formalizability"] == "partial":
        value = t_and([core, TV.UNKNOWN]) if crit.get("remainder_logic") == "and" else t_or([core, TV.UNKNOWN])
    met = value if crit["type"] == "inclusion" else t_not(value)
    cause = None
    if (met is TV.FALSE and ev.downgrade_unreviewed and crit.get("review_status", "unreviewed") == "unreviewed"
            and crit["category"] in DOWNGRADE_CATEGORIES):
        return CriterionResult(crit, TV.UNKNOWN, "unreviewed", conds, core)
    if met is TV.UNKNOWN:
        cause = "missing_info" if core is TV.UNKNOWN and any(r.missing for r in conds) else "not_formalizable"
    return CriterionResult(crit, met, cause, conds, core)


def match_trial(profile: dict, trial: dict, rule_set: dict, ref_date: dt.date, downgrade_unreviewed: bool = True) -> TrialMatch:
    ev = Evaluator(profile, ref_date, downgrade_unreviewed=downgrade_unreviewed)
    results = [evaluate_criterion(ev, c) for c in rule_set["criteria"]]
    common = [r for r in results if not r.criterion.get("cohorts")]
    # Kohortenkatalog: jede Kohorte = gemeinsame Kriterien + ihre eigenen (auch Kohorten ohne eigene Kriterien)
    cohorts: dict[str | None, list[CriterionResult]] = {k["id"]: [] for k in rule_set.get("cohorts", [])}
    for r in results:
        for k in r.criterion.get("cohorts", []):
            cohorts.setdefault(k, []).append(r)

    chosen_cohort = None
    selected = common
    if cohorts:
        def badness(rs: list[CriterionResult]) -> tuple[int, int, int]:
            # Zuerst zählt, ob die Diagnose-Regel der Kohorte im Kern verneint ist. Sonst gewinnt eine Kohorte mit
            # falscher Grunderkrankung, nur weil ihr ungeprüftes „nein“ zu „offen“ herabgestuft wurde.
            refuted = sum(1 for r in rs if r.criterion["type"] == "inclusion"
                          and r.criterion["category"] == "primary_diagnosis" and r.core is TV.FALSE)
            return (refuted, sum(r.met is TV.FALSE for r in rs), sum(r.met is TV.UNKNOWN for r in rs))

        def defines_disease(rs: list[CriterionResult]) -> bool:
            return any(r.criterion["type"] == "inclusion" and r.criterion["category"] == "primary_diagnosis" for r in rs)

        candidates: dict[str | None, list[CriterionResult]] = cohorts
        if not defines_disease(common):
            # Legen nur die Kohorten die Grunderkrankung fest, zählen auch nur solche Kohorten. Sonst gewinnt eine
            # „Kohorte“, die bloß eine Altersgrenze ändert (z. B. „All cohorts except 2f“), und die Studie wirkt passend.
            candidates = {k: v for k, v in cohorts.items() if defines_disease(v)} or cohorts
        elif len(cohorts) == 1:
            # Nur eine benannte Teilkohorte („nur Stage 1: messbare Erkrankung“): Patienten können auch zum
            # nicht benannten Rest gehören – dann gelten nur die gemeinsamen Kriterien.
            candidates = {**cohorts, None: []}
        # bei Gleichstand: Reihenfolge des Katalogs (deterministisch, auch in der Swift-Engine)
        chosen_cohort, cohort_results = min(candidates.items(), key=lambda kv: badness(kv[1]))
        selected = common + cohort_results

    diag = [r for r in selected if r.criterion["type"] == "inclusion" and r.criterion["category"] == "primary_diagnosis"]
    t_areas, p_areas = trial_areas(trial), profile_areas(profile)
    relevance_note = None
    if t_areas and p_areas and not (t_areas & p_areas):
        status = "area_mismatch"
        relevance_note = f"Krankheitsbereich der Studie ({', '.join(sorted(t_areas))}) passt nicht zu Ihren Diagnosen"
    elif any(r.met is TV.FALSE or r.core is TV.FALSE for r in diag):
        # Kern der Diagnose-Regel verneint (auch wenn ein nicht prüfbarer Rest „offen“ wäre). Die App zeigt
        # solche Studien sichtbar an („wahrscheinlich nicht passend“), weil LLM-Diagnoseregeln fehlerträchtig sind.
        status = "diagnosis_mismatch"
        relevance_note = "Grunderkrankung passt nicht"
    elif any(r.met is TV.FALSE for r in selected):
        status = "not_eligible"
    elif not selected:
        # leere Regelliste (oder leere Kohorte ohne gemeinsame Kriterien): all([]) wäre „passend“
        status = "possibly_eligible"
        relevance_note = NO_CRITERIA_NOTE
    elif all(r.met is TV.TRUE for r in selected):
        status = "eligible"
    else:
        status = "possibly_eligible"

    nearest = None
    home = profile.get("home")
    sites = [s for s in trial.get("sites_de", []) if s.get("status") == "RECRUITING" and s.get("lat") is not None]
    if home and sites:
        s = min(sites, key=lambda s: haversine_km(home["lat"], home["lon"], s["lat"], s["lon"]))
        nearest = {"facility": s["facility"], "city": s["city"],
                   "km": round(haversine_km(home["lat"], home["lon"], s["lat"], s["lon"]))}
    return TrialMatch(trial["nct_id"], trial["title"], status, chosen_cohort, selected, nearest, relevance_note)


STATUS_ORDER = {s: i for i, s in enumerate(STATUSES)}


def rank(matches: list[TrialMatch]) -> list[TrialMatch]:
    return sorted(
        matches,
        key=lambda m: (
            STATUS_ORDER[m.status],
            not m.diagnosis_confirmed,  # erst Studien, deren Diagnose-Regel das Profil positiv trifft
            -(m.count(TV.TRUE) / max(1, len(m.results))),
            m.nearest_site["km"] if m.nearest_site else 1e9,
        ),
    )
