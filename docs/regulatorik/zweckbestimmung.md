# Zweckbestimmung – Studienfinder (Entwurf zur Freigabe durch den Rechtsträger)

Dokumentversion 0.2 · Stand 06.12.2026 · gilt für App-Version 1.x und die Datenaufbereitung

> **Entwurf, nicht freigegeben.** Die Fassung 0.2 beschreibt den Stand nach dem UI-Umbau „Weg“ (`docs/ui-weg-bauplan.md`). Die Freigabe trifft der Rechtsträger (Abschnitt 7). Änderungen gegenüber 0.1 (05.12.2026): §4 Nr. 3 (KI-Kurztexte), Nr. 4 (Fragenfluss mit übernommenen Antworten), Nr. 7 (Merkliste, Fragen fürs Arztgespräch, Teilen und Drucken) neu; §5 Reihenfolge nach Entfernung (Entscheidung E1) und Leitplanken für die Gestaltung.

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
3. Zusätzliche Aufbereitung für die Anzeige (Kurztexte): Je Studie werden ein deutscher Kurztitel und ein Einzeiler mit Unterstützung eines KI-Sprachmodells erstellt.
   - Grundlage sind nur Registerangaben (Titel, offizieller Titel, Kurzbeschreibung, Erkrankungen, Interventionen); personenbezogene Daten fließen nicht ein.
   - Feste Regeln verbieten Anrede, Eignungs-, Wirksamkeits- und Werbeaussagen und werden vor der Veröffentlichung maschinell geprüft. Ein Text, dessen Registerquelle sich seit der Erstellung geändert hat, wird nicht veröffentlicht.
   - Vor einem Store-Release liest eine benannte Person alle Texte gegen das Register. Das ist keine fachlich-medizinische Prüfung.
   - Die App kennzeichnet die Texte als „Kurztext von KI erstellt“. Der Originaltext aus dem Register ist einen Tipp entfernt. In die Kontakt-Vorlage gehen die Kurztexte nicht ein.
   - Fehlt ein gültiger Kurztext, zeigt die App den Registertitel.
4. Eingabe: Die Nutzerin bzw. der Nutzer beantwortet Fragen einzeln (eine Frage je Bildschirm, „Weiß nicht“ gleichwertig, Unterbrechen jederzeit) oder füllt alle Angaben in einer Übersicht aus.
   - Folgt eine Antwort aus einer früheren Angabe, übernimmt die App sie sichtbar und nennt die Herleitung auf dem Bildschirm. Beispiel: Aus „Stadium IV“ folgt „metastasiert“ („Stadium IV heißt: Metastasen in anderen Körperteilen. Das wird übernommen.“). Andere übernommene Antworten sind mit dem Hinweis „aus Ihren Angaben übernommen“ vorausgewählt und werden erst mit „Weiter“ gespeichert.
   - Auch übernommene Antworten beruhen allein auf Angaben der Nutzerin bzw. des Nutzers. Alle Angaben bleiben auf dem Gerät.
5. Abgleich: Eine fest programmierte, deterministische Logik vergleicht die Regeln mit den Angaben auf dem Gerät. Ergebnis je Kriterium: erfüllt / nicht erfüllt / offen, jeweils mit Begründung und Originaltext.
6. Anzeige: Liste der Studien in drei Abschnitten mit Zentren und Entfernung; Kontakt-Vorlage, die die Nutzerin bzw. der Nutzer selbst versendet.
7. Merkliste und Arztgespräch:
   - Studien lassen sich auf eine Merkliste setzen. Aus den offenen Kriterien der gemerkten Studien stellt die App „Fragen fürs Arztgespräch“ zusammen, jeweils mit Originalkriterium, Status und Grund. Sie bewertet dabei nichts zusätzlich.
   - Die Liste lässt sich als Text teilen oder drucken. Der Standardtext enthält keine Profilwerte und keine Einordnung; persönliche Angaben kommen nur nach ausdrücklichem Einschalten hinzu. Versand und Druck löst die Nutzerin bzw. der Nutzer selbst über die Systemfunktionen aus.
   - Mit dem fiktiven Beispielprofil ist das Teilen gesperrt.

## 5. Gestaltungsregeln, die aus der Zweckbestimmung folgen

- Formulierungsleitfaden (`docs/ios-app-spec.md`, Abschnitt 1) für App, Store-Texte, Website und KI-Zusammenfassungen: keine Eignungs-, Wirksamkeits- oder Empfehlungsaussagen, keine Werbesprache (HWG).
- Sichtbare Hinweise auf jeder Ergebnisseite: Datenstand, KI-Aufbereitung, „Die Eignung prüft nur das Studienzentrum“.
- Unsichere Negativ-Urteile zu Grunderkrankung und Vortherapie werden bis zur fachlichen Prüfung nur als „offen“ angezeigt.
- Studien werden nicht nach Nutzen oder Erfolgsaussicht sortiert. Innerhalb jedes Abschnitts gilt die Entfernung zum nächsten rekrutierenden Zentrum (Luftlinie), ohne Wohnort alphabetisch. Die App erklärt das: „Die Reihenfolge ist keine Empfehlung.“ (Entscheidung E1, Variante A)
  - Eine Reihenfolge nach der Rangfolge des Abgleichs (alle automatisch ausgewerteten Kriterien erfüllt, dann übereinstimmende Grunderkrankung, Anteil erfüllter Kriterien, Entfernung) ist nicht vorgesehen.
  - Wird sie doch gewählt, muss dieser Abschnitt vor der Freigabe angepasst werden.
- Gestaltung nach `docs/ui-leitplanken.md`:
  - keine Scores, Prozente oder Ampelfarben bei Ergebnissen
  - Fortschritt nur für das Ausfüllen der Angaben, nie für Ergebnisse
  - keine Belohnung für Gesundheitsangaben
  - Beispielprofile sind auf jedem Bildschirm als fiktiv gekennzeichnet
- Keine bezahlte Platzierung, keine Kooperation mit Sponsoren, die die Anzeige beeinflusst.

## 6. Einordnung (Begründung)

Software ist nach Art. 2 Nr. 1 MDR ein Medizinprodukt, wenn der Hersteller sie für einen medizinischen Zweck bestimmt (Diagnose, Verhütung, Überwachung, Vorhersage, Prognose, Behandlung oder Linderung von Krankheiten). Studienfinder dient der Information über und Vermittlung zu Studien; die Leistung liegt im Suchen, Ordnen und Erklären öffentlicher Registerdaten. Nach MDCG 2019-11 sind Software, die lediglich Informationen bereitstellt, sucht oder vergleicht, ohne für den einzelnen Patienten eine medizinische Entscheidung zu treffen oder zu unterstützen, typischerweise kein Medizinprodukt. Restrisiko: Die Einordnung je Person könnte als Unterstützung einer Entscheidung über den Zugang zu einer Behandlung gewertet werden. Deshalb wird eine **Statusentscheidung des BfArM nach § 6 Abs. 2 MPDG** beantragt (`docs/regulatorik/bfarm-statusanfrage-entwurf.md`).

## 7. Freigabe

Freigegeben durch: [Name, Funktion, Rechtsträger] · Datum: [ ] · Nächste Überprüfung: bei jeder funktionalen Änderung, spätestens jährlich.

Fassung 0.2 ist ein Entwurf. Die Freigabe trifft der Rechtsträger. Bis dahin gilt keine Fassung als freigegeben.
