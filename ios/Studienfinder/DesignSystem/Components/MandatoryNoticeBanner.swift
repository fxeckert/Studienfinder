//  MandatoryNoticeBanner.swift
//  Studienfinder
//
//  Pflicht-Banner auf jeder Ergebnis- und Detailseite (Bauplan 2.4, 6.0, A2) und das Sheet mit allen Pflichthinweisen
//  (6.1). Titel „Die Eignung prüft nur das Studienzentrum“ und Unterzeile „Stand: … · Von KI aufbereitet – maßgeblich
//  ist der Originaltext“ stehen immer vollständig da; es gibt keine Kompaktvariante (Spec §1, Zweckbestimmung §5).
//  Tippen öffnet `MandatoryNoticeSheet` mit dem vollen Pflichttext, „Wie die App vorgeht“ und „Fehler melden“.
//  Ab AX-Größen (Bauplan 11.2) steht das Zentrums-Symbol mit dem Info-Symbol in einer eigenen Zeile über dem Text,
//  damit Titel und Unterzeile die volle Breite bekommen und nicht Wort für Wort umbrechen.

import SwiftUI
import UIKit
import StudienfinderCore

struct MandatoryNoticeBanner: View {
    let dataAsOf: CalendarDate?

    @State private var isSheetPresented = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var infoSize: CGFloat = 18

    init(dataAsOf: CalendarDate?) {
        self.dataAsOf = dataAsOf
    }

    var body: some View {
        Button {
            isSheetPresented = true
        } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    // Symbol über dem Text: Titel und Unterzeile bekommen die volle Breite.
                    VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                        HStack(spacing: Theme.Spacing.s10) {
                            CenterBadge()
                                .frame(width: 28, height: 28)
                            Spacer(minLength: 0)
                            infoSymbol
                        }
                        texts
                    }
                    .padding(.vertical, Theme.Spacing.s10)
                } else {
                    HStack(spacing: Theme.Spacing.s10) {
                        CenterBadge()
                            .frame(width: 28, height: 28)
                        texts
                        infoSymbol
                    }
                    .padding(.vertical, Theme.Spacing.s6)
                }
            }
            .padding(.horizontal, Theme.Spacing.m)
            .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.primary, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Theme.Radius.bar).fill(Palette.sand))
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.bar))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Wording.Notice.accessibilityLabel(dataAsOf))
        .accessibilityHint(Wording.Notice.accessibilityHint)
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("notice.mandatory")
        .sheet(isPresented: $isSheetPresented) {
            MandatoryNoticeSheet(dataAsOf: dataAsOf)
        }
    }

    private var texts: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            Text(Wording.Notice.title)
                .font(Typo.bannerTitle)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(Wording.Notice.subtitle(dataAsOf))
                .font(Typo.footnote)
                .foregroundStyle(Palette.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
    }

    private var infoSymbol: some View {
        Image(systemName: "info.circle")
            .font(.system(size: infoSize, weight: .semibold))
            .foregroundStyle(Palette.ink)
            .accessibilityHidden(true)
    }
}

/// Alle Pflichthinweise einen Tipp vom Banner entfernt (Bauplan 6.1). Holt das Modell aus der Umgebung.
struct MandatoryNoticeSheet: View {
    let dataAsOf: CalendarDate?

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var mailUnavailable = false
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 28

    init(dataAsOf: CalendarDate?) {
        self.dataAsOf = dataAsOf
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    row(systemImage: "building.2.fill", text: Wording.Notice.eligibility)
                    row(systemImage: "sparkles", text: Wording.Notice.ai)
                    row(systemImage: "exclamationmark.bubble", text: Wording.Notice.error)
                    row(systemImage: "calendar", text: Wording.Notice.source(dataAsOf))
                    row(systemImage: "cross.case", text: Wording.Notice.noMedicalDevice)
                }
                .listRowBackground(Palette.card)

                Section {
                    NavigationLink {
                        MethodologyView(model: model)
                    } label: {
                        Text(Wording.Notice.methodology)
                            .font(Typo.cardTitle)
                            .foregroundStyle(Palette.accent)
                    }
                    .accessibilityIdentifier("notice.methodology")

                    Button {
                        reportProblem()
                    } label: {
                        Text(Wording.Notice.reportProblem)
                            .font(Typo.cardTitle)
                            .foregroundStyle(Palette.accent)
                            .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.tap, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("notice.reportProblem")
                }
                .listRowBackground(Palette.card)
            }
            .scrollContentBackground(.hidden)
            // Ohne den Standardrand einer gruppierten Liste über dem ersten Abschnitt: Sonst klaffte zwischen Titel
            // und erstem Hinweis eine große Lücke (Screenshot 24, Korrektur darstellungsreste).
            .contentMargins(.top, Theme.Spacing.s, for: .scrollContent)
            .listSectionSpacing(.compact)
            .background(Palette.page)
            .navigationTitle(Wording.Notice.sheetTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Wording.Notice.done) { dismiss() }
                        .accessibilityIdentifier("notice.done")
                }
            }
            .alert(Wording.App.alertTitle, isPresented: $mailUnavailable) {
                Button(Wording.App.ok, role: .cancel) {}
            } message: {
                Text(Wording.Info.mailUnavailable)
            }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("notice.sheet")
    }

    private func row(systemImage: String, text: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Spacing.m) {
            Image(systemName: systemImage)
                .font(.system(size: iconSize * 0.7, weight: .semibold))
                .foregroundStyle(Palette.accent)
                .frame(width: iconSize, height: iconSize)
                .accessibilityHidden(true)
            Text(text)
                .font(Typo.body)
                .lineSpacing(Typo.bodyLineSpacing)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
    }

    /// E-Mail-Vorlage ohne Profildaten, wie im Info-Tab (`ProblemReport`).
    private func reportProblem() {
        let release = model.catalog.map { "\($0.manifest.sequence)" }
        guard let url = ProblemReport.mailtoURL(
            appVersion: AppVersion.display,
            systemVersion: UIDevice.current.systemVersion,
            dataAsOf: Wording.formatted(dataAsOf),
            release: release
        ) else {
            mailUnavailable = true
            return
        }
        openURL(url) { accepted in
            if !accepted { mailUnavailable = true }
        }
    }
}
