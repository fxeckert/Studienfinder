//  RootView.swift
//  Studienfinder
//
//  Switches between loading, onboarding (full-screen flow), the main tabs and the disabled/failed states.
//  Owns the Settings sheet and the general alert. See the contract at the top of AppModel.swift.

import SwiftUI

struct RootView: View {
    @Bindable var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        content
            .sheet(isPresented: $model.isSettingsPresented) {
                SettingsView(model: model)
            }
            .alert(
                Wording.App.alertTitle,
                isPresented: alertBinding,
                presenting: model.alertMessage
            ) { _ in
                Button(Wording.App.ok, role: .cancel) {}
            } message: { message in
                Text(message)
            }
            .onChange(of: scenePhase) { _, newPhase in
                if newPhase == .active {
                    Task { await model.sceneDidBecomeActive() }
                }
            }
    }

    @ViewBuilder private var content: some View {
        switch model.phase {
        case .loading:
            LoadingView()
        case .onboarding:
            OnboardingView(model: model)
        case .ready:
            MainTabView(model: model)
        case .disabled(let message):
            AppStatusView(kind: .disabled(message), model: model)
        case .failed(let message):
            AppStatusView(kind: .failed(message), model: model)
        }
    }

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { model.alertMessage != nil },
            set: { isPresented in
                if !isPresented { model.alertMessage = nil }
            }
        )
    }
}

// MARK: - Main tabs

private struct MainTabView: View {
    @Bindable var model: AppModel

    var body: some View {
        TabView(selection: $model.selectedTab) {
            Tab(Wording.Tabs.results, systemImage: "list.bullet.rectangle.portrait", value: AppTab.results) {
                NavigationStack {
                    ResultsView(model: model)
                        .resultsTopBanners(model: model)
                        .appNavigation(model: model)
                        .navigationDestination(item: $model.pendingTrialRoute) { route in
                            TrialDetailView(model: model, nctId: route.nctId)
                        }
                }
            }
            .accessibilityIdentifier("tab.results")

            Tab(Wording.Tabs.profile, systemImage: "person.text.rectangle", value: AppTab.profile) {
                NavigationStack {
                    ProfileOverviewView(model: model)
                        .appNavigation(model: model)
                }
            }
            .accessibilityIdentifier("tab.profile")

            Tab(Wording.Tabs.info, systemImage: "info.circle", value: AppTab.info) {
                NavigationStack {
                    InfoView(model: model)
                        .appNavigation(model: model)
                }
            }
            .accessibilityIdentifier("tab.info")
        }
    }
}

/// FICTIONAL marker and catalog banners above the results.
private struct ResultsTopBanners: View {
    let model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            if model.isExampleProfile {
                ExampleProfileStrip()
            }
            CatalogBanners(model: model)
        }
    }
}

private extension View {
    /// Pins the banners below the navigation bar. On iOS 26+ as a safe-area bar, so the scroll edge effect keeps
    /// them legible while the list scrolls underneath; earlier systems use a plain inset.
    /// iOS 26 does not draw a large title above a top bar, hence the inline title there.
    @ViewBuilder
    func resultsTopBanners(model: AppModel) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .top, spacing: 0) {
                ResultsTopBanners(model: model)
            }
            .navigationBarTitleDisplayMode(.inline)
        } else {
            safeAreaInset(edge: .top, spacing: 0) {
                ResultsTopBanners(model: model)
            }
        }
    }
}

/// Slim, always visible marker while an example profile is active.
struct ExampleProfileStrip: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Label {
            // Scales fully with Dynamic Type; at the accessibility sizes the shorter text keeps the pinned strip
            // from taking a large part of the screen. VoiceOver always reads the full text.
            Text(dynamicTypeSize.isAccessibilitySize ? Wording.exampleBannerShort : Wording.exampleBanner)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "theatermasks")
                .accessibilityHidden(true)
        }
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Spacing.l)
        .padding(.vertical, Theme.Spacing.s)
        // Opaque and limited to the strip: the list scrolls underneath and must not shine through the text,
        // and the large navigation title above must stay visible.
        .background {
            Theme.Colors.info.opacity(0.16)
                .background(Theme.Colors.groupedBackground)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Wording.exampleBanner)
        .accessibilityIdentifier("banner.exampleProfile")
    }
}

extension View {
    /// Pins the FICTIONAL marker below the navigation bar while `isActive` – for every screen pushed from the
    /// results (detail, sites, contact template), because a bar on the stack's root view does not carry over.
    @ViewBuilder
    func exampleProfileMarker(_ isActive: Bool) -> some View {
        if #available(iOS 26.0, *) {
            safeAreaBar(edge: .top, spacing: 0) {
                if isActive { ExampleProfileStrip() }
            }
        } else {
            safeAreaInset(edge: .top, spacing: 0) {
                if isActive { ExampleProfileStrip() }
            }
        }
    }
}

private extension View {
    /// Trial detail destination and the settings button, shared by all tabs.
    func appNavigation(model: AppModel) -> some View {
        modifier(AppNavigationModifier(model: model))
    }
}

private struct AppNavigationModifier: ViewModifier {
    let model: AppModel

    func body(content: Content) -> some View {
        content
            .navigationDestination(for: TrialRoute.self) { route in
                TrialDetailView(model: model, nctId: route.nctId)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SettingsButton(model: model)
                }
            }
    }
}

private struct SettingsButton: View {
    let model: AppModel

    var body: some View {
        Button {
            model.isSettingsPresented = true
        } label: {
            Label(Wording.Settings.title, systemImage: "gearshape")
        }
        .accessibilityIdentifier("toolbar.settings")
    }
}

// MARK: - Loading

private struct LoadingView: View {
    var body: some View {
        ProgressView {
            Text(Wording.App.loading)
                .multilineTextAlignment(.center)
        }
        .padding(Theme.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.groupedBackground)
    }
}

// MARK: - Disabled / failed

private struct AppStatusView: View {
    enum Kind {
        case disabled(String)
        case failed(String)
    }

    let kind: Kind
    let model: AppModel
    @State private var isDeleteConfirmationPresented = false
    @State private var isRetrying = false
    @ScaledMetric(relativeTo: .largeTitle) private var iconSize: CGFloat = 52

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.xl) {
                Image(systemName: systemImage)
                    .font(.system(size: iconSize))
                    .foregroundStyle(Theme.Colors.warning)
                    .accessibilityHidden(true)

                VStack(spacing: Theme.Spacing.m) {
                    Text(title)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(.body)
                        .multilineTextAlignment(.center)
                    if case .disabled = kind {
                        Text(Wording.App.disabledFooter)
                            .font(.callout)
                            .foregroundStyle(Theme.Colors.secondaryText)
                            .multilineTextAlignment(.center)
                    }
                }

                VStack(spacing: Theme.Spacing.m) {
                    if case .failed = kind {
                        Button {
                            isRetrying = true
                            Task {
                                await model.start()
                                isRetrying = false
                            }
                        } label: {
                            if isRetrying {
                                ProgressView()
                            } else {
                                Text(Wording.App.retry)
                            }
                        }
                        .buttonStyle(.primaryAction)
                        .disabled(isRetrying)
                    }

                    Button(Wording.App.openSettings) {
                        model.isSettingsPresented = true
                    }
                    .buttonStyle(.secondaryAction)

                    if model.profileUnreadable {
                        Button(Wording.Settings.deleteAll, role: .destructive) {
                            isDeleteConfirmationPresented = true
                        }
                        .buttonStyle(.secondaryAction)
                    }
                }
            }
            .padding(Theme.Spacing.xl)
            .readableContentWidth()
        }
        .background(Theme.Colors.groupedBackground)
        .alert(Wording.Settings.deleteAllTitle, isPresented: $isDeleteConfirmationPresented) {
            Button("Abbrechen", role: .cancel) {}
            Button(Wording.Settings.deleteAll, role: .destructive) {
                Task {
                    if await !model.deleteAllData() {
                        model.alertMessage = Wording.Errors.deleteFailed
                    }
                }
            }
        } message: {
            Text(Wording.Settings.deleteAllMessage)
        }
    }

    private var title: String {
        switch kind {
        case .disabled: Wording.App.disabledTitle
        case .failed: Wording.App.failedTitle
        }
    }

    private var message: String {
        switch kind {
        case .disabled(let message), .failed(let message): message
        }
    }

    private var systemImage: String {
        switch kind {
        case .disabled: "pause.circle"
        case .failed: "exclamationmark.triangle"
        }
    }
}
