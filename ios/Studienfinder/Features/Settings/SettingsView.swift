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
            .catalogRefreshable(model)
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
        RowGroup(title: SettingsWording.exampleSection, footer: SettingsWording.exampleFooter) {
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
        RowGroup(title: Wording.Settings.backupSection, footer: Wording.Settings.backupFooter) {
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

    /// App-Sperre als Zeile in der Form von `ListRowLabel` (Symbol im Kreis, Schalter rechts). Der Hinweis darunter
    /// nennt nur die Methoden, die dieses iPhone hat (Befund gestaltung-einstellungen-appsperre).
    private var protectionGroup: some View {
        RowGroup(title: Wording.Settings.protectionSection, footer: appLockFooter) {
            SettingsToggleRow(title: Wording.Settings.appLock, systemImage: appLockSymbol, isOn: appLockBinding)
                .disabled(deviceSecurity?.hasPasscode != true || appLock.isAuthenticating)
                .accessibilityIdentifier("settings.appLock")

            if let message = appLock.errorMessage {
                Text(message)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var appLockFooter: String {
        if let deviceSecurity, deviceSecurity.hasPasscode {
            SettingsWording.appLockFooter(methods: deviceSecurity.methodDescription)
        } else {
            Wording.Settings.appLockUnavailable
        }
    }

    /// Symbol der Zeile passend zur Methode des Geräts; ohne Biometrie ein Schloss.
    private var appLockSymbol: String {
        guard let biometry = deviceSecurity?.biometry else { return "lock" }
        switch biometry {
        case .faceID: return "faceid"
        case .touchID: return "touchid"
        case .opticID: return "opticid"
        case .none: return "lock"
        }
    }

    private var catalogGroup: some View {
        RowGroup(title: Wording.Settings.dataSection) {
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
            // Karte wie `SectionCard` (Radius card), damit Karten in Info und Einstellungen gleich aussehen.
            .sfCard()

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
        RowGroup(title: nil, footer: Wording.Settings.deleteAllFooter) {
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

/// Zeile mit Schalter in der Form von `ListRowLabel` (Bauplan 2.4): Symbol im Kreis 40 (Fläche card, 1 pt border,
/// Symbol in `Palette.Illustration.stroke`), Titel `Typo.cardTitle`, Schalter rechts; Karte card mit 1 pt border,
/// Radius 18, minHeight 56. Ab AX-Größen steht das Symbol über dem Titel (11.2). Deaktiviert (z. B. ohne Gerätecode)
/// werden Symbol und Titel `disabledLabel`. VoiceOver: ein Schalter mit dem Titel als Label.
/// Bis `ListRowLabel` eine Variante mit Schalter bekommt.
private struct SettingsToggleRow: View {
    let title: String
    let systemImage: String
    @Binding var isOn: Bool

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .callout) private var iconSize: CGFloat = 40

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        Toggle(isOn: $isOn) {
            label
        }
        .tint(Palette.accent)
        .padding(.leading, dynamicTypeSize.isAccessibilitySize ? Theme.Spacing.s14 : Theme.Spacing.s)
        .padding(.trailing, Theme.Spacing.s14)
        .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? Theme.Spacing.s10 : Theme.Spacing.s6)
        .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.listRow, alignment: .leading)
        .background(shape.fill(Palette.card))
        .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
    }

    @ViewBuilder private var label: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Theme.Spacing.s6) {
                icon
                titleText
            }
        } else {
            HStack(spacing: Theme.Spacing.s10) {
                icon
                titleText
            }
        }
    }

    private var titleText: some View {
        Text(title)
            .font(Typo.cardTitle)
            .foregroundStyle(isEnabled ? Palette.ink : Palette.disabledLabel)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Gleicher Kreis wie das Symbol von `ListRowLabel`.
    private var icon: some View {
        let size = min(iconSize, 56)
        return ZStack {
            Circle().fill(Palette.card)
            Circle().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline)
            Image(systemName: systemImage)
                .font(.system(size: size * 0.45, weight: .semibold))
                .foregroundStyle(isEnabled ? Palette.Illustration.stroke : Palette.disabledLabel)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
