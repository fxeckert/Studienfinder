/// Fiktives Testprofil (angelehnt an backend/fixtures/patients/P1-nsclc-egfr.json). Keine echten Patientendaten.
enum Fixtures {
    static let fictionalProfileJSON = #"""
    {
      "id": "P1-test",
      "fictional": true,
      "description_de": "FIKTIV. Frau A., 61 Jahre, metastasiertes Adenokarzinom der Lunge, EGFR Exon-19-Deletion.",
      "birth_date": "1965-06-14",
      "sex": "female",
      "home": {"city": "Köln", "lat": 50.9375, "lon": 6.9603},
      "completeness": {"conditions": true, "therapies": true},
      "conditions": [
        {
          "label": "Adenokarzinom der Lunge, Oberlappen",
          "primary": true,
          "codes": [{"system": "ICD-10-GM", "code": "C34.1", "display": "Bösartige Neubildung: Oberlappen (-Bronchus)"}],
          "clinical_status": "active",
          "verification": "confirmed",
          "onset_date": "2026-10-20",
          "stages": [{"system": "UICC_AJCC", "value": "IVA"}, {"system": "TNM_M", "value": "M1b"}],
          "disease_status": {"metastatic": true, "locally_advanced": false, "measurable_disease": true},
          "histology": "adenocarcinoma"
        },
        {
          "label": "Hirnmetastasen",
          "codes": [{"system": "ICD-10-GM", "code": "C79.3"}],
          "verification": "refuted"
        }
      ],
      "biomarkers": [
        {"marker": "EGFR", "result": "mutated", "variant": "exon 19 deletion"},
        {"marker": "PD-L1", "result": "positive", "value": 10, "unit": "%"}
      ],
      "observations": [
        {"analyte": "hemoglobin", "loinc": "718-7", "value": 12.4, "unit": "g/dL", "date": "2026-11-24", "ref_low": 12.0}
      ],
      "scores": [{"scale": "ECOG", "value": 1, "date": "2026-11-24"}],
      "therapies": [],
      "reproductive": {"pregnant": false, "breastfeeding": false, "childbearing_potential": false, "postmenopausal": true}
    }
    """#
}
