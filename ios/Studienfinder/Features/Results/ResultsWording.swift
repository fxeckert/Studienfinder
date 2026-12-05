import Foundation

/// Feste Texte des Ergebnisbereichs nach dem Formulierungsleitfaden (`docs/ios-app-spec.md`, Abschnitt 1).
///
/// Bereichsübergreifende Texte (Statusnamen, Pflichthinweise, „Kriterium erfüllt / nicht erfüllt / offen“) stehen in
/// `Wording` (DesignSystem) und werden von dort verwendet. Hier steht nur, was allein der Ergebnisbereich braucht.
/// Keine Eignungs- oder Wirksamkeitsaussagen; „erfüllt / nicht erfüllt / offen“ nur auf Kriterienebene und immer
/// mit Begründung.
enum ResultsWording {
    // MARK: Ergebnisliste

    static let title = "Ergebnisse"

    /// Leerer Abschnitt „Möglicherweise passend“. Verweist nur auf den nächsten Abschnitt, wenn dort Studien stehen,
    /// und regt nicht dazu an, Angaben zu ändern, damit eine Studie „passt“.
    static func emptyPossible(hasUnlikely: Bool) -> String {
        let reasons = hasUnlikely ? " Die Gründe stehen bei den Studien im nächsten Abschnitt." : ""
        return "Nach Ihren Angaben ist derzeit keine Studie möglicherweise passend.\(reasons) Prüfen Sie bei Bedarf, ob Ihre Angaben vollständig und richtig sind."
    }

    static let emptySection = "Keine Studien in diesem Abschnitt."
    static let choosePlaceHint = "Wählen Sie im Profil einen Wohnort, um die Entfernung zum nächsten Studienzentrum zu sehen."
    static let matching = "Studien werden ausgewertet …"

    // MARK: Leere Zustände

    static let noProfileTitle = "Noch kein Profil"
    static let noProfileText =
        "Legen Sie im Bereich „Profil“ mindestens eine Diagnose an. Danach sehen Sie hier, welche Studien laut Ihren Angaben möglicherweise passend sind."
    static let noProfileAction = "Zum Profil"
    static let noTrialsTitle = "Keine Studien im Datenbestand"
    static let noTrialsText = "Der aktuelle Datenstand enthält keine Studien. Bitte versuchen Sie es nach einer Aktualisierung erneut."
    static let trialGoneTitle = "Studie nicht mehr im Datenbestand"
    static let trialGoneText =
        "Diese Studie ist im aktuellen Datenstand nicht mehr enthalten, zum Beispiel weil sie beendet oder vorübergehend gesperrt wurde."

    // MARK: Kriterien

    static let groupMet = "Erfüllt"
    static let groupNotMet = "Nicht erfüllt"
    static let groupOpen = "Offen"
    static let inclusion = "Einschlusskriterium"
    static let exclusion = "Ausschlusskriterium"
    static let exclusionAbsent = "Der Ausschlussgrund liegt laut Ihren Angaben nicht vor."
    static let exclusionPresent = "Der Ausschlussgrund liegt laut Ihren Angaben vor."
    static let originalTextHeading = "\(Wording.Criterion.originalText) (Englisch)"
    static let detailsDisclosure = "Originaltext und Einzelbegründungen"
    static let missingInfoPrefix = "Angabe fehlt"
    static let notFormalizable = "Nicht automatisch prüfbar – klärt das Studienzentrum"
    static let notFormalizableCoreMet =
        "Der automatisch prüfbare Teil ist laut Ihren Angaben erfüllt. Den Rest klärt das Studienzentrum."
    static let unreviewed = "Regel noch nicht fachlich geprüft – offen"
    static let unreviewedDetail =
        "Die automatische Auswertung hätte „nicht erfüllt“ ergeben. Regeln zu Grunderkrankung und Vortherapien enthalten in der KI-Aufbereitung häufiger Fehler; solange diese Regel nicht fachlich geprüft ist, zählt sie als offen."
    static let assumedNote = "angenommen, weil Sie Ihre Diagnosen bzw. Therapien als vollständig bestätigt haben"
    static let lowConfidence = "Die KI hat diese Regel bei der Aufbereitung als unsicher markiert."
    static let noCriteria =
        "Für diese Studie liegen keine aufbereiteten Kriterien vor. Maßgeblich ist der Originaltext im Register."
    /// Kopf der Detailansicht, wenn die Engine nichts prüfen konnte (`MatchingEngine.noCriteriaNote`, leere Regeln).
    static let criteriaNotCheckable =
        "Die Kriterien dieser Studie konnten nicht automatisch geprüft werden. Maßgeblich ist der Originaltext im Register."
    static let criteriaPartlyNotCheckable =
        "Ein Teil der Kriterien dieser Studie konnte nicht automatisch geprüft werden. Maßgeblich ist der Originaltext im Register."
    /// Listenzeile statt „0 von 0 Kriterien erfüllt“.
    static let criteriaNotCheckableShort = "Kriterien nicht automatisch prüfbar"
    static let criteriaPartlyNotCheckableShort = "nicht alle Kriterien automatisch prüfbar"
    static let missingInfoTitle = "Fehlende Angaben"
    static let missingInfoIntro =
        "Mit diesen Angaben kann die App weitere Kriterien automatisch prüfen. Alles bleibt auf diesem iPhone."
    static let cohortTitle = "Ausgewertete Teilgruppe (Kohorte)"
    static let cohortExplanation =
        "Die Studie hat mehrere Teilgruppen mit eigenen Kriterien. Gezeigt wird die Teilgruppe, bei der laut Ihren Angaben die wenigsten Kriterien nicht erfüllt sind."

    /// Deutsche Erläuterung zu `not_formalized_reason` aus dem Regelformat (siehe `rules_schema.py`).
    static func notFormalizedReason(_ code: String?) -> String? {
        switch code {
        case "investigator_judgment": "Entscheidung der Studienärztin oder des Studienarztes"
        case "consent_or_willingness": "Einwilligung oder Bereitschaft"
        case "protocol_procedure_or_logistics": "Ablauf oder Organisation der Studie"
        case "vague_or_subjective": "ungenau oder auslegungsbedürftig formuliert"
        case "requires_clinical_assessment": "erfordert eine ärztliche Untersuchung oder Beurteilung"
        case "too_complex": "zu vielschichtig für eine automatische Prüfung"
        case "insufficient_information": "zu wenig Angaben im Registertext"
        case "other": "sonstiger Grund"
        default: nil
        }
    }

    // MARK: Krankheitsbereiche

    /// Eigene, laienverständliche Namen der MeSH-Krankheitsbereiche (`MatchingEngine.trialAreas`); `nil` für
    /// unbekannte Bereiche, die dann nicht genannt werden.
    static func areaName(_ meshCategory: String) -> String? {
        switch meshCategory {
        case "Infections": "Infektionen"
        case "Neoplasms": "Krebs- und Tumorerkrankungen"
        case "Musculoskeletal Diseases": "Erkrankungen von Muskeln, Knochen und Gelenken"
        case "Digestive System Diseases": "Erkrankungen der Verdauungsorgane"
        case "Stomatognathic Diseases": "Erkrankungen von Mund, Zähnen und Kiefer"
        case "Respiratory Tract Diseases": "Erkrankungen der Atemwege"
        case "Otorhinolaryngologic Diseases": "Hals-Nasen-Ohren-Erkrankungen"
        case "Nervous System Diseases": "Erkrankungen des Nervensystems"
        case "Eye Diseases": "Augenerkrankungen"
        case "Urogenital Diseases": "Erkrankungen der Harn- und Geschlechtsorgane"
        case "Female Urogenital Diseases and Pregnancy Complications":
            "Erkrankungen der weiblichen Harn- und Geschlechtsorgane und Schwangerschaftskomplikationen"
        case "Male Urogenital Diseases": "Erkrankungen der männlichen Harn- und Geschlechtsorgane"
        case "Cardiovascular Diseases": "Herz-Kreislauf-Erkrankungen"
        case "Hemic and Lymphatic Diseases": "Erkrankungen des Blutes und des Lymphsystems"
        case "Congenital, Hereditary, and Neonatal Diseases and Abnormalities":
            "Angeborene und erbliche Erkrankungen, Erkrankungen von Neugeborenen"
        case "Skin and Connective Tissue Diseases": "Erkrankungen der Haut und des Bindegewebes"
        case "Nutritional and Metabolic Diseases": "Ernährungs- und Stoffwechselerkrankungen"
        case "Endocrine System Diseases": "Erkrankungen des Hormonsystems"
        case "Immune System Diseases": "Erkrankungen des Immunsystems"
        case "Disorders of Environmental Origin": "Umweltbedingte Erkrankungen"
        case "Wounds and Injuries": "Verletzungen"
        case "Mental Disorders": "Psychische Erkrankungen"
        case "Chemically-Induced Disorders": "Durch Chemikalien oder Medikamente ausgelöste Erkrankungen"
        case "Occupational Diseases": "Berufskrankheiten"
        default: nil
        }
    }

    // MARK: Selbstauskunft

    static let selfAssessmentTitle = "Ihre eigene Einschätzung"
    static let selfAssessmentSubtitle = "Selbstauskunft"
    static let selfAssessmentIntro =
        "Diese Fragen kann die App nicht automatisch prüfen. Ihre Antworten sind nur eine Notiz für Sie und das Gespräch mit dem Studienzentrum: Sie ändern die Auswertung nicht und bleiben verschlüsselt auf diesem iPhone."
    static let answerYes = "Ja"
    static let answerNo = "Nein"
    static let answerUnknown = "Weiß nicht"

    // MARK: Studie und Quelle

    static let aboutTitle = "Über die Studie"
    static let aboutSubtitle = "Angaben aus dem Register"
    static let sourceTitle = "Quelle"
    static let sourceRegistry = "ClinicalTrials.gov (U.S. National Library of Medicine)"
    static let lastUpdatePosted = "Last Update Posted (Register)"
    static let dataRetrieved = "Abgerufen und aufbereitet"
    static let sourceProcessing =
        "Die Kriterien wurden aus dem englischen Registertext maschinell und mit KI aufbereitet und können vom Register abweichen. Maßgeblich ist der Originaltext."
    static let openInRegistry = "Im Register öffnen"
    static let openInRegistryNote =
        "Öffnet clinicaltrials.gov in Safari. Der Betreiber des Registers (USA) sieht dabei, welche Studie Sie aufrufen."
    static let briefSummaryTitle = "Kurzbeschreibung aus dem Register (Englisch)"
    static let trialNotesTitle = "Anmerkungen der KI-Aufbereitung (Englisch)"

    // MARK: Zentren

    static let sitesTitle = "Studienzentren"
    static let sitesAndContactTitle = "Studienzentren und Kontakt"
    static let sitesNoPlace =
        "Wählen Sie im Profil einen Wohnort, dann sortiert die App die Zentren nach Entfernung. Ihr Standort wird dafür nicht abgefragt."
    static let sitesContactUse = "Die Kontaktdaten stammen aus dem Register. Bitte nutzen Sie sie nur für Fragen zu dieser Studie."
    static let noRecruitingSite = "Im Register ist derzeit kein rekrutierendes Zentrum in Deutschland eingetragen."
    static let showMap = "Karte anzeigen"
    static let mapNotice =
        "Für die Karte lädt Ihr iPhone Kartenkacheln von Apple. Apple erfährt dabei den angezeigten Kartenausschnitt. Ohne Tippen auf „Karte anzeigen“ wird nichts geladen."

    // MARK: Kontakt-Vorlage

    static let contactTitle = "Kontakt-Vorlage"
    static let createContact = "Kontakt-Vorlage erstellen"
    static let contactIntro =
        "Die Vorlage fragt höflich, ob eine Teilnahme an der Studie möglich ist. Wählen Sie, welche Angaben sie enthält – voreingestellt ist nur das Nötigste."
    static let contactPrivacyNotice =
        "Studienfinder sendet nichts selbst. Die Nachricht wird erst verschickt, wenn Sie sie in Ihrer Mail-App absenden. Prüfen Sie den Text vorher – er enthält Gesundheits\u{00AD}angaben."
    static let outsideEUNotice =
        "Diese Adresse gehört möglicherweise zu einer Stelle außerhalb der EU. Dort gilt die Datenschutz-Grundverordnung unter Umständen nicht. Teilen Sie nur, was Sie teilen möchten."
    static let noKnownAddress =
        "Im Register ist für diese Studie keine E-Mail-Adresse eingetragen. Sie können eine Adresse selbst eingeben."
    static let implausibleAddress = "Diese Angabe sieht nicht wie eine E-Mail-Adresse aus. Bitte prüfen Sie sie."
    static let selectionOutdated =
        "Sie haben den Text geändert. Damit Ihre Änderungen erhalten bleiben, wird die neue Auswahl nicht automatisch übernommen."
    static let openMail = "In Mail-App öffnen"
    static let copyText = "Text kopieren"
    static let copied = "Text kopiert. Die Kopie bleibt auf diesem iPhone und wird nach 10 Minuten gelöscht."
    static let noMailAppTitle = "Keine Mail-App verfügbar"
    static let noMailAppText = "Richten Sie eine Mail-App ein oder kopieren Sie den Text und fügen Sie ihn selbst ein."
    static let contactExampleTitle = "Keine Anfrage mit dem Beispielprofil"
    static let contactExampleText =
        "Mit einem fiktiven Beispielprofil lässt sich keine Anfrage senden: Die Angaben sind erfunden, die Kontaktadressen der Studienzentren aber echt. Legen Sie ein eigenes Profil an, um eine Kontakt-Vorlage zu erstellen."
    static let exampleMissingInfoIntro =
        "Im fiktiven Beispielprofil fehlen diese Angaben. Ergänzen lassen sich Angaben nur in einem eigenen Profil."
}
