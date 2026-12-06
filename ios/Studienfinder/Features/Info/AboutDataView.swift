//  AboutDataView.swift
//  Studienfinder
//
//  „Über die Daten“: Datenstand, alle Änderungen gegenüber dem Register, gesperrte Studien mit Grund (sie erscheinen
//  nie in den Ergebnissen), Quellen. Optik der Richtung „Weg“: Karten auf der Seitenfläche. ID `aboutData.view`.

import SwiftUI
import Catalog

struct AboutDataView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                SectionCard(title: InfoWording.dataStatusTitle) {
                    InfoValueRow(label: Wording.Settings.dataAsOfLabel, value: Wording.formatted(model.dataAsOf))
                    if let catalog = model.catalog {
                        InfoValueRow(label: Wording.Settings.releaseLabel, value: "\(catalog.manifest.sequence)")
                        InfoValueRow(label: InfoWording.trialsInCatalog, value: "\(catalog.trials.count)")
                        InfoValueRow(label: InfoWording.generatedAt, value: Wording.formattedISO(catalog.manifest.generatedAt))
                        InfoValueRow(label: Wording.Settings.validUntilLabel, value: Wording.formattedISO(catalog.manifest.expiresAt))
                    }
                }

                SectionCard(title: InfoWording.changesTitle, footer: InfoWording.changesFooter) {
                    BulletRow(text: InfoWording.changeSelection)
                    BulletRow(text: InfoWording.changeUnified)
                    BulletRow(text: InfoWording.changeAI)
                    BulletRow(text: InfoWording.changeUnchanged)
                    BulletRow(text: InfoWording.changeComputed)
                }

                SectionCard(title: InfoWording.suppressedTitle, footer: InfoWording.suppressedFooter) {
                    if model.suppressedTrials.isEmpty {
                        Text(InfoWording.suppressedNone)
                            .font(Typo.secondary)
                            .foregroundStyle(Palette.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        ForEach(model.suppressedTrials, id: \.nctId) { trial in
                            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                                Text(trial.nctId)
                                    .font(Typo.cardTitle.monospaced())
                                    .foregroundStyle(Palette.ink)
                                InfoParagraph(trial.reasonDe)
                                if let url = ExternalLinks.registry(nctId: trial.nctId) {
                                    Link(destination: url) {
                                        Label(InfoWording.openInRegistry, systemImage: "arrow.up.right.square")
                                    }
                                    .buttonStyle(.textLinkSmall)
                                }
                            }
                        }
                    }
                }

                if let sources = model.catalog?.manifest.sources, !sources.isEmpty {
                    SectionCard(title: InfoWording.sourcesTitle) {
                        ForEach(sources.indices, id: \.self) { index in
                            let source = sources[index]
                            if let retrievedAt = source.retrievedAt {
                                InfoValueRow(label: source.name, value: InfoWording.retrievedAt(Wording.formattedISO(retrievedAt)))
                            } else {
                                InfoParagraph(source.name)
                            }
                        }
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Palette.page)
        .accessibilityIdentifier("aboutData.view")
        .navigationTitle(Wording.Info.aboutData)
        .navigationBarTitleDisplayMode(.inline)
    }
}
