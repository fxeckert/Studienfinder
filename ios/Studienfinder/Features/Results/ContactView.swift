import Catalog
import ContactComposer
import StudienfinderCore
import SwiftUI
import UIKit

/// Kontakt-Vorlage (Spezifikation 5.6, Bauplan 6.6): Feldauswahl (Standard minimal), editierbare Vorschau, Versand nur
/// über die Mail-App des Nutzers. Die App verschickt nie selbst etwas.
///
/// Schutzmechanismen (unverändert, nur die Optik ist neu):
/// 1. Beispielsperre: Mit einem fiktiven Beispielprofil gibt es keine Vorlage, nur einen Hinweis – sie würde erfundene
///    Gesundheitsangaben als eigene an ein echtes Studienzentrum schicken.
/// 2. Minimale Vorauswahl `ContactComposer.defaultFields`; weitere Felder nur per Schalter.
/// 3. Keine Eignungsaussage: offene Kriterien als Fragen, fester Schlusssatz (ContactComposer).
/// 4. Bearbeitbare Vorschau ohne Teilen/Nachschlagen (`ProtectedTextEditor`), Rückfrage vor dem Neuerstellen.
/// 5. Kein Versand durch die App: Mail-Dialog oder `mailto:`.
/// 6. Hinweis bei Adressen möglicherweise außerhalb der EU.
/// 7. Eine unplausible Adresse sperrt das Senden.
/// 8. Kopieren nur lokal, mit Ablauf nach 10 Minuten (`PrivatePasteboard`).
/// Kein KI-Text geht an das Zentrum: Die Vorlage nutzt nur Registertitel, NCT-Nummer und Akronym, nie den deutschen
/// Kurztitel oder Einzeiler. ID `contact.view`.
struct ContactView: View {
    let model: AppModel
    let nctId: String
    /// Zentrum, an das sich die Anfrage richtet (`nil`: allgemeine Anfrage an die Studie).
    var site: Site?

    var body: some View {
        Group {
            if model.isExampleProfile {
                ContactPageScroll(model: model) {
                    ExampleContactNotice(model: model)
                }
            } else if let trial = model.trial(for: nctId), let match = model.match(for: nctId), let profile = model.profile {
                ContactEditor(model: model, trial: trial, match: match, profile: profile, site: site)
            } else {
                ContactPageScroll(model: model) {
                    TrialGoneView()
                }
            }
        }
        .background(Palette.page)
        .navigationTitle(ResultsWording.contactTitle)
        .navigationBarTitleDisplayMode(.inline)
        .exampleProfileMarker(model.showsFictionalMarker)
    }
}

/// Rahmen ohne Vorlage (Beispielsperre, Studie fehlt): Pflicht-Banner und Inhalt, ID `contact.view`.
private struct ContactPageScroll<Content: View>: View {
    let model: AppModel
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.s14) {
                MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                content
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .readableContentWidth()
        }
        .accessibilityIdentifier("contact.view")
    }
}

/// Statt der Vorlage im Beispielmodus: Erklärung und der Weg zum eigenen Profil.
struct ExampleContactNotice: View {
    let model: AppModel

    var body: some View {
        ResultsCard {
            Label {
                Text(ResultsWording.contactExampleTitle)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "theatermasks")
                    .foregroundStyle(Palette.accent)
                    .accessibilityHidden(true)
            }
            .accessibilityAddTraits(.isHeader)
            Text(ResultsWording.contactExampleText)
                .font(Typo.body)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            StartOwnProfileButton(model: model)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("contact.exampleNotice")
    }
}

private struct ContactEditor: View {
    let model: AppModel
    let trial: TrialEntry
    let match: TrialMatch
    let profile: Profile
    let site: Site?

    @State private var fields: Set<ContactField> = ContactComposer.defaultFields
    @State private var generated: ContactDraft?
    @State private var recipient = ""
    @State private var subject = ""
    @State private var messageBody = ""
    @State private var isSelectionOutdated = false
    @State private var isConfirmingRegenerate = false
    @State private var isMailComposerPresented = false
    @State private var isNoMailAppAlertPresented = false
    @State private var copyConfirmation: String?

    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ActionBarScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.s14) {
                MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                introCard
                fieldsCard
                recipientCard
                messageCard
                copySection
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.m)
            .readableContentWidth()
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("contact.view")
        } bar: {
            Button {
                send()
            } label: {
                Label(ResultsWording.openMail, systemImage: "envelope")
            }
            .buttonStyle(.primaryBar)
            .disabled(messageBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isRecipientImplausible)
            .accessibilityHint(ResultsWording.openMailHint)
            .accessibilityIdentifier("contact.openMail")
        }
        .background(Palette.page)
        .onAppear {
            if generated == nil { regenerate(updatingRecipient: true) }
        }
        .onChange(of: fields) {
            if isEdited {
                isSelectionOutdated = true
            } else {
                regenerate(updatingRecipient: false)
            }
        }
        .confirmationDialog(
            ResultsWording.contactRegenerateTitle, isPresented: $isConfirmingRegenerate, titleVisibility: .visible
        ) {
            Button(ResultsWording.contactRegenerateConfirm, role: .destructive) { regenerate(updatingRecipient: false) }
            Button(ResultsWording.contactRegenerateCancel, role: .cancel) {}
        } message: {
            Text(ResultsWording.contactRegenerateMessage)
        }
        .alert(ResultsWording.noMailAppTitle, isPresented: $isNoMailAppAlertPresented) {
            Button(ResultsWording.copyText) { copyMessage() }
            Button(Wording.App.ok, role: .cancel) {}
        } message: {
            Text(ResultsWording.noMailAppText)
        }
        .sheet(isPresented: $isMailComposerPresented) {
            TrialMailComposeView(
                recipient: ResultsFormat.nonEmpty(recipient), subject: subject, body: messageBody
            ) {
                isMailComposerPresented = false
            }
            .ignoresSafeArea()
        }
    }

    // MARK: Abschnitte

    private var introCard: some View {
        ResultsCard {
            Text(registryEnglish: trial.title)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(TrialDisplay.identifierLine(trial))
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
            if let facility = ResultsFormat.nonEmpty(site?.facility) {
                HStack(alignment: .center, spacing: Theme.Spacing.s) {
                    CenterBadge()
                    Text(ResultsWording.contactRecipientPrefix + facility)
                        .font(Typo.meta)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
            Text(ResultsWording.contactIntro)
                .font(Typo.body)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Label {
                Text(ResultsWording.contactPrivacyNotice)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "lock")
                    .accessibilityHidden(true)
            }
            .font(Typo.secondary)
            .foregroundStyle(Palette.ink)
            .padding(Theme.Spacing.m)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.bar).fill(Palette.sand))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("contact.privacyNotice")
        }
    }

    private var fieldsCard: some View {
        ResultsCard {
            cardHeading(ResultsWording.contactFieldsTitle)
            ForEach(ContactField.allCases, id: \.self) { field in
                Toggle(isOn: binding(for: field)) {
                    Text(field.labelDE)
                        .font(Typo.body)
                        .foregroundStyle(Palette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .tint(Palette.accent)
                .frame(minHeight: Theme.MinHeight.tap)
            }
        }
    }

    private var recipientCard: some View {
        ResultsCard {
            cardHeading(ResultsWording.contactRecipientTitle)
            // Einzeilig: Ein mehrzeiliges Feld würde beim Umbruch Trennstriche einblenden, die in einer Adresse
            // irreführen.
            TextField(ResultsWording.contactRecipientPlaceholder, text: $recipient)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
                .frame(minHeight: Theme.MinHeight.tap)
                .accessibilityLabel(ResultsWording.contactRecipientAccessibility)
                .accessibilityIdentifier("contact.recipient")
            if dynamicTypeSize.isAccessibilitySize, let address = ResultsFormat.nonEmpty(recipient) {
                // Bei sehr großer Schrift ist das Feld abgeschnitten; die Adresse steht hier vollständig zum Prüfen.
                // VoiceOver liest den Feldwert ohnehin ganz vor.
                Text(verbatim: ResultsFormat.wrappableAddress(address))
                    .font(Typo.body)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
            if isRecipientImplausible {
                Text(ResultsWording.implausibleAddress)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("contact.implausibleAddress")
            }
            if !knownAddresses.isEmpty {
                Menu {
                    ForEach(knownAddresses, id: \.email) { address in
                        Button(address.title) { recipient = address.email }
                    }
                } label: {
                    Label(ResultsWording.contactChooseAddress, systemImage: "person.crop.circle")
                        .font(Typo.link)
                        .foregroundStyle(Palette.accent)
                        .minimumTapTarget()
                }
            } else {
                ResultsNote(text: ResultsWording.noKnownAddress)
            }
            if let email = ResultsFormat.nonEmpty(recipient), ContactComposer.isLikelyOutsideEU(email: email) {
                Label {
                    Text(ResultsWording.outsideEUNotice)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Palette.warning)
                }
                .font(Typo.secondary)
                .foregroundStyle(Palette.ink)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("contact.outsideEU")
            }
        }
    }

    private var messageCard: some View {
        ResultsCard {
            cardHeading(ResultsWording.contactPreviewTitle)
            // UIKit-Editoren statt TextField/TextEditor: Kopieren und Ausschneiden laufen wie „Text kopieren“ nur
            // lokal und mit Ablaufzeit, Teilen/Nachschlagen fehlen im Menü, die Tastatur lernt keine Wörter.
            fieldLabel(ResultsWording.contactSubject)
            ProtectedTextEditor(accessibilityLabel: ResultsWording.contactSubject, text: $subject, allowsLineBreaks: false)
                .overlay(fieldBorder)
            fieldLabel(ResultsWording.contactBody)
            ProtectedTextEditor(accessibilityLabel: ResultsWording.contactBodyAccessibility, text: $messageBody, minHeight: 280)
                .overlay(fieldBorder)
            if isSelectionOutdated {
                ResultsNote(text: ResultsWording.selectionOutdated)
                Button {
                    isConfirmingRegenerate = true
                } label: {
                    Label(ResultsWording.contactRegenerate, systemImage: "arrow.clockwise")
                }
                .buttonStyle(.secondaryFullWidth)
            }
        }
    }

    private var copySection: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Button {
                copyMessage()
            } label: {
                Label(ResultsWording.copyText, systemImage: "doc.on.doc")
            }
            .buttonStyle(.secondaryFullWidth)
            .accessibilityIdentifier("contact.copy")

            if let copyConfirmation {
                ResultsNote(text: copyConfirmation)
            }
        }
    }

    private func cardHeading(_ text: String) -> some View {
        Text(text)
            .font(Typo.cardTitle)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(Typo.secondary)
            .foregroundStyle(Palette.inkSecondary)
            .accessibilityHidden(true)
    }

    private var fieldBorder: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(Palette.ring, lineWidth: Theme.Stroke.hairline)
    }

    // MARK: Logik (unverändert)

    /// Hat der Nutzer Betreff oder Text gegenüber der letzten Vorlage verändert?
    private var isEdited: Bool {
        guard let generated else { return false }
        return generated.subject != subject || generated.body != messageBody
    }

    private func binding(for field: ContactField) -> Binding<Bool> {
        Binding {
            fields.contains(field)
        } set: { isOn in
            if isOn { fields.insert(field) } else { fields.remove(field) }
        }
    }

    private func regenerate(updatingRecipient: Bool) {
        let draft = ContactComposer.draft(
            trial: trial, match: match, profile: profile,
            placeName: model.place?.name ?? ResultsFormat.nonEmpty(profile.home?.city),
            fields: fields, site: site, refDate: model.refDate)
        generated = draft
        subject = draft.subject
        messageBody = draft.body
        if updatingRecipient { recipient = draft.recipient ?? "" }
        isSelectionOutdated = false
    }

    /// Eingegebene Adresse, die nicht wie eine E-Mail-Adresse aussieht (`mailto:` wäre nicht möglich).
    private var isRecipientImplausible: Bool {
        guard let address = ResultsFormat.nonEmpty(recipient) else { return false }
        return ContactComposer.mailtoURL(ContactDraft(recipient: address, subject: "", body: "")) == nil
    }

    /// Öffnet den Mail-Dialog (falls eingerichtet) oder die Mail-App über `mailto:`. Nie automatischer Versand.
    private func send() {
        let draft = ContactDraft(recipient: ResultsFormat.nonEmpty(recipient), subject: subject, body: messageBody)
        if TrialMailComposeView.canSendMail {
            isMailComposerPresented = true
        } else if isRecipientImplausible {
            return
        } else if let url = ContactComposer.mailtoURL(draft) {
            openURL(url) { accepted in
                if !accepted { isNoMailAppAlertPresented = true }
            }
        } else {
            isNoMailAppAlertPresented = true
        }
    }

    /// Kopiert nur lokal (kein Austausch über die universelle Zwischenablage) und mit Ablaufzeit.
    private func copyMessage() {
        let text = subject.isEmpty ? messageBody : "\(subject)\n\n\(messageBody)"
        PrivatePasteboard.copy(text)
        copyConfirmation = ResultsWording.copied
    }

    /// E-Mail-Adressen aus dem Register: zuerst das gewählte Zentrum, dann die zentralen Kontakte.
    private var knownAddresses: [(email: String, title: String)] {
        var seen = Set<String>()
        let contacts = (site?.contacts ?? []) + trial.centralContacts
        return contacts.compactMap { contact in
            guard let email = ResultsFormat.nonEmpty(contact.email), seen.insert(email.lowercased()).inserted else {
                return nil
            }
            let name = ResultsFormat.nonEmpty(contact.name)
            return (email, name.map { "\($0) – \(email)" } ?? email)
        }
    }
}
