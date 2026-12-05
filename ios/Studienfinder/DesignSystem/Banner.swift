//  Banner.swift
//  Studienfinder
//
//  Information banners: catalog notices (`manifest.notices`), app_status "degraded" and expired data.
//  These are visible features of the catalog (App Review guideline 2.5.2), never hidden switches.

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

        /// Surface of the banner: information on card, warnings on sand (Bauplan 2.4).
        var surface: Color {
            switch self {
            case .info: Palette.card
            case .warning: Palette.sand
            }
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
    let message: String
    let kind: Kind
}

/// A single banner row: symbol + title + text (never colour alone).
struct NoticeBanner: View {
    let item: BannerItem
    var messageLineLimit: Int? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Image(systemName: item.kind.systemImage)
                .foregroundStyle(item.kind.color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(item.title)
                    .font(Typo.bannerTitle)
                    .foregroundStyle(Palette.ink)
                if !item.message.isEmpty {
                    Text(item.message)
                        .font(Typo.footnote)
                        .foregroundStyle(Palette.inkSecondary)
                        .lineLimit(messageLineLimit)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.kind.accessibilityPrefix): \(item.title). \(item.message)")
    }
}

/// Compact banner area above the results (RootView puts it into a `safeAreaInset`). Rounded surface (card for
/// information, sand for warnings, radius 16) on an opaque page strip, so the list does not shine through.
/// Shows the most important entry; "Details" opens all of them in full; "Ausblenden" hides them for this session.
struct CatalogBanners: View {
    let model: AppModel
    @State private var isHidden = false
    @State private var isShowingDetails = false

    var body: some View {
        let items = Self.items(for: model)
        if let first = items.first, !isHidden {
            VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                NoticeBanner(item: first, messageLineLimit: 2)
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
            .padding(.vertical, Theme.Spacing.s)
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
                kind: .warning
            ))
        }
        if model.isCatalogIncomplete {
            items.append(BannerItem(
                id: "incomplete",
                title: Wording.Settings.incompleteTitle,
                message: Wording.Settings.incompleteMessage(missingTrials: model.missingTrialCount),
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
