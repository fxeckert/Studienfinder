//  SettingsView.swift
//  Studienfinder
//
//  Einstellungen (Spec 5.7, Bauplan 4.4, Inventar 4.10) als Sheet an der Wurzel (RootView), damit sie auch bei
//  disabled/failed erreichbar sind. Inhalt wie bisher, in der Optik der Richtung „Weg“ (Seitenfläche, Karten, `Typo`):
//  Warnung ohne Gerätecode, Beispielprofil wechseln (nur im Beispiel), Export mit Wiederherstellungscode, Import,
//  App-Sperre, Studienkatalog mit Aktualisieren (auch Pull-to-Refresh), Alle Daten löschen.
//
//  UI-Test-IDs: `settings.noPasscodeWarning`, `settings.switchExample` (+ `settings.switchExample.<Profil-ID>` im
//  Auswahldialog), `settings.export`, `settings.import`, `settings.appLock`, `settings.refresh` bzw.
//  `settings.refreshUnavailable`, `settings.deleteAll`, `settings.deleteAll.confirm`, `settings.done`.

import SwiftUI
import StudienfinderCore
import Catalog

struct SettingsView: View {
    @Bindable var model: AppModel
    @Environment(AppLock.self) private var appLock
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var deviceSecurity: DeviceSecurity?
    @State private var export: ProfileExport?
    @State private var isExporting = false
    @State private var isImportPresented = false
    @State private var isSwitchExamplePresented = false
    @State private var isDeleteConfirmationPresented = false
    @State private var isDeleting = false
    @State private var errorMessage: String?
    @State private var infoMessage: String?
    /// Nach einem Import schließt das Sheet erst, wenn die Erfolgsmeldung bestätigt ist (Bauplan 4.7).
    @State private var closesAfterMessage = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    if deviceSecurity?.hasPasscode == false {
                        passcodeWarning
                    }
                    if model.isExampleProfile {
                        exampleGroup
                    }
                    backupGroup
                    protectionGroup
                    catalogGroup
                    deleteGroup
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.vertical, Theme.Spacing.l)
                .readableContentWidth()
            }
            .background(Palette.page)
            .navigationTitle(Wording.Settings.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Wording.Settings.done) { dismiss() }
                        .accessibilityIdentifier("settings.done")
                }
            }
            .exampleProfileMarker(model.showsFictionalMarker)
            .modifier(CatalogRefreshable(model: model))
            .task { deviceSecurity = .current() }
            .onChange(of: scenePhase) { _, newPhase in
                // The user may have set a passcode in the iPhone settings in the meantime.
                if newPhase == .active { deviceSecurity = .current() }
            }
            .sheet(item: $export, onDismiss: { model.discardExport() }) { export in
                ExportProfileSheet(export: export)
            }
            .profileImport(isPresented: $isImportPresented, model: model) {
                infoMessage = Wording.Settings.importSuccess
                closesAfterMessage = true
            }
            .alert(Wording.Settings.deleteAllTitle, isPresented: $isDeleteConfirmationPresented) {
                Button(SettingsWording.cancel, role: .cancel) {}
                Button(Wording.Settings.deleteAll, role: .destructive, action: deleteAll)
                    .accessibilityIdentifier("settings.deleteAll.confirm")
            } message: {
                Text(Wording.Settings.deleteAllMessage)
            }
            .alert(
                Wording.App.alertTitle,
                isPresented: messageBinding,
                presenting: errorMessage ?? infoMessage
            ) { _ in
                Button(Wording.App.ok, role: .cancel) {}
            } message: { message in
                Text(message)
            }
        }
    }

    // MARK: Groups

    private var passcodeWarning: some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Image(systemName: "exclamationmark.lock.fill")
                .font(Typo.answerTitle)
                .foregroundStyle(Palette.warning)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(Wording.Settings.noPasscodeTitle)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
                Text(Wording.Settings.noPasscodeBody)
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(Theme.Spacing.m)
        .background(RoundedRectangle(cornerRadius: Theme.Radius.bar).fill(Palette.sand))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.noPasscodeWarning")
    }

    /// Nur im Beispielmodus: anderes fiktives Beispiel oder eigenes Profil (Bauplan 4.4).
    private var exampleGroup: some View {
        SettingsGroup(title: SettingsWording.exampleSection, footer: SettingsWording.exampleFooter) {
            Button {
                isSwitchExamplePresented = true
            } label: {
                ListRowLabel(
                    title: SettingsWording.switchExample,
                    subtitle: SettingsWording.switchExampleSubtitle,
                    systemImage: "person.2"
                )
            }
            .buttonStyle(.plain)
            .disabled(otherExamples.isEmpty)
            .accessibilityIdentifier("settings.switchExample")
            .confirmationDialog(
                SettingsWording.switchExampleTitle,
                isPresented: $isSwitchExamplePresented,
                titleVisibility: .visible
            ) {
                ForEach(otherExamples) { example in
                    Button(SettingsWording.exampleOption(example.title)) {
                        // `useExample` schließt das Sheet selbst (Bauplan 4.7).
                        Task { await model.useExample(example) }
                    }
                    .accessibilityIdentifier("settings.switchExample.\(example.id)")
                }
                Button(SettingsWording.cancel, role: .cancel) {}
            } message: {
                Text(SettingsWording.switchExampleMessage)
            }

            StartOwnProfileButton(model: model, style: .secondary)
        }
    }

    private var backupGroup: some View {
        SettingsGroup(title: Wording.Settings.backupSection, footer: Wording.Settings.backupFooter) {
            Button(action: startExport) {
                ListRowLabel(
                    title: Wording.Settings.export,
                    subtitle: isExporting ? SettingsWording.exportRunning : SettingsWording.exportSubtitle,
                    systemImage: "square.and.arrow.up"
                )
            }
            .buttonStyle(.plain)
            .disabled(model.state == nil || isExporting || model.profileUnreadable)
            .accessibilityIdentifier("settings.export")

            Button {
                isImportPresented = true
            } label: {
                ListRowLabel(
                    title: Wording.Settings.importBackup,
                    subtitle: SettingsWording.importSubtitle,
                    systemImage: "square.and.arrow.down"
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("settings.import")
        }
    }

    private var protectionGroup: some View {
        SettingsGroup(title: Wording.Settings.protectionSection, footer: appLockFooter) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                Toggle(isOn: appLockBinding) {
                    Label {
                        Text(Wording.Settings.appLock)
                            .font(Typo.cardTitle)
                            .foregroundStyle(Palette.ink)
                    } icon: {
                        Image(systemName: "faceid")
                            .foregroundStyle(Palette.accent)
                            .accessibilityHidden(true)
                    }
                }
                .tint(Palette.accent)
                .frame(minHeight: Theme.MinHeight.tap)
                .disabled(deviceSecurity?.hasPasscode != true || appLock.isAuthenticating)
                .accessibilityIdentifier("settings.appLock")

                if let message = appLock.errorMessage {
                    Text(message)
                        .font(Typo.footnote)
                        .foregroundStyle(Palette.warning)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .sfCard(radius: Theme.Radius.button, padding: Theme.Spacing.m)
        }
    }

    private var appLockFooter: String {
        if let deviceSecurity, deviceSecurity.hasPasscode {
            "\(Wording.Settings.appLockFooter) \(SettingsWording.appLockMethods(deviceSecurity.methodDescription))"
        } else {
            Wording.Settings.appLockUnavailable
        }
    }

    private var catalogGroup: some View {
        SettingsGroup(title: Wording.Settings.dataSection, footer: nil) {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                if let catalog = model.catalog {
                    InfoValueRow(label: Wording.Settings.dataAsOfLabel, value: Wording.formatted(catalog.dataAsOf))
                    Divider()
                    InfoValueRow(label: Wording.Settings.releaseLabel, value: "\(catalog.manifest.sequence)")
                    Divider()
                    InfoValueRow(label: Wording.Settings.trialCountLabel, value: "\(catalog.trials.count)")
                    Divider()
                    InfoValueRow(label: Wording.Settings.sourceLabel, value: Self.sourceDescription(catalog))
                    Divider()
                    InfoValueRow(label: Wording.Settings.validUntilLabel, value: Wording.formattedISO(catalog.manifest.expiresAt))
                    if !catalog.isComplete {
                        Divider()
                        SettingsNotice(
                            systemImage: "exclamationmark.triangle",
                            text: Wording.Settings.incompleteMessage(missingTrials: catalog.missingTrialCount)
                        )
                    }
                    if catalog.isExpired {
                        Divider()
                        SettingsNotice(systemImage: "clock.badge.exclamationmark", text: Wording.Settings.expiredWarning)
                    }
                } else {
                    InfoValueRow(label: Wording.Settings.dataAsOfLabel, value: Wording.formatted(nil))
                }
            }
            .sfCard(radius: Theme.Radius.button, padding: Theme.Spacing.m)

            refreshControl
        }
    }

    @ViewBuilder private var refreshControl: some View {
        if model.canRefreshCatalog {
            Button {
                Task { await model.refreshCatalog() }
            } label: {
                HStack(spacing: Theme.Spacing.s) {
                    if model.refreshState == .running {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .accessibilityHidden(true)
                    }
                    Text(model.refreshState == .running ? SettingsWording.refreshRunning : Wording.Settings.refresh)
                }
            }
            .buttonStyle(.secondaryFullWidth)
            .disabled(model.refreshState == .running)
            .accessibilityIdentifier("settings.refresh")

            if let status = refreshStatusText {
                Text(status)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } else {
            Label {
                Text(Wording.Settings.refreshUnavailable)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "arrow.clockwise")
                    .accessibilityHidden(true)
            }
            .font(Typo.secondary)
            .foregroundStyle(Palette.inkSecondary)
            .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.tap, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settings.refreshUnavailable")
        }
    }

    private var deleteGroup: some View {
        SettingsGroup(title: nil, footer: Wording.Settings.deleteAllFooter) {
            Button(role: .destructive) {
                isDeleteConfirmationPresented = true
            } label: {
                HStack(spacing: Theme.Spacing.s) {
                    if isDeleting {
                        ProgressView()
                    } else {
                        Image(systemName: "trash")
                            .accessibilityHidden(true)
                    }
                    Text(Wording.Settings.deleteAll)
                }
            }
            .buttonStyle(.secondaryFullWidth)
            .disabled(isDeleting)
            .accessibilityIdentifier("settings.deleteAll")
        }
    }

    // MARK: Actions and helpers

    /// Die anderen fiktiven Beispiele (ohne das gerade gezeigte).
    private var otherExamples: [ExampleProfile] {
        model.examples.filter { $0.id != model.currentExample?.id }
    }

    private var appLockBinding: Binding<Bool> {
        Binding(
            get: { appLock.isEnabled },
            set: { newValue in
                Task { await appLock.setEnabled(newValue) }
            }
        )
    }

    private var messageBinding: Binding<Bool> {
        Binding(
            get: { errorMessage != nil || infoMessage != nil },
            set: { isPresented in
                guard !isPresented else { return }
                errorMessage = nil
                infoMessage = nil
                if closesAfterMessage {
                    closesAfterMessage = false
                    dismiss()
                }
            }
        )
    }

    private var refreshStatusText: String? {
        switch model.refreshState {
        case .idle, .running: nil
        case .upToDate: Wording.Settings.refreshUpToDate
        case .updated: Wording.Settings.refreshUpdated
        case .failed(let message): message
        }
    }

    private func startExport() {
        isExporting = true
        Task {
            do {
                export = try await model.exportProfile()
            } catch {
                errorMessage = Wording.Errors.exportFailed
            }
            isExporting = false
        }
    }

    private func deleteAll() {
        isDeleting = true
        Task {
            let deleted = await model.deleteAllData()
            isDeleting = false
            if deleted {
                dismiss()
            } else {
                errorMessage = Wording.Errors.deleteFailed
            }
        }
    }

    static func sourceDescription(_ catalog: CatalogSnapshot) -> String {
        switch catalog.source {
        case .bundled: Wording.Settings.sourceBundled
        case .cached: Wording.Settings.sourceCached
        case .downloaded: Wording.Settings.sourceDownloaded
        }
    }
}

// MARK: - Building blocks

/// Gruppe der Einstellungen: Überschrift (`Typo.cardTitle`, Trait Überschrift), Inhalt, optional ein Hinweis darunter.
private struct SettingsGroup<Content: View>: View {
    let title: String?
    let footer: String?
    private let content: Content

    init(title: String?, footer: String?, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            if let title {
                Text(title)
                    .font(Typo.cardTitle)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
            content
            if let footer {
                Text(footer)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Systemhinweis im Katalog (unvollständig, veraltet) mit Warnsymbol.
private struct SettingsNotice: View {
    let systemImage: String
    let text: String

    var body: some View {
        Label {
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(Palette.warning)
                .accessibilityHidden(true)
        }
        .font(Typo.footnote)
        .foregroundStyle(Palette.ink)
        .padding(.vertical, Theme.Spacing.s)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Pull-to-refresh only when a catalog server is configured.
private struct CatalogRefreshable: ViewModifier {
    let model: AppModel

    func body(content: Content) -> some View {
        if model.canRefreshCatalog {
            content.refreshable { await model.refreshCatalog() }
        } else {
            content
        }
    }
}
