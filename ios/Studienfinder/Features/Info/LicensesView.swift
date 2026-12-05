//  LicensesView.swift
//  Studienfinder
//
//  "Quellen und Lizenzen": the NOTICE text shipped with the signed catalog, plus the app's own statement.
//  NOTICE.txt is hard-wrapped plain text; it is reflowed lightly so it stays readable at large text sizes.
//  Optik der Richtung „Weg“ (Karte auf der Seitenfläche, `Typo`). ID `licenses.view`.

import SwiftUI

struct LicensesView: View {
    let model: AppModel
    @ScaledMetric(relativeTo: .callout) private var indentUnit: CGFloat = 4

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                if let notice = model.catalog?.noticeText, !notice.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                        ForEach(NoticeText.lines(from: notice)) { line in
                            row(line)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .sfCard(radius: Theme.Radius.button, padding: Theme.Spacing.l)
                } else {
                    Text(InfoWording.noticeUnavailable)
                        .font(Typo.secondary)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                InfoCard(title: InfoWording.softwareTitle) {
                    InfoParagraph(InfoWording.softwareText)
                }
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Palette.page)
        .accessibilityIdentifier("licenses.view")
        .navigationTitle(Wording.Info.licenses)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func row(_ line: NoticeText.Line) -> some View {
        switch line.kind {
        case .blank:
            Color.clear
                .frame(height: Theme.Spacing.s)
                .accessibilityHidden(true)
        case .title:
            Text(line.text)
                .font(Typo.button)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        case .section:
            Text(line.text)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Theme.Spacing.xs)
                .accessibilityAddTraits(.isHeader)
        case .bullet:
            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.s) {
                Text("–")
                    .accessibilityHidden(true)
                Text(line.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(Typo.secondary)
            .foregroundStyle(Palette.ink)
            .padding(.leading, CGFloat(line.indent) * indentUnit)
        case .text:
            Text(line.text)
                .font(Typo.secondary)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.leading, CGFloat(line.indent) * indentUnit)
        }
    }
}

/// Light parser for NOTICE.txt: drops "====" underlines, marks the title and numbered sections, and joins
/// hard-wrapped lines: continuation lines of list items ("   - text …\n     more text") and plain lines that
/// follow a long line (the file is wrapped at about 100 columns) at the same indentation.
enum NoticeText {
    struct Line: Identifiable, Equatable {
        enum Kind: Equatable {
            case blank, title, section, bullet, text
        }

        let id: Int
        var text: String
        let indent: Int
        let kind: Kind
    }

    static func lines(from notice: String) -> [Line] {
        /// Lines at least this long were wrapped by the generator; a following plain line continues them.
        let wrapLength = 85
        var result: [Line] = []
        /// Text column of the current list item, for joining its continuation lines.
        var bulletColumn: Int?
        /// Raw length of the last line if it was plain text (nil otherwise).
        var lastPlainLength: Int?

        for raw in notice.components(separatedBy: .newlines) {
            let trimmed = raw.trimmingCharacters(in: .whitespaces)
            let indent = raw.prefix { $0 == " " }.count
            let previous = result.last

            if trimmed.isEmpty {
                bulletColumn = nil
                lastPlainLength = nil
                result.append(Line(id: result.count, text: "", indent: 0, kind: .blank))
            } else if trimmed.count >= 3, trimmed.allSatisfy({ $0 == "=" || $0 == "-" }), let last = previous {
                // Underline ("=====") turns the previous line into the title.
                result[result.count - 1] = Line(id: last.id, text: last.text, indent: 0, kind: .title)
                lastPlainLength = nil
            } else if let column = bulletColumn, indent == column, previous?.kind == .bullet {
                result[result.count - 1].text += " " + trimmed
            } else if trimmed.hasPrefix("- ") {
                bulletColumn = indent + 2
                lastPlainLength = nil
                result.append(Line(id: result.count, text: String(trimmed.dropFirst(2)), indent: indent, kind: .bullet))
            } else if let length = lastPlainLength, length >= wrapLength, let last = previous,
                      last.kind == .text || last.kind == .section, last.indent == indent {
                result[result.count - 1].text += " " + trimmed
                lastPlainLength = raw.count
            } else {
                bulletColumn = nil
                lastPlainLength = raw.count
                let isSection = indent == 0 && trimmed.first?.isNumber == true && trimmed.contains(". ")
                result.append(Line(id: result.count, text: trimmed, indent: indent, kind: isSection ? .section : .text))
            }
        }
        return result
    }
}
