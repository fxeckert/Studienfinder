//  SettingsView.swift
//  Studienfinder
//
//  Settings (spec 5.7): export / import, app lock, data status and refresh, "Alle Daten löschen",
//  warning when no device passcode is set. Presented as a sheet by RootView.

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
    @State private var isDeleteConfirmationPresented = false
    @State private var isDeleting = false
    @State private var errorMessage: String?
    @State private var infoMessage: String?

    var body: some View {
        NavigationStack {
            List {
                if deviceSecurity?.hasPasscode == false {
                    passcodeWarningSection
                }
                backupSection
                protectionSection
                catalogSection
                deleteSection
            }
            .navigationTitle(Wording.Settings.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Wording.Settings.done) { dismiss() }
                        .accessibilityIdentifier("settings.done")
                }
            }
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
            }
            .alert(Wording.Settings.deleteAllTitle, isPresented: $isDeleteConfirmationPresented) {
                Button("Abbrechen", role: .cancel) {}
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

    // MARK: Sections

    private var passcodeWarningSection: some View {
        Section {
            Label {
                VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                    Text(Wording.Settings.noPasscodeTitle)
                        .font(.headline)
                    Text(Wording.Settings.noPasscodeBody)
                        .font(.subheadline)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            } icon: {
                Image(systemName: "exclamationmark.lock.fill")
                    .foregroundStyle(Theme.Colors.warning)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settings.noPasscodeWarning")
        }
    }

    private var backupSection: some View {
        Section {
            Button(action: startExport) {
                HStack {
                    Label(Wording.Settings.export, systemImage: "square.and.arrow.up")
                    if isExporting {
                        Spacer()
                        ProgressView()
                    }
                }
                .minimumTapTarget()
            }
            .disabled(model.state == nil || isExporting || model.profileUnreadable)
            .accessibilityIdentifier("settings.export")

            Button {
                isImportPresented = true
            } label: {
                Label(Wording.Settings.importBackup, systemImage: "square.and.arrow.down")
                    .minimumTapTarget()
            }
            .accessibilityIdentifier("settings.import")
        } header: {
            Text(Wording.Settings.backupSection)
        } footer: {
            Text(Wording.Settings.backupFooter)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
    }

    private var protectionSection: some View {
        Section {
            Toggle(isOn: appLockBinding) {
                Label(Wording.Settings.appLock, systemImage: "faceid")
            }
            .disabled(deviceSecurity?.hasPasscode != true || appLock.isAuthenticating)
            .minimumTapTarget()
            .accessibilityIdentifier("settings.appLock")

            if let message = appLock.errorMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.warning)
            }
        } header: {
            Text(Wording.Settings.protectionSection)
        } footer: {
            Group {
                if let deviceSecurity, deviceSecurity.hasPasscode {
                    Text("\(Wording.Settings.appLockFooter) Verfügbar: \(deviceSecurity.methodDescription).")
                } else {
                    Text(Wording.Settings.appLockUnavailable)
                }
            }
            .foregroundStyle(Theme.Colors.secondaryText)
        }
    }

    @ViewBuilder private var catalogSection: some View {
        Section {
            if let catalog = model.catalog {
                LabeledContent(Wording.Settings.dataAsOfLabel, value: Wording.formatted(catalog.dataAsOf))
                LabeledContent(Wording.Settings.releaseLabel, value: "\(catalog.manifest.sequence)")
                LabeledContent(Wording.Settings.trialCountLabel, value: "\(catalog.trials.count)")
                LabeledContent(Wording.Settings.sourceLabel, value: Self.sourceDescription(catalog))
                LabeledContent(Wording.Settings.validUntilLabel, value: Wording.formattedISO(catalog.manifest.expiresAt))
                if !catalog.isComplete {
                    Label {
                        Text(Wording.Settings.incompleteMessage(missingTrials: catalog.missingTrialCount))
                    } icon: {
                        Image(systemName: "exclamationmark.triangle")
                            .foregroundStyle(Theme.Colors.warning)
                            .accessibilityHidden(true)
                    }
                    .font(.footnote)
                }
                if catalog.isExpired {
                    Label {
                        Text(Wording.Settings.expiredWarning)
                    } icon: {
                        Image(systemName: "clock.badge.exclamationmark")
                            .foregroundStyle(Theme.Colors.warning)
                            .accessibilityHidden(true)
                    }
                    .font(.footnote)
                }
            } else {
                LabeledContent(Wording.Settings.dataAsOfLabel, value: Wording.formatted(nil))
            }

            if model.canRefreshCatalog {
                Button {
                    Task { await model.refreshCatalog() }
                } label: {
                    HStack {
                        Label(Wording.Settings.refresh, systemImage: "arrow.clockwise")
                        if model.refreshState == .running {
                            Spacer()
                            ProgressView()
                        }
                    }
                    .minimumTapTarget()
                }
                .disabled(model.refreshState == .running)
                .accessibilityIdentifier("settings.refresh")

                if let status = refreshStatusText {
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.secondaryText)
                }
            } else {
                Label {
                    Text(Wording.Settings.refreshUnavailable)
                } icon: {
                    Image(systemName: "arrow.clockwise")
                        .accessibilityHidden(true)
                }
                .foregroundStyle(Theme.Colors.secondaryText)
                .accessibilityIdentifier("settings.refreshUnavailable")
            }
        } header: {
            Text(Wording.Settings.dataSection)
        }
    }

    private var deleteSection: some View {
        Section {
            Button(role: .destructive) {
                isDeleteConfirmationPresented = true
            } label: {
                HStack {
                    Label(Wording.Settings.deleteAll, systemImage: "trash")
                    if isDeleting {
                        Spacer()
                        ProgressView()
                    }
                }
                .minimumTapTarget()
            }
            .disabled(isDeleting)
            .accessibilityIdentifier("settings.deleteAll")
        } footer: {
            Text(Wording.Settings.deleteAllFooter)
                .foregroundStyle(Theme.Colors.secondaryText)
        }
    }

    // MARK: Actions and helpers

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
                if !isPresented {
                    errorMessage = nil
                    infoMessage = nil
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
