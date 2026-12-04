"""Kontrollierte Vokabulare, die Backend (LLM-Schema) und Gerät (Matching) teilen.

Idee: Das LLM schreibt nicht beliebige Begriffe, sondern wählt aus festen Schlüsseln
(z. B. ``analyte: "hemoglobin"``). Der LOINC-/ATC-Code ist zusätzlich hinterlegt, damit
Profile aus FHIR-Quellen (Laborbefund, ePA) automatisch zugeordnet werden können.
Die Einheitenumrechnung erfolgt auf dem Gerät in eine kanonische Einheit je Analyt.

Hinweis: Die LOINC-Codes sind die gängigsten Codes je Analyt. Vor dem Produktivbetrieb
werden sie gegen die offizielle LOINC-Tabelle geprüft und um Alternativcodes ergänzt
(z. B. Hämoglobin 718-7 / 20509-6 / 30313-1).
"""

from __future__ import annotations

from collections.abc import Callable
from dataclasses import dataclass, field


@dataclass(frozen=True)
class Analyte:
    key: str
    label_de: str
    unit: str  # kanonische UCUM-Einheit
    loinc: tuple[str, ...] = ()
    # Umrechnung *in* die kanonische Einheit: Einheit -> Faktor oder Funktion
    conversions: dict[str, float | Callable[[float], float]] = field(default_factory=dict)


_COUNT = {"10*9/L": 1.0, "10*3/uL": 1.0, "/nL": 1.0, "/uL": 0.001, "/mm3": 0.001, "10*6/L": 0.001}

ANALYTES: dict[str, Analyte] = {a.key: a for a in [
    Analyte("hemoglobin", "Hämoglobin", "g/dL", ("718-7", "20509-6", "30313-1"), {"g/L": 0.1, "mmol/L": 1.611}),
    Analyte("platelets", "Thrombozyten", "10*9/L", ("777-3", "26515-7"), _COUNT),
    Analyte("anc", "Neutrophile (absolut)", "10*9/L", ("751-8", "26499-4"), _COUNT),
    Analyte("wbc", "Leukozyten", "10*9/L", ("6690-2", "26464-8"), _COUNT),
    Analyte("lymphocytes_abs", "Lymphozyten (absolut)", "10*9/L", ("731-0", "26474-7"), _COUNT),
    Analyte("creatinine", "Kreatinin", "mg/dL", ("2160-0", "38483-4"), {"umol/L": 1 / 88.42}),
    Analyte("creatinine_clearance", "Kreatinin-Clearance", "mL/min", ("2164-2",), {}),
    Analyte("egfr", "eGFR", "mL/min/{1.73_m2}", ("62238-1", "98979-8", "33914-3"), {"mL/min": 1.0}),
    Analyte("bilirubin_total", "Bilirubin gesamt", "mg/dL", ("1975-2", "42719-5"), {"umol/L": 1 / 17.1}),
    Analyte("ast", "AST (GOT)", "U/L", ("1920-8",), {"ukat/L": 60.0}),
    Analyte("alt", "ALT (GPT)", "U/L", ("1742-6",), {"ukat/L": 60.0}),
    Analyte("alkaline_phosphatase", "Alkalische Phosphatase", "U/L", ("6768-6",), {"ukat/L": 60.0}),
    Analyte("albumin", "Albumin", "g/dL", ("1751-7", "61151-7"), {"g/L": 0.1}),
    Analyte("inr", "INR", "{INR}", ("6301-6", "34714-6"), {"1": 1.0}),
    Analyte("aptt", "aPTT", "s", ("3173-2", "14979-9"), {}),
    Analyte("hba1c", "HbA1c", "%", ("4548-4", "17856-6"), {"mmol/mol": lambda v: v * 0.09148 + 2.152}),
    Analyte("glucose_fasting", "Nüchternglukose", "mg/dL", ("1558-6",), {"mmol/L": 18.016}),
    Analyte("potassium", "Kalium", "mmol/L", ("2823-3", "6298-4"), {"meq/L": 1.0}),
    Analyte("sodium", "Natrium", "mmol/L", ("2951-2", "2947-0"), {"meq/L": 1.0}),
    Analyte("calcium", "Calcium", "mg/dL", ("17861-6", "49765-1"), {"mmol/L": 4.008}),
    Analyte("magnesium", "Magnesium", "mmol/L", ("19123-9", "2601-3"), {"mg/dL": 0.4114}),
    Analyte("tsh", "TSH", "m[IU]/L", ("3016-3", "11580-8"), {"u[IU]/mL": 1.0}),
    Analyte("ldh", "LDH", "U/L", ("2532-0", "14804-9"), {}),
    Analyte("lipase", "Lipase", "U/L", ("3040-3",), {}),
    Analyte("psa", "PSA", "ng/mL", ("2857-1",), {"ug/L": 1.0}),
    Analyte("testosterone", "Testosteron", "ng/dL", ("2986-8",), {"nmol/L": 28.84, "ng/mL": 100.0}),
    Analyte("ldl_cholesterol", "LDL-Cholesterin", "mg/dL", ("13457-7", "2089-1", "18262-6"), {"mmol/L": 38.67}),
    Analyte("triglycerides", "Triglyzeride", "mg/dL", ("2571-8",), {"mmol/L": 88.57}),
    Analyte("nt_probnp", "NT-proBNP", "pg/mL", ("33762-6",), {"ng/L": 1.0}),
    Analyte("crp", "CRP", "mg/L", ("1988-5", "30522-7"), {"mg/dL": 10.0}),
    Analyte("uacr", "Albumin/Kreatinin-Quotient (Urin)", "mg/g", ("9318-7", "14959-1"), {"mg/mmol": 8.84}),
    Analyte("cd4_count", "CD4-Zellen", "/uL", ("24467-3",), {"10*9/L": 1000.0}),
    Analyte("hiv_viral_load", "HIV-Viruslast", "{copies}/mL", ("20447-9",), {}),
    Analyte("hbv_dna", "HBV-DNA", "[IU]/mL", ("42595-9",), {}),
    Analyte("m_protein_serum", "M-Protein (Serum)", "g/dL", ("33358-3",), {"g/L": 0.1}),
    Analyte("lvef", "Linksventrikuläre Ejektionsfraktion", "%", ("10230-1", "18043-0"), {}),
    Analyte("qtc", "QTc-Zeit", "ms", ("8636-3", "8634-8"), {}),
    Analyte("bmi", "BMI", "kg/m2", ("39156-5",), {}),
    Analyte("body_weight", "Körpergewicht", "kg", ("29463-7",), {"g": 0.001, "[lb_av]": 0.4536}),
    Analyte("systolic_bp", "Blutdruck systolisch", "mm[Hg]", ("8480-6",), {}),
    Analyte("diastolic_bp", "Blutdruck diastolisch", "mm[Hg]", ("8462-4",), {}),
    Analyte("heart_rate", "Herzfrequenz", "/min", ("8867-4",), {}),
    Analyte("oxygen_saturation", "Sauerstoffsättigung", "%", ("59408-5", "2708-6"), {}),
    Analyte("fev1_percent_predicted", "FEV1 (% Soll)", "%", ("20150-9",), {}),
    Analyte("vital_capacity_percent_predicted", "Vitalkapazität (% Soll, FVC/SVC)", "%", ("19876-2",), {}),
]}

ANALYTE_KEYS = sorted(ANALYTES) + ["other"]

# Schreibvarianten → UCUM
UNIT_ALIASES = {
    "g/dl": "g/dL", "mg/dl": "mg/dL", "µmol/l": "umol/L", "umol/l": "umol/L", "μmol/l": "umol/L",
    "mmol/l": "mmol/L", "g/l": "g/L", "mg/l": "mg/L", "u/l": "U/L", "iu/l": "U/L", "x10^9/l": "10*9/L",
    "10^9/l": "10*9/L", "x 10^9/l": "10*9/L", "gpt/l": "10*9/L", "/µl": "/uL", "/ul": "/uL", "/mm³": "/mm3",
    "cells/mm3": "/mm3", "cells/ul": "/uL", "10^3/ul": "10*3/uL", "x10^3/ul": "10*3/uL", "/nl": "/nL",
    "ml/min/1.73m2": "mL/min/{1.73_m2}", "ml/min/1.73 m2": "mL/min/{1.73_m2}", "ml/min/1.73m²": "mL/min/{1.73_m2}",
    "ml/min": "mL/min", "msec": "ms", "kg/m²": "kg/m2", "mmhg": "mm[Hg]", "ng/ml": "ng/mL", "pg/ml": "pg/mL",
    "ng/l": "ng/L", "mmol/mol": "mmol/mol", "%": "%", "percent": "%", "sec": "s", "seconds": "s",
}


def normalize_unit(unit: str | None) -> str | None:
    if unit is None:
        return None
    u = unit.strip()
    return UNIT_ALIASES.get(u.lower(), u)


def to_canonical(analyte_key: str, value: float, unit: str | None) -> float | None:
    """Rechnet einen Wert in die kanonische Einheit des Analyten um. ``None`` = nicht umrechenbar."""
    analyte = ANALYTES.get(analyte_key)
    unit = normalize_unit(unit)
    if analyte is None:
        return value
    if unit is None or unit == analyte.unit or normalize_unit(analyte.unit) == unit:
        return value
    conv = analyte.conversions.get(unit)
    if conv is None:
        return None
    return conv(value) if callable(conv) else value * conv


LOINC_TO_ANALYTE = {code: a.key for a in ANALYTES.values() for code in a.loinc}


def loinc_check_digit_ok(code: str) -> bool:
    """Prüft die Mod-10-Prüfziffer eines LOINC-Codes (fängt erfundene Codes teilweise ab)."""
    if not code or "-" not in code:
        return False
    body, _, check = code.partition("-")
    if not body.isdigit() or not check.isdigit() or len(check) != 1:
        return False
    digits = [int(d) for d in body]
    # Luhn-Variante: von rechts jede zweite Stelle (beginnend mit der letzten) verdoppeln
    total = 0
    for i, d in enumerate(reversed(digits)):
        if i % 2 == 0:
            d *= 2
            if d > 9:
                d -= 9
        total += d
    return (10 - total % 10) % 10 == int(check)


# --------------------------------------------------------------------------- Leistungsstatus

# ECOG ↔ Karnofsky (gängige Umrechnungstabelle): ECOG-Stufe -> KPS-Intervall
ECOG_TO_KPS = {0: (90, 100), 1: (70, 80), 2: (50, 60), 3: (30, 40), 4: (10, 20), 5: (0, 0)}


def kps_to_ecog(kps: float) -> int:
    for ecog, (lo, hi) in ECOG_TO_KPS.items():
        if lo <= kps <= hi:
            return ecog
    return 0 if kps > 100 else 4


# --------------------------------------------------------------------------- Therapien

THERAPY_CLASSES = [
    "systemic_anticancer_therapy", "chemotherapy", "immunotherapy", "immune_checkpoint_inhibitor",
    "pd1_pdl1_inhibitor", "ctla4_inhibitor",
    "targeted_therapy", "tyrosine_kinase_inhibitor", "egfr_tki", "alk_tki", "her2_tki",
    "her2_targeted", "anti_her2_antibody", "cdk46_inhibitor", "parp_inhibitor",
    "endocrine_therapy", "aromatase_inhibitor", "antiestrogen",
    "antibody_drug_conjugate", "cell_therapy", "bispecific_antibody",
    "radiotherapy", "surgery", "stem_cell_transplant", "autologous_stem_cell_transplant",
    "allogeneic_stem_cell_transplant", "investigational_agent", "systemic_corticosteroids", "immunosuppressants",
    "anticoagulants", "gene_therapy", "specific_substance", "drug_class_other", "other",
]

# Kind → Eltern (Hierarchie für das Matching: „keine vorherige Immuntherapie“ trifft auch Checkpoint-Inhibitoren).
# Mehrfach-Eltern erlaubt (HER2-TKI ist TKI und HER2-gerichtet).
THERAPY_PARENTS: dict[str, tuple[str, ...]] = {
    "chemotherapy": ("systemic_anticancer_therapy",),
    "immunotherapy": ("systemic_anticancer_therapy",),
    "immune_checkpoint_inhibitor": ("immunotherapy",),
    "pd1_pdl1_inhibitor": ("immune_checkpoint_inhibitor",),
    "ctla4_inhibitor": ("immune_checkpoint_inhibitor",),
    "cell_therapy": ("immunotherapy",),
    "bispecific_antibody": ("immunotherapy",),
    "targeted_therapy": ("systemic_anticancer_therapy",),
    "tyrosine_kinase_inhibitor": ("targeted_therapy",),
    "egfr_tki": ("tyrosine_kinase_inhibitor",),
    "alk_tki": ("tyrosine_kinase_inhibitor",),
    "her2_tki": ("tyrosine_kinase_inhibitor", "her2_targeted"),
    "her2_targeted": ("targeted_therapy",),
    "anti_her2_antibody": ("her2_targeted",),
    "cdk46_inhibitor": ("targeted_therapy",),
    "parp_inhibitor": ("targeted_therapy",),
    "endocrine_therapy": ("systemic_anticancer_therapy",),
    "aromatase_inhibitor": ("endocrine_therapy",),
    "antiestrogen": ("endocrine_therapy",),
    "antibody_drug_conjugate": ("systemic_anticancer_therapy",),
    "autologous_stem_cell_transplant": ("stem_cell_transplant",),
    "allogeneic_stem_cell_transplant": ("stem_cell_transplant",),
}

# Klassen, die eng genug sind, dass „z. B. Wirkstoff X“ (substances_scope = examples) jeden Wirkstoff der
# Klasse meint. Bei groben Klassen (targeted_therapy, chemotherapy) bleibt ein Klassentreffer „unbekannt“.
FINE_THERAPY_CLASSES = {
    "pd1_pdl1_inhibitor", "ctla4_inhibitor", "tyrosine_kinase_inhibitor", "egfr_tki", "alk_tki", "her2_tki",
    "her2_targeted", "anti_her2_antibody", "cdk46_inhibitor", "parp_inhibitor", "aromatase_inhibitor",
    "antiestrogen",
}

# ATC-Präfix → Therapieklassen (amtliche ATC-GM ab 2024: L01E/L01F). Ein Code bekommt die Klassen ALLER
# passenden Präfixe; die Eltern ergänzt therapy_class_closure.
ATC_CLASS_PREFIXES: list[tuple[str, tuple[str, ...]]] = [
    ("L01FF", ("pd1_pdl1_inhibitor",)), ("L01FX04", ("ctla4_inhibitor",)),  # Ipilimumab
    ("L01FD", ("anti_her2_antibody",)), ("L01FD03", ("antibody_drug_conjugate",)), ("L01FD04", ("antibody_drug_conjugate",)),
    ("L01FE", ("targeted_therapy",)), ("L01FG", ("targeted_therapy",)),
    ("L01EA", ("tyrosine_kinase_inhibitor",)), ("L01EB", ("egfr_tki",)), ("L01ED", ("alk_tki",)),
    ("L01EH", ("her2_tki",)), ("L01EJ", ("tyrosine_kinase_inhibitor",)), ("L01EK", ("tyrosine_kinase_inhibitor",)),
    ("L01EL", ("tyrosine_kinase_inhibitor",)), ("L01EN", ("tyrosine_kinase_inhibitor",)),
    ("L01EX", ("tyrosine_kinase_inhibitor",)), ("L01EF", ("cdk46_inhibitor",)),
    ("L01E", ("targeted_therapy",)), ("L01XK", ("parp_inhibitor",)), ("L01XX", ("targeted_therapy",)),
    ("L01A", ("chemotherapy",)), ("L01B", ("chemotherapy",)), ("L01C", ("chemotherapy",)), ("L01D", ("chemotherapy",)),
    ("L01XA", ("chemotherapy",)),
    ("L01XL", ("cell_therapy",)),
    ("L01", ("systemic_anticancer_therapy",)),
    ("L02BG", ("aromatase_inhibitor",)), ("L02BA", ("antiestrogen",)),
    ("L02", ("endocrine_therapy",)),
    ("H02", ("systemic_corticosteroids",)),
    ("L04", ("immunosuppressants",)),
    ("B01AA", ("anticoagulants",)), ("B01AB", ("anticoagulants",)), ("B01AE", ("anticoagulants",)), ("B01AF", ("anticoagulants",)),
]


def therapy_class_closure(classes: set[str]) -> set[str]:
    out: set[str] = set()
    stack = list(classes)
    while stack:
        c = stack.pop()
        if c in out:
            continue
        out.add(c)
        stack.extend(THERAPY_PARENTS.get(c, ()))
    return out


def classes_from_atc(atc_codes: list[str]) -> set[str]:
    out: set[str] = set()
    for code in atc_codes:
        for prefix, classes in ATC_CLASS_PREFIXES:
            if code.upper().startswith(prefix):
                out.update(classes)
    return therapy_class_closure(out)


# --------------------------------------------------------------------------- Histologie
#
# Eigene Kategorien statt ICD-O-3-Texten (deren Weitergabe in einer Patienten-App ist laut BfArM-
# Bedingungen nicht eindeutig gedeckt). Die Pipeline darf ICD-O-3 intern nutzen und bildet darauf ab.

HISTOLOGY_TYPES = [
    "adenocarcinoma", "squamous_cell_carcinoma", "adenosquamous_carcinoma", "large_cell_carcinoma",
    "non_small_cell_carcinoma_nos", "small_cell_carcinoma", "large_cell_neuroendocrine_carcinoma",
    "neuroendocrine_carcinoma", "neuroendocrine_tumor", "mixed_neuroendocrine_non_neuroendocrine",
    "sarcomatoid_carcinoma", "ductal_carcinoma", "lobular_carcinoma", "melanoma", "other",
]
# Gruppen, die Kriterien verwenden dürfen; Werte = sicher enthaltene Typen
HISTOLOGY_GROUPS = {
    "non_squamous": {"adenocarcinoma", "large_cell_carcinoma"},
    "neuroendocrine": {"small_cell_carcinoma", "large_cell_neuroendocrine_carcinoma", "neuroendocrine_carcinoma",
                       "neuroendocrine_tumor", "mixed_neuroendocrine_non_neuroendocrine"},
    "non_small_cell": {"adenocarcinoma", "squamous_cell_carcinoma", "adenosquamous_carcinoma", "large_cell_carcinoma",
                       "non_small_cell_carcinoma_nos", "large_cell_neuroendocrine_carcinoma", "sarcomatoid_carcinoma"},
}
# Typen, bei denen die Zugehörigkeit zu einer Gruppe offen ist (→ „unbekannt“ statt „nein“)
HISTOLOGY_AMBIGUOUS = {
    "non_squamous": {"adenosquamous_carcinoma", "non_small_cell_carcinoma_nos", "sarcomatoid_carcinoma",
                     "large_cell_neuroendocrine_carcinoma"},
    "non_small_cell": {"mixed_neuroendocrine_non_neuroendocrine"},
}
HISTOLOGY_VALUES = HISTOLOGY_TYPES + sorted(HISTOLOGY_GROUPS)

# ICD-O-3-Morphologie (nur Pipeline-intern) → eigene Kategorie
ICDO3_TO_HISTOLOGY = {
    "8140/3": "adenocarcinoma", "8070/3": "squamous_cell_carcinoma", "8071/3": "squamous_cell_carcinoma",
    "8072/3": "squamous_cell_carcinoma", "8560/3": "adenosquamous_carcinoma", "8012/3": "large_cell_carcinoma",
    "8046/3": "non_small_cell_carcinoma_nos", "8041/3": "small_cell_carcinoma",
    "8013/3": "large_cell_neuroendocrine_carcinoma", "8246/3": "neuroendocrine_carcinoma",
    "8240/3": "neuroendocrine_tumor", "8150/3": "neuroendocrine_tumor", "8244/3": "mixed_neuroendocrine_non_neuroendocrine",
    "8033/3": "sarcomatoid_carcinoma", "8500/3": "ductal_carcinoma", "8520/3": "lobular_carcinoma",
    "8720/3": "melanoma",
}

HISTOLOGY_DE = {
    "adenocarcinoma": "Adenokarzinom", "squamous_cell_carcinoma": "Plattenepithelkarzinom",
    "adenosquamous_carcinoma": "adenosquamöses Karzinom", "large_cell_carcinoma": "großzelliges Karzinom",
    "non_small_cell_carcinoma_nos": "nicht-kleinzelliges Karzinom, nicht näher bezeichnet",
    "small_cell_carcinoma": "kleinzelliges Karzinom", "large_cell_neuroendocrine_carcinoma": "großzelliges neuroendokrines Karzinom",
    "neuroendocrine_carcinoma": "neuroendokrines Karzinom", "neuroendocrine_tumor": "neuroendokriner Tumor",
    "mixed_neuroendocrine_non_neuroendocrine": "gemischter neuroendokriner/nicht-neuroendokriner Tumor",
    "sarcomatoid_carcinoma": "sarkomatoides Karzinom", "ductal_carcinoma": "duktales Karzinom (NST)",
    "lobular_carcinoma": "lobuläres Karzinom", "melanoma": "Melanom", "other": "andere Gewebeart",
    "non_squamous": "nicht-plattenepithelial", "neuroendocrine": "neuroendokrin", "non_small_cell": "nicht-kleinzellig",
}


# --------------------------------------------------------------------------- Biomarker

BIOMARKER_ALIASES = {
    # Protein-/Rezeptorstatus (IHC/ISH) – bewusst getrennt von den Genen (ESR1, ERBB2, CD274)
    "HER2": "HER2", "HER-2": "HER2", "HER2/NEU": "HER2", "PD-L1": "PD-L1", "PDL1": "PD-L1",
    "ER": "ER", "ESTROGEN RECEPTOR": "ER", "OESTROGEN RECEPTOR": "ER", "PR": "PR", "PGR": "PR",
    "PROGESTERONE RECEPTOR": "PR", "HR": "HR", "HORMONE RECEPTOR": "HR",
    "MSI": "MSI", "MSI-H": "MSI", "DMMR": "MMR", "MMR": "MMR", "TMB": "TMB",
    # Gene (HGNC)
    "ESR1": "ESR1", "ERBB2": "ERBB2", "CD274": "CD274", "C-MET": "MET", "MET": "MET", "KRAS": "KRAS",
    "EGFR": "EGFR", "ALK": "ALK", "ROS1": "ROS1", "RET": "RET", "BRAF": "BRAF", "NTRK": "NTRK",
    "BRCA": "BRCA", "BRCA1": "BRCA1", "BRCA2": "BRCA2", "PIK3CA": "PIK3CA", "FLT3": "FLT3",
    "IDH1": "IDH1", "IDH2": "IDH2", "NPM1": "NPM1", "SOD1": "SOD1", "C9ORF72": "C9ORF72", "FUS": "FUS",
    "TTR": "TTR",
}


def normalize_marker(marker: str) -> str:
    m = marker.strip().upper()
    return BIOMARKER_ALIASES.get(m, m)


# Kompatible Befunde: Kriterium verlangt X → welche Profilbefunde erfüllen das?
BIOMARKER_RESULT_SATISFIES = {
    "positive": {"positive", "mutated", "amplified", "fusion_rearrangement", "overexpressed", "high"},
    "mutated": {"mutated", "positive", "fusion_rearrangement"},
    "amplified": {"amplified"},
    "fusion_rearrangement": {"fusion_rearrangement"},
    "overexpressed": {"overexpressed", "positive", "amplified", "high"},
    "negative": {"negative", "wildtype", "low"},
    "wildtype": {"wildtype", "negative"},
    "low": {"low"},
    "high": {"high"},
    "deleted": {"deleted"},
}

# Befunde, die ein Kriterium *sicher* nicht erfüllen (sonst „unbekannt“)
BIOMARKER_RESULT_CONTRADICTS = {
    "positive": {"negative", "wildtype"},
    "mutated": {"wildtype", "negative"},
    "amplified": {"negative", "wildtype"},
    "fusion_rearrangement": {"negative", "wildtype"},
    "overexpressed": {"negative"},
    "negative": {"positive", "mutated", "amplified", "fusion_rearrangement", "overexpressed", "high"},
    "wildtype": {"mutated", "positive", "fusion_rearrangement", "amplified"},
    # "negative" ohne IHC-Score kann HER2-0 oder HER2-low sein → bewusst kein Widerspruch
    "low": {"positive", "amplified", "overexpressed", "high"},
    "high": {"low", "negative"},
    "deleted": {"wildtype"},
}
