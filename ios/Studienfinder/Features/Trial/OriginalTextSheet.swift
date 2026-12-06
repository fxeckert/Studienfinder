//  OriginalTextSheet.swift
//  Studienfinder
//
//  „Originaltext“ (Bauplan 6.6, Leitplanken Z. 39): die englischen Registertexte, aus denen die deutschen Kurztexte
//  entstanden sind – Titel im Register, offizieller Titel (wenn anders), Kurzbeschreibung, Erkrankungen laut Register,
//  Registerknopf mit US-Hinweis und bei KI-Text der Hinweis, dass Kurztitel und Einzeiler von einer KI stammen.
//  Sheet `.large` mit vollem Pflicht-Banner und FIKTIV-Leiste (bei `.medium` waren zwei FIKTIV-Leisten zu sehen: die
//  des Sheets und die der Studie darüber). ID `originalText.view`.

import StudienfinderCore
import SwiftUI

struct OriginalTextSheet: View {
    let trial: TrialEntry
    let isAIText: Bool

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.s14) {
                    MandatoryNoticeBanner(dataAsOf: model.dataAsOf)
                    if isAIText {
                        ResultsNote(text: ResultsWording.aiOriginNote)
                    }
                    ResultsCard {
                        block(ResultsWording.registryTitleHeading, trial.title)
                        if let official = ResultsFormat.nonEmpty(trial.officialTitle), official != trial.title {
                            block(ResultsWording.officialTitleHeading, official)
                        }
                        if let summary = ResultsFormat.nonEmpty(trial.briefSummary) {
                            block(ResultsWording.briefSummaryHeading, summary)
                        }
                        if !trial.conditions.isEmpty {
                            block(ResultsWording.registryConditionsHeading, trial.conditions.joined(separator: ", "))
                        }
                    }
                    if let url = ExternalLinks.registry(nctId: trial.nctId) {
                        RegistryButton(url: url)
                    }
                }
                .padding(.horizontal, Theme.Spacing.l)
                .padding(.vertical, Theme.Spacing.m)
                .readableContentWidth()
            }
            .accessibilityIdentifier("originalText.view")
            .background(Palette.page)
            .navigationTitle(ResultsWording.originalTextTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(ResultsWording.done) { dismiss() }
                        .accessibilityIdentifier("originalText.done")
                }
            }
            .exampleProfileMarker()
        }
        .presentationDetents([.large])
    }

    private func block(_ heading: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(heading)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
                .accessibilityAddTraits(.isHeader)
            Text(registryEnglish: text)
                .font(Typo.body)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
