//  ExportProfileSheet.swift
//  Studienfinder
//
//  Shows the recovery code of a fresh encrypted export in large type and offers the file via share sheet
//  (ShareLink) or directly to the Files app (fileExporter). The code is never copied to the pasteboard and
//  never stored; the temporary file is removed when the sheet closes (AppModel.discardExport()).
//  Optik der Richtung „Weg“ (Bauplan 4.4). IDs: `export.recoveryCode`, `export.done`.

import SwiftUI
import UniformTypeIdentifiers
import ProfileStore

extension UTType {
    /// Encrypted profile backup (`.studienfinder`). Dynamic type, no Info.plist declaration needed.
    static let studienfinderBackup = UTType(filenameExtension: ProfileStore.exportFileExtension, conformingTo: .data) ?? .data
}

/// Wrapper so `fileExporter` can write the encrypted export.
struct ProfileBackupDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.studienfinderBackup] }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        guard let contents = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = contents
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct ExportProfileSheet: View {
    let export: ProfileExport
    @Environment(\.dismiss) private var dismiss
    @State private var isFileExporterPresented = false
    @State private var resultMessage: String?
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 56

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    Image(systemName: "key.horizontal.fill")
                        .font(.system(size: min(iconSize, 96) * 0.45, weight: .semibold))
                        .foregroundStyle(Palette.accent)
                        .frame(width: min(iconSize, 96), height: min(iconSize, 96))
                        .background(Circle().fill(Palette.pictoTile))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        Text(Wording.Settings.recoveryCodeTitle)
                            .font(Typo.question)
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                        Text(export.recoveryCode)
                            .font(.system(.title, design: .monospaced).weight(.semibold))
                            .foregroundStyle(Palette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .sfCard(radius: Theme.Radius.button, padding: Theme.Spacing.l)
                            .accessibilityLabel(Self.spelledOut(export.recoveryCode))
                            .accessibilityIdentifier("export.recoveryCode")
                        Label {
                            Text(Wording.Settings.recoveryCodeHint)
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Palette.warning)
                                .accessibilityHidden(true)
                        }
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.ink)
                        .padding(Theme.Spacing.m)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: Theme.Radius.bar).fill(Palette.sand))
                        .accessibilityElement(children: .combine)
                    }

                    VStack(spacing: Theme.Spacing.m) {
                        ShareLink(item: export.fileURL) {
                            Label(Wording.Settings.shareFile, systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.primary)

                        Button {
                            isFileExporterPresented = true
                        } label: {
                            Label(Wording.Settings.saveToFiles, systemImage: "folder")
                        }
                        .buttonStyle(.secondaryFullWidth)
                    }

                    if let resultMessage {
                        Text(resultMessage)
                            .font(Typo.secondary)
                            .foregroundStyle(Palette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Text(Wording.Settings.backupFooter)
                        .font(Typo.footnote)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Theme.Spacing.l)
                .readableContentWidth()
            }
            .background(Palette.page)
            .navigationTitle(Wording.Settings.export)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Wording.Settings.done) { dismiss() }
                        .accessibilityIdentifier("export.done")
                }
            }
            .fileExporter(
                isPresented: $isFileExporterPresented,
                document: ProfileBackupDocument(data: export.data),
                contentType: .studienfinderBackup,
                defaultFilename: export.fileURL.deletingPathExtension().lastPathComponent
            ) { result in
                switch result {
                case .success:
                    resultMessage = Wording.Settings.exportSaved
                case .failure:
                    resultMessage = Wording.Errors.exportFailed
                }
            }
        }
        .interactiveDismissDisabled()
    }

    /// "A B C D, E F G H, …" so VoiceOver spells the code character by character.
    static func spelledOut(_ code: String) -> String {
        code
            .split(whereSeparator: { $0 == "-" || $0 == " " })
            .map { group in group.map(String.init).joined(separator: " ") }
            .joined(separator: ", ")
    }
}
