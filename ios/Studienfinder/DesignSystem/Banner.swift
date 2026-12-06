//  Banner.swift
//  Studienfinder
//
//  Information banners: catalog notices (`manifest.notices`), app_status "degraded" and expired data.
//  These are visible features of the catalog (App Review guideline 2.5.2), never hidden switches.
//
//  Optisch klar vom Pflicht-Banner (`MandatoryNoticeBanner`, sand) getrennt: Katalog-Hinweise stehen immer auf card
//  mit 1 pt border und einem Symbol auf einem tile-Kreis (Warnung: Dreieck in `warning`, Hinweis: „i“ in accent).
//  Kein Text wird abgeschnitten (Bauplan 11.1, 11.4 Nr. 1): Titel und Nachricht wachsen mit Dynamic Type. Das Banner
//  zeigt die kurze Zeile (`shortMessage`, ohne das Datum, das schon im Pflicht-Banner steht), „Details“ zeigt alle
//  Einträge mit vollem Text, „Hinweise ausblenden“ blendet den Kasten für diese Sitzung aus.

import SwiftUI
import Catalog

/// One banner entry.
struct BannerItem: Identifiable, Hashable, Sendable {
    enum Kind: Hashable, Sendable {
        case info
        case warning

        var systemImage: String {
            switch self {
            case .info: "info.circle.fill"
            case .warning: "exclamationmark.triangle.fill"
            }
        }

        var color: Color {
            switch self {
            case .info: Theme.Colors.info
            case .warning: Theme.Colors.warning
            }
        }

        /// Surface of the banner: always card, so a catalog banner never looks like the sand-coloured mandatory
        /// notice right above it; the kind is carried by symbol and text.
        var surface: Color {
            Palette.card
        }

        /// Disc behind the symbol: tile for both kinds (no yellow, unlike the mandatory notice); warning on tile
        /// 5,26:1 light / 7,37:1 dark, accent on tile 6,26:1 / 6,81:1.
        var symbolBackground: Color {
            Palette.tile
        }

        var accessibilityPrefix: String {
            switch self {
            case .info: "Hinweis"
            case .warning: "Warnung"
            }
        }
    }

    let id: String
    let title: String
    /// Full text (NoticesSheet „Details“, VoiceOver).
    let message: String
    /// Short line for the compact banner above the results; nil = the full text is short enough.
    let shortMessage: String?
    let kind: Kind

    init(id: String, title: String, message: String, shortMessage: String? = nil, kind: Kind) {
        self.id = id
        self.title = title
        self.message = message
        self.shortMessage = shortMessage
        self.kind = kind
    }
}

/// A single banner row: symbol + title + text (never colour alone). Nothing is truncated: title and text wrap and grow
/// with Dynamic Type. `compact` shows `shortMessage` (if any) instead of the full text; VoiceOver always reads the full
/// text.
struct NoticeBanner: View {
    let item: BannerItem
    var compact = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var symbolSize: CGFloat = 28

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Spacing.s))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Spacing.m))
        layout {
            ZStack {
                Circle().fill(item.kind.symbolBackground)
                Image(systemName: item.kind.systemImage)
                    .font(.system(size: min(symbolSize, 44) * 0.5, weight: .semibold))
                    .foregroundStyle(item.kind.color)
            }
            .frame(width: min(symbolSize, 44), height: min(symbolSize, 44))
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(item.title)
                    .font(Typo.bannerTitle)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if !visibleMessage.isEmpty {
                    Text(visibleMessage)
                        .font(Typo.footnote)
                        .foregroundStyle(Palette.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.kind.accessibilityPrefix): \(item.title). \(item.message)")
    }

    private var visibleMessage: String {
        compact ? (item.shortMessage ?? item.message) : item.message
    }
}

/// Banner box at the top of the scroll content of Entdecken and Merkliste (below the mandatory notice): rounded card
/// surface (radius 16, 1 pt border). Shows the most important entry with its short line; "Details" opens all entries
/// with their full text; "Hinweise ausblenden" hides the box for this session.
struct CatalogBanners: View {
    let model: AppModel
    @State private var isHidden = false
    @State private var isShowingDetails = false

    var body: some View {
        let items = Self.items(for: model)
        if let first = items.first, !isHidden {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                NoticeBanner(item: first, compact: true)
                if items.count > 1 {
                    Text(items.count == 2 ? "1 weiterer Hinweis" : "\(items.count - 1) weitere Hinweise")
                        .font(Typo.footnote)
                        .foregroundStyle(Palette.inkSecondary)
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Theme.Spacing.l) { buttons }
                    VStack(alignment: .leading, spacing: 0) { buttons }
                }
            }
            .padding(.horizontal, Theme.Spacing.m)
            .padding(.top, Theme.Spacing.m)
            .padding(.bottom, Theme.Spacing.xs)
            .background(first.kind.surface, in: RoundedRectangle(cornerRadius: Theme.Radius.bar))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.Radius.bar)
                    .strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline)
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.s)
            .background(Palette.page)
            .sheet(isPresented: $isShowingDetails) {
                NoticesSheet(items: items)
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        Button(Wording.App.details) { isShowingDetails = true }
            .minimumTapTarget()
            .accessibilityLabel(Wording.App.detailsAccessibilityLabel)
        Button(Wording.App.hideBanner) { isHidden = true }
            .minimumTapTarget()
    }

    /// Banner entries in order of importance: degraded mode, expired data, catalog notices.
    static func items(for model: AppModel) -> [BannerItem] {
        var items: [BannerItem] = []
        if let message = model.degradedMessage {
            items.append(BannerItem(id: "app-status", title: Wording.App.degradedBannerTitle, message: message, kind: .warning))
        }
        if model.isCatalogExpired {
            items.append(BannerItem(
                id: "expired",
                title: Wording.App.expiredBannerTitle,
                message: "\(Wording.dataAsOf(model.dataAsOf)). \(Wording.Settings.expiredWarning)",
                shortMessage: Wording.App.expiredBannerShort,
                kind: .warning
            ))
        }
        if model.isCatalogIncomplete {
            items.append(BannerItem(
                id: "incomplete",
                title: Wording.Settings.incompleteTitle,
                message: Wording.Settings.incompleteMessage(missingTrials: model.missingTrialCount),
                shortMessage: Wording.App.incompleteBannerShort(missingTrials: model.missingTrialCount),
                kind: .warning
            ))
        }
        for notice in model.activeNotices {
            let severity = notice.severity.lowercased()
            let kind: BannerItem.Kind = (severity == "warning" || severity == "critical" || severity == "error") ? .warning : .info
            items.append(BannerItem(id: "notice-\(notice.id)", title: notice.titleDe, message: notice.bodyDe, kind: kind))
        }
        return items
    }
}

/// Full text of all banners.
private struct NoticesSheet: View {
    let items: [BannerItem]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(items) { item in
                NoticeBanner(item: item)
                    .padding(.vertical, Theme.Spacing.xs)
                    .listRowBackground(item.kind.surface)
            }
            .scrollContentBackground(.hidden)
            .background(Palette.page)
            .navigationTitle(Wording.App.noticesTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Wording.Settings.done) { dismiss() }
                }
            }
        }
    }
}
