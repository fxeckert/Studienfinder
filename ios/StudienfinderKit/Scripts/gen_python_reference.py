"""Erzeugt Tests/StudienfinderCoreTests/PythonReference.swift: CPython-Referenzwerte für Randfälle der
Python-Semantik (Zahlenformate, re.split, Regex mit IGNORECASE, parse_date, lower/upper, stage_matches),
die die Konformitätsdateien nicht abdecken.

    cd backend && uv run python ../ios/StudienfinderKit/Scripts/gen_python_reference.py \
        > ../ios/StudienfinderKit/Tests/StudienfinderCoreTests/PythonReference.swift
"""
import json, re, sys
sys.path.insert(0, '.')
from studienfinder.matching import engine
from studienfinder import terminology as term

def sw(s):  # Swift string literal
    return json.dumps(s, ensure_ascii=False)

print("// Referenzwerte aus CPython für Randfälle, die die Konformitätsdateien nicht abdecken.")
print("// Erzeugt mit Scripts/gen_python_reference.py (backend/studienfinder, CPython); nicht von Hand ändern.")
print("// swiftlint:disable all")
print()

vals = [0, -0.0, 0.5, 1.5, 2.5, 3.5, -2.5, 0.125, 0.375, 2.675, 1/3, 2/3, 1e-5, 0.0001, 0.00012345678, 123456, 1234567, 999999.5,
        9999995, 1e16, 1.5e300, 5e-324, 12.4, 8.1*1.611, 0.5263157894736842, 100000, 1000000, 61.49999999, 61.5, 62.5, 0.005, 0.015, 0.025,
        1.005, 4.1, 245, 10000, 1e15, 123456789012, float('inf'), float('-inf'), 7.0, 1.25, 1.35, 33.333333, 2.5e-7, 99.995, 0.045]
print("// Generiert mit CPython", sys.version.split()[0], "– format(x, 'g'), format(x, '.0f'), format(x, '.2f')")
print("let pythonNumberFormats: [(Double, String, String, String)] = [")
for v in vals:
    lit = repr(v) if v == v and abs(v) != float('inf') else ('Double.infinity' if v > 0 else '-Double.infinity')
    if lit == '-0.0': lit = '-0.0'
    print(f"    ({lit}, {sw(format(v,'g'))}, {sw(format(v,'.0f'))}, {sw(format(v,'.2f'))}),")
print("]")

splits = ["exon 19 deletion or L858R", "a,b/c;d", "orx or xor", "OR or", "or", " or ", "ex19del or", "Exon 20 insertion, or other",
          "G12C/G12D;Q61", "fusionor fusion", "ör or", "a_or or_b", "x or1 or y", "", ",,", "BRAF V600E or V600K", "1or 2"]
PAT = re.compile(r"\bor\b|,|/|;")
print("let pythonVariantSplits: [(String, [String])] = [")
for s in splits:
    print(f"    ({sw(s)}, {sw(PAT.split(s))}),")
print("]")

labels = ["Surgery", "surgery", "  Prior surgery  ", "Major surgery", "any   radiotherapy", "Radiation therapy", "radiation  therapy",
          "Previous irradiation", "Recent operation", "surgical procedure", "Surgical Procedure\n", "priorsurgery", "prior",
          "ſurgery", "İrradiation", "Gastric bypass surgery", "Radiation", "RADIOTHERAPY", "any surgery or radiotherapy", "\tsurgery ",
          "", "recent  radiation therapy", "surgeryx"]
print("let pythonGenericProcedure: [(String, Bool)] = [")
for l in labels:
    print(f"    ({sw(l)}, {'true' if engine._generic_procedure(l) else 'false'}),")
print("]")

dates = ['20261128--','2026-W48-1','2026-W53-1','2020-W53-7','2026-11-28x','2026-11-2','2026-1-01',' 2026-11-28','2026-11-28 ',
         '2026-11-28T10:00','2026_1','2_026','+2026','-2026',' 2026 ','٢٠٢٦','2026-٠١','0000-01-01','2026-13-01','2026-W00-1','10000',
         '2026-11-28-','2026-11-28-01','20261-1-28','2026-11-ä','a-b-c','2026--28','2026-W48-','2024-02-29','2023-02-29','2026-2',
         '2026-00','9999-12-31','0001-01-01','2026-1_1','2026 - 11','1_000', '2026W48-1-x', '2026-W481']
print("let pythonParseDates: [(String, String?)] = [")
for d in dates:
    r = engine.parse_date(d)
    print(f"    ({sw(d)}, {sw(r.isoformat()) if r else 'nil'}),")
print("]")

lowers = ["ΑΣ", "ΑΣ Α", "Σ", "AΣB", "İstanbul", "STRASSE", "Straße", "ÀÉÎ", "ǅ", "ﬁ", "Ω", "K"]
print("let pythonCaseMapping: [(String, String, String)] = [")
for s in lowers:
    print(f"    ({sw(s)}, {sw(s.lower())}, {sw(s.upper())}),")
print("]")

stages = [("ⅠV", "IV"), ("I", "I²"), ("M1", "M1²"), ("IIIA", "iiia"), ("  iv ", "IVb"), ("ß", "SS"), ("T1", "T1c"), ("T1", "T10")]
print("let pythonStageMatches: [(String, String, Bool)] = [")
for a, b in stages:
    print(f"    ({sw(a)}, {sw(b)}, {'true' if engine.stage_matches(a, b) else 'false'}),")
print("]")
