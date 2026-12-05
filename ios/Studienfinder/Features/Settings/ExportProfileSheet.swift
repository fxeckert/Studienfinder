//  ExportProfileSheet.swift
//  Studienfinder
//
//  Shows the recovery code of a fresh encrypted export in large type and offers the file via share sheet
//  (ShareLink) or directly to the Files app (fileExporter). The code is never copied to the pasteboard and
//  never stored; the temporary file is removed when the sheet closes (AppModel.discardExport()).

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
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 40

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    Image(systemName: "key.horizontal")
                        .font(.system(size: iconSize))
                        .foregroundStyle(.tint)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                        Text(Wording.Settings.recoveryCodeTitle)
                            .font(.title2.weight(.semibold))
                            .accessibilityAddTraits(.isHeader)
                        Text(export.recoveryCode)
                            .font(.system(.title, design: .monospaced).weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .cardStyle()
                            .accessibilityLabel(Self.spelledOut(export.recoveryCode))
                            .accessibilityIdentifier("export.recoveryCode")
                        Label {
                            Text(Wording.Settings.recoveryCodeHint)
                                .fixedSize(horizontal: false, vertical: true)
                        } icon: {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(Theme.Colors.warning)
                                .accessibilityHidden(true)
                        }
                        .font(.body)
                    }

                    VStack(spacing: Theme.Spacing.m) {
                        ShareLink(item: export.fileURL) {
                            Label(Wording.Settings.shareFile, systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.primaryAction)

                        Button {
                            isFileExporterPresented = true
                        } label: {
                            Label(Wording.Settings.saveToFiles, systemImage: "folder")
                        }
                        .buttonStyle(.secondaryAction)
                    }

                    if let resultMessage {
                        Text(resultMessage)
                            .font(.callout)
                            .foregroundStyle(Theme.Colors.secondaryText)
                    }

                    Text(Wording.Settings.backupFooter)
                        .font(.footnote)
                        .foregroundStyle(Theme.Colors.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Theme.Spacing.xl)
                .readableContentWidth()
            }
            .background(Theme.Colors.groupedBackground)
            .navigationTitle(Wording.Settings.export)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Wording.Settings.done) { dismiss() }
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
