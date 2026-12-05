# Zweckbestimmung – Studienfinder (Entwurf zur Freigabe durch den Rechtsträger)

Dokumentversion 0.1 · Stand 05.12.2026 · gilt für App-Version 1.x und die Datenaufbereitung

## 1. Zweck

Studienfinder ist ein **Informations- und Vermittlungsdienst zu öffentlich registrierten klinischen Studien**. Die Software stellt Registerangaben zu rekrutierenden Studien mit Zentren in Deutschland bereit und ordnet sie anhand von Angaben vor, die Nutzerinnen und Nutzer selbst eingeben, damit diese leichter mit Studienzentren und ihrer behandelnden Ärztin bzw. ihrem behandelnden Arzt über eine mögliche Teilnahme sprechen können.

## 2. Was die Software nicht tut

- Sie stellt **keine Diagnose**, gibt **keine Behandlungsempfehlung**, überwacht keine Körperfunktionen und trifft keine Vorhersage über Krankheitsverlauf, Nutzen oder Risiken einer Behandlung.
- Sie trifft **keine Aussage über die Eignung** einer Person für eine Studie. Die Einordnung („möglicherweise passend“, „wahrscheinlich nicht passend“, „anderer Krankheitsbereich“) gibt nur wieder, wie die selbst eingegebenen Angaben zu den veröffentlichten Kriterien stehen; die Prüfung der Eignung erfolgt ausschließlich durch das Studienzentrum.
- Sie verarbeitet **keine Daten aus Medizinprodukten**, Patientenakten oder Laborsystemen automatisch; alle Angaben stammen von der Nutzerin bzw. dem Nutzer.
- Sie richtet sich nicht an Fachpersonal zur Entscheidungsunterstützung.

## 3. Nutzergruppe und Umgebung

Erwachsene Patientinnen und Patienten sowie Angehörige in Deutschland; private Nutzung auf dem eigenen iPhone. Keine Nutzung in Einrichtungen des Gesundheitswesens als Arbeitsmittel vorgesehen.

## 4. Funktionsweise (für die Abgrenzung relevant)

1. Datenquelle: öffentliche Registereinträge von ClinicalTrials.gov.
2. Aufbereitung: Die Freitext-Kriterien werden einmalig je Studie mit Unterstützung eines KI-Sprachmodells in maschinenlesbare Regeln übersetzt (keine personenbezogenen Daten). Unsichere oder nicht formalisierbare Kriterien werden als „offen“ gekennzeichnet.
3. Abgleich: Eine fest programmierte, deterministische Logik vergleicht die Regeln mit den Angaben auf dem Gerät. Ergebnis je Kriterium: erfüllt / nicht erfüllt / offen, jeweils mit Begründung und Originaltext.
4. Anzeige: Liste der Studien mit Zentren und Entfernung; Kontakt-Vorlage, die die Nutzerin bzw. der Nutzer selbst versendet.

## 5. Gestaltungsregeln, die aus der Zweckbestimmung folgen

- Formulierungsleitfaden (`docs/ios-app-spec.md`, Abschnitt 1) für App, Store-Texte, Website und KI-Zusammenfassungen: keine Eignungs-, Wirksamkeits- oder Empfehlungsaussagen, keine Werbesprache (HWG).
- Sichtbare Hinweise auf jeder Ergebnisseite: Datenstand, KI-Aufbereitung, „Die Eignung prüft nur das Studienzentrum“.
- Unsichere Negativ-Urteile zu Grunderkrankung und Vortherapie werden bis zur fachlichen Prüfung nur als „offen“ angezeigt.
- Studien werden nicht nach Nutzen sortiert; die Reihenfolge folgt Status, Anteil erfüllter Kriterien und Entfernung und wird in der App erklärt.
- Keine bezahlte Platzierung, keine Kooperation mit Sponsoren, die die Anzeige beeinflusst.

## 6. Einordnung (Begründung)

Software ist nach Art. 2 Nr. 1 MDR ein Medizinprodukt, wenn der Hersteller sie für einen medizinischen Zweck bestimmt (Diagnose, Verhütung, Überwachung, Vorhersage, Prognose, Behandlung oder Linderung von Krankheiten). Studienfinder dient der Information über und Vermittlung zu Studien; die Leistung liegt im Suchen, Ordnen und Erklären öffentlicher Registerdaten. Nach MDCG 2019-11 sind Software, die lediglich Informationen bereitstellt, sucht oder vergleicht, ohne für den einzelnen Patienten eine medizinische Entscheidung zu treffen oder zu unterstützen, typischerweise kein Medizinprodukt. Restrisiko: Die Einordnung je Person könnte als Unterstützung einer Entscheidung über den Zugang zu einer Behandlung gewertet werden. Deshalb wird eine **Statusentscheidung des BfArM nach § 6 Abs. 2 MPDG** beantragt (`docs/regulatorik/bfarm-statusanfrage-entwurf.md`).

## 7. Freigabe

Freigegeben durch: [Name, Funktion, Rechtsträger] · Datum: [ ] · Nächste Überprüfung: bei jeder funktionalen Änderung, spätestens jährlich.
