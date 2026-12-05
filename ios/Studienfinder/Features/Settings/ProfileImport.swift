//  ProfileImport.swift
//  Studienfinder
//
//  Restore flow, used by Settings and the onboarding: pick a `.studienfinder` file (fileImporter), enter the
//  recovery code, confirm replacing the current profile, decrypt and save. Optik der Richtung „Weg“ (Bauplan 4.4).
//  IDs: `import.code`, `import.confirm`, `import.error`.

import SwiftUI
import UniformTypeIdentifiers
import ProfileStore

extension View {
    /// Presents the restore flow while `isPresented` is true. `onSuccess` runs after the profile was replaced.
    func profileImport(
        isPresented: Binding<Bool>,
        model: AppModel,
        onSuccess: @escaping @MainActor () -> Void = {}
    ) -> some View {
        modifier(ProfileImportModifier(isPresented: isPresented, model: model, onSuccess: onSuccess))
    }
}

/// A picked backup file, read into memory (small, encrypted; at most `ProfileImportModifier.maximumFileSize`).
struct PendingImportFile: Identifiable {
    let id = UUID()
    let fileName: String
    let data: Data
}

private struct ProfileImportModifier: ViewModifier {
    @Binding var isPresented: Bool
    let model: AppModel
    let onSuccess: @MainActor () -> Void

    @State private var pendingFile: PendingImportFile?
    @State private var errorMessage: String?

    /// Upper bound for a backup file; real backups are a few kilobytes.
    private static let maximumFileSize = 10 * 1024 * 1024

    func body(content: Content) -> some View {
        content
            // `.data` stays allowed: the backup type is not a declared UTI, so a received backup may show up as plain
            // data in Files. Any file is safe to pick – it is size-checked before it is read (see `readBackup`).
            .fileImporter(
                isPresented: $isPresented,
                allowedContentTypes: [.studienfinderBackup, .data],
                allowsMultipleSelection: false
            ) { result in
                handle(result)
            }
            .sheet(item: $pendingFile) { file in
                ImportCodeSheet(file: file, model: model, onSuccess: onSuccess)
            }
            .alert(
                Wording.App.alertTitle,
                isPresented: Binding(
                    get: { errorMessage != nil },
                    set: { if !$0 { errorMessage = nil } }
                ),
                presenting: errorMessage
            ) { _ in
                Button(Wording.App.ok, role: .cancel) {}
            } message: { message in
                Text(message)
            }
    }

    private func handle(_ result: Result<[URL], any Error>) {
        guard case .success(let urls) = result, let url = urls.first else {
            if case .failure = result { errorMessage = Wording.Errors.importFileUnreadable }
            return
        }
        Task {
            guard let data = await Self.readBackup(at: url, limit: Self.maximumFileSize) else {
                errorMessage = Wording.Errors.importFileUnreadable
                return
            }
            pendingFile = PendingImportFile(fileName: url.lastPathComponent, data: data)
        }
    }

    /// Reads a picked file off the main actor, never more than `limit` bytes: a huge file (video, disk image) is
    /// rejected by its size before it is read, and the read itself stops after `limit + 1` bytes in case the size
    /// is unknown or wrong. `nil` = unreadable, empty or too large.
    nonisolated private static func readBackup(at url: URL, limit: Int) async -> Data? {
        await Task.detached(priority: .userInitiated) { () -> Data? in
            let didAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didAccess { url.stopAccessingSecurityScopedResource() }
            }
            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > limit {
                return nil
            }
            guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
            defer { try? handle.close() }
            guard let data = try? handle.read(upToCount: limit + 1), !data.isEmpty, data.count <= limit else {
                return nil
            }
            return data
        }.value
    }
}

// MARK: - Recovery code entry

private struct ImportCodeSheet: View {
    let file: PendingImportFile
    let model: AppModel
    let onSuccess: @MainActor () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var isWorking = false
    @State private var errorMessage: String?
    @State private var isReplaceConfirmationPresented = false
    @FocusState private var isCodeFocused: Bool

    /// The store accepts any case, spaces and hyphens; we only check the form before enabling the button.
    private var isCodeWellFormed: Bool {
        RecoveryCode.isWellFormed(code)
    }

    /// Replacing an own profile needs a confirmation; an example profile is replaced without asking.
    private var needsReplaceConfirmation: Bool {
        model.state != nil && !model.isExampleProfile
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent {
                        Text(file.fileName)
                            .font(Typo.meta)
                            .foregroundStyle(Palette.ink)
                    } label: {
                        Text(SettingsWording.importFileLabel)
                            .font(Typo.secondary)
                            .foregroundStyle(Palette.inkSecondary)
                    }
                    .listRowBackground(Palette.card)
                }

                Section {
                    TextField("ABCD-EFGH-IJKL-MNOP-QRST-UVWX-YZ", text: $code, axis: .vertical)
                        .font(.system(.title3, design: .monospaced))
                        .foregroundStyle(Palette.ink)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .keyboardType(.asciiCapable)
                        .focused($isCodeFocused)
                        .submitLabel(.done)
                        .frame(minHeight: Theme.MinHeight.tap)
                        .accessibilityLabel(Wording.Settings.importCodeTitle)
                        .accessibilityIdentifier("import.code")
                        .onChange(of: code) { _, newValue in
                            // Groups of four with hyphens while typing (normalises case and look-alikes).
                            let formatted = RecoveryCode.formatted(newValue)
                            if formatted != newValue { code = formatted }
                        }
                        .listRowBackground(Palette.card)
                } header: {
                    Text(Wording.Settings.importCodeTitle)
                        .font(Typo.cardTitle)
                        .foregroundStyle(Palette.ink)
                        .textCase(nil)
                } footer: {
                    Text(Wording.Settings.importCodeHint)
                        .font(Typo.footnote)
                        .foregroundStyle(Palette.inkSecondary)
                }

                if needsReplaceConfirmation {
                    Section {
                        notice(Wording.Settings.importReplaceWarning, systemImage: "exclamationmark.triangle.fill")
                            .listRowBackground(Palette.sand)
                    }
                }

                if let errorMessage {
                    Section {
                        notice(errorMessage, systemImage: "xmark.octagon.fill")
                            .accessibilityIdentifier("import.error")
                            .listRowBackground(Palette.sand)
                    }
                }

                Section {
                    Button {
                        if needsReplaceConfirmation {
                            isReplaceConfirmationPresented = true
                        } else {
                            performImport()
                        }
                    } label: {
                        HStack(spacing: Theme.Spacing.s) {
                            if isWorking {
                                ProgressView()
                            }
                            Text(Wording.Settings.importConfirm)
                        }
                    }
                    .buttonStyle(.primary)
                    .disabled(!isCodeWellFormed || isWorking)
                    .accessibilityIdentifier("import.confirm")
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.page)
            .navigationTitle(Wording.Settings.importBackup)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(SettingsWording.cancel) { dismiss() }
                        .disabled(isWorking)
                }
            }
            .onAppear { isCodeFocused = true }
            .alert(Wording.Settings.importBackup, isPresented: $isReplaceConfirmationPresented) {
                Button(SettingsWording.cancel, role: .cancel) {}
                Button(Wording.Settings.importConfirm, role: .destructive) { performImport() }
            } message: {
                Text(Wording.Settings.importReplaceWarning)
            }
        }
        .interactiveDismissDisabled(isWorking)
    }

    /// Hinweis mit Warnsymbol (Ersetzen des Profils, Fehler beim Import).
    private func notice(_ text: String, systemImage: String) -> some View {
        Label {
            Text(text)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(Palette.warning)
                .accessibilityHidden(true)
        }
        .font(Typo.secondary)
        .foregroundStyle(Palette.ink)
        .accessibilityElement(children: .combine)
    }

    private func performImport() {
        isWorking = true
        errorMessage = nil
        let recoveryCode = code
        Task {
            do {
                try await model.importProfile(file.data, recoveryCode: recoveryCode)
                isWorking = false
                onSuccess()
                dismiss()
            } catch {
                isWorking = false
                errorMessage = AppModel.describe(error)
            }
        }
    }
}
