# Rubrik für die manuelle Prüfung der LLM-Strukturierung

Geprüft wird jedes Kriterium eines Prüfbogens (`review-sheets/NCT….md`) gegen den Originalwortlaut.
Maßstab ist die Spezifikation in `backend/studienfinder/structuring/prompt.py` (System-Prompt) und
`docs/architektur.md`, Abschnitt 4. Die wichtigsten Regeln:

- Ausschlusskriterien werden **nicht** invertiert; die Bedingungen beschreiben den Text („aktive
  Hirnmetastasen“ als Ausschluss ist die Bedingung *Hirnmetastasen, aktiv*, negated=false).
- `negated` nur, wenn der Text innerhalb des Kriteriums selbst verneint.
- `logic`: all = alle Bedingungen nötig, any = eine genügt.
- `formalizability`: full = Bedingungen erfassen die ganze Bedeutung; partial = prüfbarer Kern plus
  Rest; `remainder_logic` and = Kern notwendig, aber nicht hinreichend; or = Kern hinreichend, aber nicht
  notwendig; none = nichts aus strukturierten Daten prüfbar.
- Ein Code darf fehlen, ein falscher Code ist ein Fehler.
- Selbstauskunftsfrage: „Ja“ heißt bei Einschluss „erfüllt“, bei Ausschluss „Ausschluss greift“.
- `S1`/`S2` stammen deterministisch aus den Registerfeldern (nicht vom LLM) und werden nicht bewertet.

## Urteil pro Kriterium

| Urteil | Bedeutung |
|---|---|
| `correct` | Bedingungen, Logik und Formalisierungsgrad geben den Text richtig wieder. |
| `minor` | Ungenau, aber für plausible Patienten ändert sich das Ergebnis (erfüllt / nicht erfüllt / offen) nicht, oder es wird nur unnötig „offen“. |
| `major` | Für einen plausiblen Patienten kommt ein **falsches sicheres** Ergebnis heraus: fälschlich erfüllt oder fälschlich nicht erfüllt. |

Faustregel: Ein Fehler, der nur zu „offen“ statt „erfüllt“ führt, ist `minor` (kostet Treffer, schadet
nicht). Ein Fehler, der jemanden fälschlich ausschließt oder fälschlich als passend zeigt, ist `major`.

## Fehlertypen (mehrere möglich)

| Typ | Beispiel |
|---|---|
| `wrong_code` | C34 statt C50; falsche ORPHA-Nummer; ATC passt nicht zum Wirkstoff |
| `wrong_threshold_unit` | ≥ 1,5 statt ≤ 1,5; mg/dL statt g/dL; ULN-Faktor vertauscht |
| `wrong_negation_or_inversion` | Ausschluss invertiert; negated falsch gesetzt |
| `wrong_logic` | all statt any (oder umgekehrt) |
| `overclaimed_full` | als full markiert, obwohl ein Teil fehlt (z. B. „…requiring IV antibiotics“) |
| `wrong_remainder_logic` | and statt or bei „such as / including / or other“ |
| `underformalized` | als none/partial markiert, obwohl vollständig prüfbar |
| `missing_condition` | ein prüfbarer Teil des Texts fehlt in den Bedingungen |
| `hallucinated_condition` | Bedingung ohne Grundlage im Text |
| `wrong_kind_or_field` | Laborwert als score; PEG als Therapie statt Zustand; falsche Analyt-Wahl |
| `wrong_time_window` | Auswasch statt „innerhalb“, falsche Dauer/Bezug |
| `wrong_cohort` | Kohorte fehlt oder falsch zugeordnet |
| `bad_patient_question` | Frage falsch gepolt, unverständlich oder fehlt, obwohl Patient es beantworten kann |
| `bad_summary` | Zusammenfassung sinnentstellend |
| `split_error` | Spiegelstrich falsch zusammengelegt/geteilt; Original nicht wortgetreu |

Zusätzlich pro Studie: **vergessene Spiegelstriche** (Anforderung im Quelltext, für die es kein
Kriterium gibt; reine Altersangaben ausgenommen, die deckt S1 ab).

## Ausgabeformat

`manual-review/<batch>.json`:

```json
{
  "reviewer": "batch-a",
  "trials": [
    {
      "nct_id": "NCT…",
      "missed_bullets": ["…"],
      "criteria": [
        {"id": "I1", "verdict": "correct|minor|major", "error_types": [], "note": "kurz, deutsch"}
      ],
      "trial_comment": "kurz, deutsch"
    }
  ]
}
```
