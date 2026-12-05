import ContactComposer
import StudienfinderCore
import SwiftUI
import UIKit

/// Kontakt-Vorlage (Spezifikation 5.6): Feldauswahl (Standard minimal), editierbare Vorschau, Versand nur über die
/// Mail-App des Nutzers. Die App verschickt nie selbst etwas.
///
/// Mit einem fiktiven Beispielprofil gibt es keine Vorlage: Sie würde erfundene Gesundheitsangaben als eigene an ein
/// echtes Studienzentrum schicken.
struct ContactView: View {
    let model: AppModel
    let nctId: String
    /// Zentrum, an das sich die Anfrage richtet (`nil`: allgemeine Anfrage an die Studie).
    var site: Site?

    var body: some View {
        Group {
            if model.isExampleProfile {
                ExampleContactNotice(model: model)
            } else if let trial = model.trial(for: nctId), let match = model.match(for: nctId), let profile = model.profile {
                ContactEditor(model: model, trial: trial, match: match, profile: profile, site: site)
            } else {
                ContentUnavailableView {
                    Label(ResultsWording.trialGoneTitle, systemImage: "doc.questionmark")
                } description: {
                    Text(ResultsWording.trialGoneText)
                }
            }
        }
        .navigationTitle(ResultsWording.contactTitle)
        .navigationBarTitleDisplayMode(.inline)
        .exampleProfileMarker(model.isExampleProfile)
    }
}

/// Statt der Vorlage im Beispielmodus: Erklärung und der Weg zum eigenen Profil.
private struct ExampleContactNotice: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            ResultsCard {
                Label {
                    Text(ResultsWording.contactExampleTitle)
                        .font(.headline)
                } icon: {
                    Image(systemName: "theatermasks")
                        .foregroundStyle(Theme.Colors.info)
                        .accessibilityHidden(true)
                }
                .accessibilityAddTraits(.isHeader)
                Text(ResultsWording.contactExampleText)
                    .font(.subheadline)
                StartOwnProfileButton(model: model)
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Theme.Colors.groupedBackground)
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
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                introCard
                fieldsCard
                recipientCard
                messageCard
                sendCard
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Theme.Colors.groupedBackground)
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
            "Text neu erstellen?", isPresented: $isConfirmingRegenerate, titleVisibility: .visible
        ) {
            Button("Neu erstellen", role: .destructive) { regenerate(updatingRecipient: false) }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Ihre Änderungen an Betreff und Text werden durch die Vorlage ersetzt.")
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
                .font(.headline)
            Text(trial.nctId)
                .font(.footnote.monospaced())
                .foregroundStyle(Theme.Colors.secondaryText)
            if let facility = ResultsFormat.nonEmpty(site?.facility) {
                Label("An: \(facility)", systemImage: "building.2")
                    .font(.subheadline)
            }
            Text(ResultsWording.contactIntro)
                .font(.subheadline)
            Label(ResultsWording.contactPrivacyNotice, systemImage: "lock")
                .font(.footnote)
        }
    }

    private var fieldsCard: some View {
        ResultsCard {
            Text("Angaben in der Nachricht")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            ForEach(ContactField.allCases, id: \.self) { field in
                Toggle(field.labelDE, isOn: binding(for: field))
                    .frame(minHeight: Theme.minTapTarget)
            }
        }
    }

    private var recipientCard: some View {
        ResultsCard {
            Text("Empfänger")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            // Einzeilig: Ein mehrzeiliges Feld würde beim Umbruch Trennstriche einblenden, die in einer Adresse
            // irreführen.
            TextField("E-Mail-Adresse", text: $recipient)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)
                .frame(minHeight: Theme.minTapTarget)
                .accessibilityLabel("E-Mail-Adresse des Empfängers")
            if dynamicTypeSize.isAccessibilitySize, let address = ResultsFormat.nonEmpty(recipient) {
                // Bei sehr großer Schrift ist das Feld abgeschnitten; die Adresse steht hier vollständig zum Prüfen.
                // VoiceOver liest den Feldwert ohnehin ganz vor.
                Text(verbatim: ResultsFormat.wrappableAddress(address))
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .accessibilityHidden(true)
            }
            if isRecipientImplausible {
                Text(ResultsWording.implausibleAddress)
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.warning)
            }
            if !knownAddresses.isEmpty {
                Menu {
                    ForEach(knownAddresses, id: \.email) { address in
                        Button(address.title) { recipient = address.email }
                    }
                } label: {
                    Label("Adresse aus dem Register wählen", systemImage: "person.crop.circle")
                        .minimumTapTarget()
                }
            } else {
                Text(ResultsWording.noKnownAddress)
                    .font(.footnote)
            }
            if let email = ResultsFormat.nonEmpty(recipient), ContactComposer.isLikelyOutsideEU(email: email) {
                Label {
                    Text(ResultsWording.outsideEUNotice)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(Theme.Colors.warning)
                }
                .font(.footnote)
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var messageCard: some View {
        ResultsCard {
            Text("Vorschau – Sie können alles ändern")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            // UIKit-Editoren statt TextField/TextEditor: Kopieren und Ausschneiden laufen wie „Text kopieren“ nur
            // lokal und mit Ablaufzeit, Teilen/Nachschlagen fehlen im Menü, die Tastatur lernt keine Wörter.
            Text("Betreff")
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityHidden(true)
            ProtectedTextEditor(accessibilityLabel: "Betreff", text: $subject, allowsLineBreaks: false)
                .overlay(fieldBorder)
            Text("Nachricht")
                .font(.subheadline)
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityHidden(true)
            ProtectedTextEditor(accessibilityLabel: "Nachrichtentext", text: $messageBody, minHeight: 280)
                .overlay(fieldBorder)
            if isSelectionOutdated {
                Text(ResultsWording.selectionOutdated)
                    .font(.footnote)
                Button {
                    isConfirmingRegenerate = true
                } label: {
                    Label("Text aus Auswahl neu erstellen", systemImage: "arrow.clockwise")
                        .minimumTapTarget()
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle)
            }
        }
    }

    private var sendCard: some View {
        ResultsCard {
            Button {
                send()
            } label: {
                Label(ResultsWording.openMail, systemImage: "envelope")
            }
            .buttonStyle(.primaryAction)
            .disabled(messageBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isRecipientImplausible)
            .accessibilityHint("Öffnet die Nachricht in Ihrer Mail-App. Gesendet wird erst, wenn Sie dort auf Senden tippen.")

            Button {
                copyMessage()
            } label: {
                Label(ResultsWording.copyText, systemImage: "doc.on.doc")
            }
            .buttonStyle(.secondaryAction)

            if let copyConfirmation {
                Text(copyConfirmation)
                    .font(.footnote)
            }
        }
    }

    private var fieldBorder: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(Theme.Colors.secondaryText, lineWidth: 1)
    }

    // MARK: Logik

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
