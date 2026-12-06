import Foundation

/// Feste Texte des Ergebnisbereichs nach dem Formulierungsleitfaden (`docs/ios-app-spec.md`, Abschnitt 1).
///
/// Bereichsübergreifende Texte (Statusnamen, Pflichthinweise, „Kriterium erfüllt / nicht erfüllt / offen“) stehen in
/// `Wording` (DesignSystem) und werden von dort verwendet. Hier steht nur, was allein der Ergebnisbereich braucht:
/// die Studie, ihre Unterseiten (Bauplan 6.4–6.6) und die kürzeren Texte aus 6.9. Keine Eignungs- oder
/// Wirksamkeitsaussagen; „erfüllt / nicht erfüllt / offen“ nur auf Kriterienebene und immer mit Begründung.
enum ResultsWording {
    // MARK: Ergebnisliste (gelesen von der bisherigen Liste, bis P3 sie ersetzt)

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
    /// Gemeinsamer Zustand jeder Studienseite, wenn Studie oder Auswertung fehlt (`TrialGoneView`, Bauplan 6.4, 6.6).
    static let trialGoneTitle = "Studie nicht mehr verfügbar"
    static let trialGoneText = "Nicht mehr im aktuellen Datenstand, z. B. weil sie beendet wurde."
    /// Kriterium-Seite, wenn das Kriterium nach einer neuen Auswertung nicht mehr dazugehört.
    static let criterionGoneTitle = "Kriterium nicht mehr in der Auswertung"
    static let criterionGoneText = "Nach Ihren letzten Angaben gehört es nicht mehr zur ausgewerteten Teilgruppe."

    // MARK: Studie (Bauplan 6.4)

    static let trialTitle = "Studie"
    static let originalTextLink = "Originaltext"
    static let whyThisClassification = "Warum diese Einordnung"
    static let answerableTitle = "Können Sie beantworten"
    static let centerClarifiesTitle = "Klärt das Studienzentrum"
    static let moreTitle = "Mehr erfahren"
    static let saveForDoctor = "Fürs Arztgespräch merken"
    /// Kürzere sichtbare Fassungen von „Fürs Arztgespräch merken“ für die untere Leiste (die längste, die in eine
    /// Zeile passt; VoiceOver liest immer `saveForDoctor`).
    static let saveForDoctorShort = "Fürs Gespräch merken"
    static let saveShortest = "Merken"
    static let saved = "Gemerkt"
    static let savedHint = "Erneut tippen entfernt die Studie von der Merkliste"
    static let removeFromSaved = "Von der Merkliste entfernen"
    static let contactAction = "Kontakt aufnehmen"
    static let sitesHint = "Zeigt alle Zentren"

    /// „2 Kriterien“, „1 Kriterium“ (Zähler von „Können Sie beantworten“ und „Klärt das Studienzentrum“).
    static func criteriaCount(_ count: Int) -> String {
        count == 1 ? "1 Kriterium" : "\(count) Kriterien"
    }

    /// VoiceOver-Text der Kennungszeile „COPERNICUS · NCT06667076 · Kurztext von KI erstellt“ (der letzte Teil nur
    /// bei KI-Text). Sichtbar steht das KI-Merkmal in einer eigenen Zeile mit „Originaltext“.
    static func identifierLine(_ identifierLine: String, aiMarker: String?) -> String {
        guard let aiMarker else { return identifierLine }
        return "\(identifierLine) · \(aiMarker)"
    }

    /// Ein Satz im Kopf der Studie und unter „Warum diese Einordnung“ bei „Möglicherweise passend“ (ohne doppelte
    /// Verneinung): Die Engine meldet für keines der geprüften Kriterien „nicht erfüllt“.
    static let possibleReasonLine = "Laut Ihren Angaben sind alle Kriterien erfüllt oder noch offen."

    // MARK: Kriterien

    static let groupMet = "Erfüllt"
    static let groupNotMet = "Nicht erfüllt"
    static let groupOpen = "Offen"
    static let inclusion = "Einschlusskriterium"
    static let exclusion = "Ausschlusskriterium"
    static let exclusionAbsent = "Der Ausschlussgrund liegt laut Ihren Angaben nicht vor."
    static let exclusionPresent = "Der Ausschlussgrund liegt laut Ihren Angaben vor."
    static let originalTextHeading = "\(Wording.Criterion.originalText) (Englisch)"
    static let missingInfoPrefix = "Angabe fehlt"
    static let notFormalizable = "Klärt das Studienzentrum"
    static let notFormalizableCoreMet = "Prüfbarer Teil erfüllt, den Rest klärt das Studienzentrum."
    /// Grund in Listen, wenn ein Kriterium ohne nähere Angabe nicht automatisch prüfbar ist.
    static let notFormalizableNoReason = "Nicht automatisch prüfbar"
    static let unreviewed = "Regel noch nicht fachlich geprüft"
    static let unreviewedDetail =
        "Automatisch wäre „nicht erfüllt“ herausgekommen. Regeln zu Grunderkrankung und Vortherapien enthalten häufiger KI-Fehler; bis zur fachlichen Prüfung zählt diese Regel als offen."
    static let assumedNote = "angenommen, da Sie Ihre Erkrankungen bzw. Behandlungen als vollständig bestätigt haben"
    static let lowConfidence = "Die KI hat diese Regel bei der Aufbereitung als unsicher markiert."
    /// Leerzustand der Kriterienliste (Titel) und Text darunter.
    static let noCriteria = "Für diese Studie liegen keine aufbereiteten Kriterien vor."
    static let noCriteriaText = "Maßgeblich ist der Originaltext im Register."
    /// Zeile der Studie, wenn die Engine nichts prüfen konnte (`MatchingEngine.noCriteriaNote`, leere Regeln).
    static let criteriaNotCheckable = "Nicht automatisch prüfbar – maßgeblich ist der Originaltext."
    static let criteriaPartlyNotCheckable = "Teilweise nicht automatisch prüfbar – maßgeblich ist der Originaltext."
    static let missingInfoTitle = "Fehlende Angaben"
    static let missingInfoIntro = "Damit kann die App mehr Kriterien automatisch abgleichen. Bleibt auf diesem iPhone."
    static let cohortTitle = "Ausgewertete Teilgruppe (Kohorte)"
    /// „Ausgewertet: Teilgruppe …“ (Studie, Mehr erfahren).
    static let cohortLinePrefix = "Ausgewertet: Teilgruppe "
    static let cohortExplanation =
        "Die Studie hat Teilgruppen. Ausgewertet wird die mit den wenigsten nach Ihren Angaben nicht erfüllten Kriterien."
    static let cohortInfoLabel = "Erklärung zur Teilgruppe"
    static let cohortSheetTitle = "Teilgruppe"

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

    // MARK: Kriterienliste und Kriterium (Bauplan 6.6)

    static let criteriaTitle = "Kriterien"
    static let allCriteria = "Alle Kriterien"
    static let emptyGroup = "Keine Kriterien in dieser Gruppe."
    static let criterionTitle = "Kriterium"
    static let reasonHeading = "Begründung"
    static let conditionsHeading = "Geprüfte Bedingungen"
    /// Karte statt „Originaltext“ bei Kriterien aus einem Registerfeld (`RegistryField`).
    static let registryFieldHeading = "Angabe im Register"
    static let registryMinAge = "Mindestalter"
    static let registryMaxAge = "Höchstalter"
    static let registryAge = "Alter"
    static let registrySex = "Geschlecht"
    static let registrySexFemale = "nur Frauen"
    static let registrySexMale = "nur Männer"
    static let availableWithOwnProfile = "Mit eigenem Profil verfügbar"

    /// „25 Kriterien · KI-aufbereitet“.
    static func criteriaSubtitle(_ count: Int) -> String {
        (count == 1 ? "1 Kriterium" : "\(count) Kriterien") + " · KI-aufbereitet"
    }

    /// „Angabe ergänzen: Biomarker EGFR“.
    static func addInformation(_ label: String) -> String {
        "\(Wording.Criterion.addInformation): \(label)"
    }

    /// VoiceOver-Kopf einer Kriteriengruppe: „Nicht erfüllt: 2 Kriterien“.
    static func groupAccessibilityLabel(_ title: String, count: Int) -> String {
        "\(title): \(criteriaCount(count))"
    }

    // MARK: Können Sie beantworten (Bauplan 6.6)

    /// „2 Kriterien hängen von Angaben ab, die Sie machen können.“
    static func answerableSubtitle(_ count: Int) -> String {
        count == 1
            ? "1 Kriterium hängt von Angaben ab, die Sie machen können."
            : "\(count) Kriterien hängen von Angaben ab, die Sie machen können."
    }

    static let answerableEmptyTitle = "Keine Angaben mehr offen"
    static let answerableEmptyText =
        "Zu dieser Studie können Sie laut Ihren Angaben nichts mehr ergänzen. Offenes klärt das Studienzentrum."
    static let profileSectionTitle = "Im Profil ergänzen"
    static let sharedLabelHint = "Eine Angabe kann mehrere Kriterien betreffen."
    static let noteSectionTitle = "Als Notiz beantworten"
    static let showCriterion = "Kriterium ansehen"
    static let formerNotesTitle = "Frühere Notizen"
    static let formerNotesIntro = "Notizen zu Kriterien, die nicht mehr offen sind. Sie zählen nicht mit."
    static let deleteNote = "Notiz löschen"
    static let formerNoteMissingCriterion = "Kriterium nicht mehr in der Auswertung"

    /// „Ihre Notiz: Ja“.
    static func notePrefix(_ answer: String) -> String {
        "Ihre Notiz: \(answer)"
    }

    // MARK: Klärt das Studienzentrum (Bauplan 6.6)

    static let centerClarifiesIntro =
        "Diese Kriterien kann die App nicht automatisch abgleichen. Das kann nur das Studienzentrum klären."
    static let centerClarifiesEmpty = "Keine Kriterien in dieser Liste"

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
    static let selfAssessmentIntro = "Nur eine Notiz für Sie – ändert die Auswertung nicht und bleibt auf diesem iPhone."
    static let answerYes = "Ja"
    static let answerNo = "Nein"
    static let answerUnknown = "Weiß nicht"

    // MARK: Studie und Quelle (Mehr erfahren, Originaltext)

    static let aboutTitle = "Über die Studie"
    static let aboutSubtitle = "Angaben aus dem Register"
    static let sourceTitle = "Quelle"
    static let sourceRegistry = "ClinicalTrials.gov (U.S. National Library of Medicine)"
    static let lastUpdatePosted = "Zuletzt im Register aktualisiert"
    static let dataRetrieved = "Abgerufen und aufbereitet"
    static let sourceProcessing = "Kriterien mit KI aus dem englischen Registertext aufbereitet. Maßgeblich ist der Originaltext."
    static let openInRegistry = "Im Register öffnen"
    static let openInRegistryNote =
        "Öffnet clinicaltrials.gov in Safari. Der Registerbetreiber (USA) sieht, welche Studie Sie aufrufen."
    static let openInRegistryHint = "Öffnet die Studie auf clinicaltrials.gov in Safari."
    static let briefSummaryTitle = "Kurzbeschreibung aus dem Register (Englisch)"
    static let trialNotesTitle = "Anmerkungen der KI-Aufbereitung (Englisch)"
    static let studyTypeLabel = "Studienart"
    static let phaseLabel = "Phase"
    static let registryStatusLabel = "Status im Register"
    static let sponsorLabel = "Sponsor"
    static let conditionsLabel = "Erkrankungen laut Register (Englisch)"
    static let officialTitleLabel = "Offizieller Titel (Englisch)"
    static let registryLabel = "Register"
    static let nctLabel = "NCT-Nummer"

    // Originaltext-Sheet
    static let originalTextTitle = "Originaltext"
    static let registryTitleHeading = "Titel im Register"
    static let officialTitleHeading = "Offizieller Titel"
    static let briefSummaryHeading = "Kurzbeschreibung"
    static let registryConditionsHeading = "Erkrankungen laut Register"
    static let aiOriginNote = "Kurztitel und Einzeiler hat eine KI aus diesen Texten erstellt. Maßgeblich ist der Originaltext."
    static let done = "Fertig"

    // MARK: Zentren

    static let sitesTitle = "Zentren"
    static let sitesAndContactTitle = "Studienzentren und Kontakt"
    static let sitesNoPlace = "Wohnort angeben, um nach Entfernung zu sortieren. Ihr Standort wird nicht abgefragt."
    static let sitesContactUse = "Die Kontaktdaten stammen aus dem Register. Bitte nutzen Sie sie nur für Fragen zu dieser Studie."
    static let noRecruitingSite = "Im Register ist derzeit kein rekrutierendes Zentrum in Deutschland eingetragen."
    static let showMap = "Karte anzeigen"
    static let mapNotice = "Die Karte lädt Kacheln von Apple; Apple sieht den Ausschnitt."
    static let mapTitle = "Karte"
    static let mapAccessibilityLabel = "Karte der rekrutierenden Studienzentren"
    static let centralContactsTitle = "Zentrale Kontakte der Studie"
    static let requestToSite = "Anfrage an dieses Zentrum"
    static let siteWithoutName = "Zentrum ohne Namensangabe"
    static let siteFallbackName = "Zentrum"
    static let yourHome = "Ihrem Wohnort"

    /// „Rekrutierende Zentren in Deutschland (3)“.
    static func recruitingSitesTitle(_ count: Int) -> String {
        "Rekrutierende Zentren in Deutschland (\(count))"
    }

    /// „Weitere Zentren, derzeit nicht rekrutierend (2)“.
    static func otherSitesTitle(_ count: Int) -> String {
        "Weitere Zentren, derzeit nicht rekrutierend (\(count))"
    }

    /// „Entfernungen ab Köln, Luftlinie“.
    static func distancesFrom(_ origin: String) -> String {
        "Entfernungen ab \(origin), Luftlinie"
    }

    /// „ca. 288 km ab Köln“.
    static func distance(_ distance: String, from origin: String?) -> String {
        origin.map { "\(distance) ab \($0)" } ?? distance
    }

    static func siteStatus(_ status: String) -> String {
        "Status: \(status)"
    }

    static func homeMarker(_ name: String) -> String {
        "Wohnort: \(name)"
    }

    static func callAccessibility(_ phone: String) -> String {
        "Anrufen: \(phone)"
    }

    static func mailAccessibility(_ email: String) -> String {
        "E-Mail an \(email)"
    }

    // MARK: Kontakt aufnehmen (Bauplan 6.6)

    static let contactPickerQuestion = "An wen soll die Anfrage gehen?"
    static let contactGeneralTitle = "Allgemeine Anfrage an die Studie"
    static let contactGeneralSubtitle = "An die zentralen Kontakte aus dem Register"

    /// Unterzeile eines Zentrums: „Stuttgart · ca. 288 km“, ohne Wohnort nur der Ort; hat das Zentrum keine eigene
    /// E-Mail-Adresse, folgt der tatsächliche Weg („über den zentralen Kontakt“ bzw. „ohne E-Mail-Adresse“).
    static func siteSubtitle(city: String?, distance: String?, route: String? = nil) -> String? {
        let parts = [city, distance, route].compactMap(\.self)
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Weg einer Anfrage an ein Zentrum ohne eigene E-Mail-Adresse im Register.
    static let viaCentralContact = "über den zentralen Kontakt"
    static let withoutSiteAddress = "ohne E-Mail-Adresse im Register"
    /// Unterzeile von „Anfrage an dieses Zentrum“ ohne eigene Adresse des Zentrums.
    static let requestViaCentralContact = "Geht an den zentralen Kontakt der Studie"
    static let requestWithoutAddress = "Keine E-Mail-Adresse im Register – Sie geben sie selbst ein"

    // MARK: Kontakt-Vorlage

    static let contactTitle = "Kontakt-Vorlage"
    static let createContact = "Kontakt-Vorlage erstellen"
    static let contactIntro = "Eine höfliche Anfrage, ob eine Teilnahme möglich ist. Sie wählen, was drinsteht."
    static let contactPrivacyNotice =
        "Die App sendet nichts. Sie senden selbst aus Ihrer Mail-App – bitte prüfen: Der Text enthält Gesundheits\u{00AD}angaben."
    static let outsideEUNotice =
        "Adresse möglicherweise außerhalb der EU – dort gilt die Datenschutz-Grundverordnung (DSGVO) unter Umständen nicht. Teilen Sie nur, was Sie möchten."
    static let noKnownAddress =
        "Im Register ist für diese Studie keine E-Mail-Adresse eingetragen. Sie können eine Adresse selbst eingeben."
    static let implausibleAddress = "Diese Angabe sieht nicht wie eine E-Mail-Adresse aus. Bitte prüfen Sie sie."
    static let selectionOutdated =
        "Sie haben den Text geändert. Damit Ihre Änderungen erhalten bleiben, wird die neue Auswahl nicht automatisch übernommen."
    static let openMail = "In Mail-App öffnen"
    static let openMailHint = "Öffnet die Nachricht in Ihrer Mail-App. Gesendet wird erst, wenn Sie dort auf Senden tippen."
    static let copyText = "Text kopieren"
    static let copied = "Kopiert – nur auf diesem iPhone, nach 10 Minuten gelöscht."
    static let noMailAppTitle = "Keine Mail-App verfügbar"
    static let noMailAppText = "Richten Sie eine Mail-App ein oder kopieren Sie den Text und fügen Sie ihn selbst ein."
    static let contactExampleTitle = "Keine Anfrage mit dem Beispielprofil"
    static let contactExampleText =
        "Mit einem fiktiven Beispielprofil lässt sich keine Anfrage senden: Die Angaben sind erfunden, die Kontaktadressen der Studienzentren aber echt. Legen Sie ein eigenes Profil an, um eine Kontakt-Vorlage zu erstellen."
    static let exampleMissingInfoIntro = "Im Beispielprofil fehlen diese Angaben. Ergänzen geht nur im eigenen Profil."
    static let contactRecipientPrefix = "An: "
    /// Kopf der Kontakt-Vorlage, wenn das gewählte Zentrum keine eigene Adresse hat: „Zentrum: …“, darunter
    /// „An: … – zentraler Kontakt der Studie“.
    static let contactSitePrefix = "Zentrum: "
    static let contactCentralSuffix = "zentraler Kontakt der Studie"
    /// Kurzform von `outsideEUNotice` im Kopf der Kontakt-Vorlage (die volle Fassung steht beim Empfänger und in der
    /// Rückfrage vor dem Öffnen der Mail-App).
    static let outsideEUShort = "Adresse möglicherweise außerhalb der EU"
    /// Rückfrage vor dem Öffnen der Mail-App bei einer Adresse möglicherweise außerhalb der EU.
    static let outsideEUConfirmTitle = "Mail-App trotzdem öffnen?"

    /// „An: studie@klinik.de“, „An: kontakt@sponsor.com – zentraler Kontakt der Studie“.
    static func contactRecipientLine(_ address: String, isCentral: Bool) -> String {
        contactRecipientPrefix + address + (isCentral ? " – \(contactCentralSuffix)" : "")
    }

    /// Text der Rückfrage: voller EU-Hinweis und die Adresse.
    static func outsideEUConfirmMessage(_ address: String) -> String {
        "\(outsideEUNotice)\n\n\(contactRecipientPrefix)\(address)"
    }
    static let contactFieldsTitle = "Angaben in der Nachricht"
    static let contactRecipientTitle = "Empfänger"
    static let contactRecipientPlaceholder = "E-Mail-Adresse"
    static let contactRecipientAccessibility = "E-Mail-Adresse des Empfängers"
    static let contactChooseAddress = "Adresse aus dem Register wählen"
    static let contactPreviewTitle = "Vorschau – Sie können alles ändern"
    static let contactSubject = "Betreff"
    static let contactBody = "Nachricht"
    static let contactBodyAccessibility = "Nachrichtentext"
    static let contactRegenerate = "Text aus Auswahl neu erstellen"
    static let contactRegenerateTitle = "Text neu erstellen?"
    static let contactRegenerateConfirm = "Neu erstellen"
    static let contactRegenerateCancel = "Abbrechen"
    static let contactRegenerateMessage = "Ihre Änderungen an Betreff und Text werden durch die Vorlage ersetzt."
}
