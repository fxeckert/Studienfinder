# App Store Connect – Eingaben für Studienfinder (Entwurf)

Stand 05.12.2026. Alle Platzhalter in `[eckigen Klammern]` füllt der Rechtsträger aus. Texte sind an den Formulierungsleitfaden gebunden (`docs/ios-app-spec.md`, Abschnitt 1): keine Aussagen über Eignung, Wirkung oder Nutzen.

## 1. App-Informationen

| Feld | Wert |
|---|---|
| Name (≤ 30) | Studienfinder – Klinische Studien *(29 Zeichen; Markenrecherche DPMA/EUIPO vorher)* |
| Untertitel (≤ 30) | Studien in Deutschland finden *(29)* |
| Primäre Kategorie | Medizin |
| Sekundäre Kategorie | – (keine; „Gesundheit und Fitness“ würde nichts beitragen) |
| Primärsprache | Deutsch |
| Bundle-ID | `de.studienfinder.app` *(Platzhalter, an die Domain anpassen)* |
| SKU | `studienfinder-ios-1` |
| Preis | kostenlos, keine In-App-Käufe, keine Werbung |
| Verfügbarkeit | zunächst nur Deutschland (Studien mit deutschen Zentren, deutsche Oberfläche) |
| Copyright | © 2026 [Rechtsträger] |
| Inhalte Dritter | Ja: öffentliche Registerdaten von ClinicalTrials.gov (U.S. NLM), Nutzung nach deren Bedingungen, Quelle und Verarbeitung in der App offengelegt |
| Support-URL | https://[domain]/support |
| Marketing-URL | https://[domain] |
| Datenschutz-URL | https://[domain]/datenschutz |

## 2. Beschreibungstexte

**Werbetext (≤ 170, jederzeit änderbar):**
Finden Sie öffentlich registrierte klinische Studien mit Zentren in Deutschland – anhand Ihrer eigenen Angaben, die Ihr iPhone nie verlassen.

**Beschreibung (≤ 4000):**

Studienfinder hilft Ihnen, einen Überblick über rekrutierende klinische Studien mit Studienzentren in Deutschland zu bekommen.

So funktioniert es:
• Sie geben Ihre Diagnose, Befunde und bisherigen Behandlungen selbst ein – geführt für Lungenkrebs, Brustkrebs und ALS, für andere Erkrankungen über eine Diagnosenliste.
• Die App vergleicht Ihre Angaben mit den Ein- und Ausschlusskriterien der Studien und ordnet sie ein: „Möglicherweise passend“, „Wahrscheinlich nicht passend“ (mit Begründung) oder „Anderer Krankheitsbereich“.
• Zu jeder Studie sehen Sie, welche Kriterien nach Ihren Angaben erfüllt sind, welche nicht und welche offen bleiben – immer mit dem Originaltext aus dem Register.
• Sie sehen die rekrutierenden Zentren mit Entfernung zu Ihrem Wohnort und können eine Nachricht an das Studienteam vorbereiten. Was darin steht, bestimmen Sie.

Ihre Daten bleiben bei Ihnen:
• Kein Konto, keine Anmeldung, keine Werbung, kein Tracking.
• Ihr Profil wird verschlüsselt nur auf diesem iPhone gespeichert. Der Abgleich läuft vollständig auf dem Gerät.
• Die App lädt nur die öffentlichen Studiendaten herunter – ohne jede Angabe über Sie.

Wichtig zu wissen:
• Studienfinder ist ein Informationswerkzeug. Ob Sie an einer Studie teilnehmen können und ob das für Sie sinnvoll ist, entscheiden allein das Studienzentrum und Ihre Ärztin oder Ihr Arzt.
• Die Studiendaten stammen von ClinicalTrials.gov. Die Kriterien wurden mit Unterstützung künstlicher Intelligenz in prüfbare Regeln übersetzt. Diese Aufbereitung kann Fehler enthalten; die App zeigt deshalb immer den Originaltext und den Datenstand.
• Die App ersetzt keine ärztliche Beratung.

Zum Ausprobieren gibt es drei fiktive Beispielprofile.

**Schlüsselwörter (≤ 100, kommagetrennt, ohne Leerzeichen):**
`klinische Studie,Studie,Lungenkrebs,Brustkrebs,ALS,Onkologie,Krebs,Therapiestudie,Studienzentrum,Patient`
*(98 Zeichen; keine Markennamen Dritter, keine Wirkstoffnamen.)*

**Neuerungen (Version 1.0.0):** Erste Version.

## 3. Altersfreigabe (Fragebogen)

| Frage | Antwort |
|---|---|
| Medizinische oder behandlungsbezogene Informationen | **Häufig** |
| Alle übrigen Inhaltskategorien (Gewalt, Sexualität, Glücksspiel, Drogen …) | Keine |
| Uneingeschränkter Webzugang | Nein (nur Links zum Register in Safari) |
| Nutzergenerierte Inhalte / Kommunikation zwischen Nutzern | Nein |
| Werbung | Nein |
| Ergebnis | wird von Apple berechnet, voraussichtlich **16+** |

## 4. Erklärung zum regulierten Medizinprodukt

Antwort: **Nein** – begründet durch die schriftliche Zweckbestimmung (`docs/regulatorik/zweckbestimmung.md`) und, sobald vorhanden, die Statusentscheidung des BfArM. Bis zur Entscheidung des BfArM bleibt ein Restrisiko (siehe `docs/app-aufbau.md`, Abschnitt 6).

## 5. App-Datenschutz („Datenschutz-Etikett“)

**„Keine Daten erfasst“** – nur zulässig, wenn alle Bedingungen erfüllt sind:
1. Das CDN speichert keine Zugriffs-Logs mit IP-Adressen über die Auslieferung hinaus (Logs aus oder IP sofort gekürzt) – vertraglich und in der CDN-Konfiguration prüfen.
2. Keine Analyse-, Absturz- oder Werbe-SDKs (erfüllt: keine Drittanbieter-Abhängigkeiten).
3. Apple-Bordmittel (App Analytics, Absturzberichte) laufen nur mit Einwilligung über das System und zählen nach Apples Definition nicht als Erfassung durch den Entwickler.
4. Support-Mails: Nutzer schreiben freiwillig aus ihrer Mail-App. Nach Apples Kriterien für optionale Angaben voraussichtlich nicht angabepflichtig – vor der Einreichung in der App-Store-Connect-Hilfe „App privacy details“ nochmals prüfen; im Zweifel „Kontaktinformationen – E-Mail-Adresse – App-Funktionalität – nicht mit Identität verknüpft“ angeben.

Tracking: **Nein**. Privacy Manifest: `ios/Studienfinder/Resources/PrivacyInfo.xcprivacy`.

## 6. Export-Compliance

`ITSAppUsesNonExemptEncryption = NO` (in `ios/Config/Info.plist`). Begründung: Die App nutzt nur vom Betriebssystem bereitgestellte Kryptografie (CryptoKit: AES-GCM für das lokale Profil und den Export, Ed25519 zur Prüfung der Datensignatur; Keychain; HTTPS über URLSession). Verschlüsselung dient ausschließlich dem Schutz eigener Daten des Nutzers und der Integritätsprüfung, nicht der Kommunikation mit Dritten. Das fällt unter die Ausnahmen (Kategorie 5 Teil 2, Note 3/„exempt“). Vor der Einreichung mit der App-Store-Connect-Frage „Does your app use encryption?“ abgleichen; bei Unsicherheit „Ja – nur ausgenommene Verschlüsselung“ wählen.

## 7. DSA-Händlerstatus

Als UG/GmbH: **Händler (Trader)**. Öffentlich angezeigt werden Anschrift, Telefonnummer und E-Mail-Adresse des Rechtsträgers. Diese Angaben müssen mit dem Impressum übereinstimmen.

## 8. Screenshots

Pflichtgrößen 6,9" (iPhone 17 Pro Max) und – ab April 2027 – iPhone Duo. Inhalt nur mit **fiktiven** Beispielprofilen, Hinweis „Fiktives Beispielprofil“ sichtbar lassen. Reihenfolge:
1. Ergebnisliste (Beispiel Lungenkrebs) mit Datenstand und Hinweis
2. Studiendetail mit Kriterien-Ampel und Originaltext
3. Zentren mit Entfernung
4. Profil mit geführtem Formular
5. Datenschutz-Seite aus dem Onboarding („Ihr Profil bleibt auf diesem iPhone“)

Bildunterschriften (ohne Versprechen): „Studien mit Zentren in Deutschland“, „Jedes Kriterium mit Originaltext“, „Zentren in Ihrer Nähe“, „Angaben geführt eingeben“, „Ihre Daten bleiben auf dem iPhone“.

## 9. App-Review-Informationen

- Anmeldung erforderlich: **Nein**.
- Kontakt: [Name, Telefon, E-Mail des Rechtsträgers].
- Notizen: siehe `docs/store/review-notes.txt` (Englisch, < 4000 Byte).
- Anhang (optional): Bildschirmaufnahme des Ablaufs mit Beispielprofil.

## 10. TestFlight

- Interner Test: sofort nach dem ersten Upload.
- Externer Test (Patientenorganisation, 2–3 Studienzentren): benötigt Beta-App-Review; Beschreibung „Was soll getestet werden?“:
  „Bitte probieren Sie die Beispielprofile und – wenn Sie möchten – ein eigenes Profil aus. Uns interessiert vor allem: Sind die Begründungen verständlich? Fehlen Angaben im Profil? Wirkt eine Einordnung falsch? Melden Sie Auffälligkeiten über ‚Info › Fehler melden‘ – bitte ohne Gesundheitsdaten.“
- Beta-Feedback-E-Mail: [support@domain].
