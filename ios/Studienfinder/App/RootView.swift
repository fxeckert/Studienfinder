//  RootView.swift
//  Studienfinder
//
//  Wurzel der App (Bauplan 4.1, 4.9): wechselt zwischen Laden, Onboarding, den vier Tabs und den Zuständen
//  disabled/failed. Besitzt das Einstellungen-Sheet (an der Wurzel, damit es auch bei disabled/failed erreichbar ist),
//  den allgemeinen Hinweis und die Reaktion auf scenePhase. Die Tabs zeigen das Frage-Sheet von „Mein Weg“ für
//  `model.pathRequest`. Vertrag für die Feature-Screens: Kopf von AppModel.swift.
//
//  Launch-Argumente (DEBUG, Bauplan 4.8): `-uiTestingGallery` zeigt die Illustrationsgalerie statt der App,
//  `-uiTestingAppearance` setzt das Farbschema. Profil, Tab, Studie, Merkliste, Frage, Einstellungen und Katalogzustand
//  setzt `AppModel.start()`; diese Ansicht zeigt sie über `selectedTab`, `pendingTrialRoute`, `pathRequest`,
//  `isSettingsPresented` und `phase`. Die Startseite des Onboardings liest das Onboarding selbst
//  (`LaunchArgument.onboardingPage`), den simulierten Sperrbildschirm das Privacy-Shield (`LaunchArgument.showsLockScreen`).

import SwiftUI

struct RootView: View {
    @Bindable var model: AppModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        root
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
            // Außen, damit auch die Sheets (Einstellungen, Frage-Sheet) Schrift, Akzent und Farbschema übernehmen.
            .fontDesign(.rounded)
            .tint(Palette.accent)
            .preferredColorScheme(LaunchArgument.appearance)
    }

    @ViewBuilder private var root: some View {
        #if DEBUG
        if LaunchArgument.showsGallery {
            IllustrationGallery()
        } else {
            content
        }
        #else
        content
        #endif
    }

    private var content: some View {
        Group {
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
                AppStatusView(kind: model.isCatalogFailure ? .catalogFailed(message) : .failed(message), model: model)
            }
        }
        .background(Palette.page)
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

/// Vier Tabs in der Reihenfolge Mein Weg, Entdecken, Merkliste, Info (Bauplan 4.3). Jeder Tab hat einen eigenen
/// `NavigationStack`; die Einstiegs-Views legen keinen an. Das Frage-Sheet hängt hier und nicht an der Wurzel, weil
/// es nur mit Profil (Phase `.ready`) sinnvoll ist. Die Tab-IDs erreichen unter iOS 26 den Knopf der Leiste nicht;
/// UI-Tests wählen Tabs über `tab(_:in:)` aus UITestSupport.swift (ID, sonst Titel).
/// Symbole wie in den Mockups B-3/B-4: inaktiv als Umriss, aktiv gefüllt – für alle vier Tabs gleich (`tabLabel`).
private struct MainTabView: View {
    @Bindable var model: AppModel

    var body: some View {
        TabView(selection: $model.selectedTab) {
            Tab(value: AppTab.path) {
                NavigationStack {
                    MeinWegView(model: model)
                        .appNavigation(showsSettings: true)
                }
            } label: {
                tabLabel(Wording.Tabs.path, tab: .path) { isSelected in
                    Image(isSelected ? "tab-path-fill" : "tab-path")
                }
            }
            .accessibilityIdentifier("tab.path")

            Tab(value: AppTab.discover) {
                NavigationStack {
                    DiscoverView(model: model)
                        .appNavigation(showsSettings: false)
                        .navigationDestination(item: $model.pendingTrialRoute) { route in
                            TrialDetailView(model: model, nctId: route.nctId)
                        }
                }
            } label: {
                tabLabel(Wording.Tabs.discover, tab: .discover) { isSelected in
                    Image(systemName: isSelected ? "safari.fill" : "safari")
                }
            }
            .accessibilityIdentifier("tab.discover")

            Tab(value: AppTab.saved) {
                NavigationStack {
                    SavedListView(model: model)
                        .appNavigation(showsSettings: false)
                }
            } label: {
                tabLabel(Wording.Tabs.saved, tab: .saved) { isSelected in
                    Image(systemName: isSelected ? "bookmark.fill" : "bookmark")
                }
            }
            .accessibilityIdentifier("tab.saved")

            Tab(value: AppTab.info) {
                NavigationStack {
                    InfoView(model: model)
                        .appNavigation(showsSettings: false)
                }
            } label: {
                tabLabel(Wording.Tabs.info, tab: .info) { isSelected in
                    Image(systemName: isSelected ? "info.circle.fill" : "info.circle")
                }
            }
            .accessibilityIdentifier("tab.info")
        }
        // Kein onDismiss: `sheet(item:)` setzt `pathRequest` beim Schließen selbst auf nil; das Pausieren beim
        // Wischen regelt das Sheet (Bauplan 5.3).
        .sheet(item: $model.pathRequest) { request in
            PathQuestionSheet(model: model, request: request)
        }
    }

    /// Titel und Symbol eines Tabs. Die Leiste füllt Systemsymbole sonst selbst (inaktiv als schwere Fläche neben dem
    /// dünnen Weg-Symbol); `symbolVariants` `.none` am Label verhindert das, gefüllt ist nur das Symbol des aktiven
    /// Tabs (über den Symbolnamen).
    private func tabLabel(_ title: String, tab: AppTab, icon: (Bool) -> Image) -> some View {
        Label {
            Text(title)
        } icon: {
            icon(model.selectedTab == tab)
        }
        .environment(\.symbolVariants, .none)
    }
}

private extension View {
    /// Ziel `TrialRoute` → Studienseite (in jedem Stack) und, nur bei `showsSettings`, das Zahnrad in der
    /// Navigationsleiste.
    func appNavigation(showsSettings: Bool) -> some View {
        modifier(AppNavigationModifier(showsSettings: showsSettings))
    }
}

private struct AppNavigationModifier: ViewModifier {
    let showsSettings: Bool
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content
            .navigationDestination(for: TrialRoute.self) { route in
                TrialDetailView(model: model, nctId: route.nctId)
            }
            .toolbar {
                if showsSettings {
                    ToolbarItem(placement: .topBarTrailing) {
                        SettingsButton(model: model)
                    }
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
    @ScaledMetric(relativeTo: .largeTitle) private var companionHeight: CGFloat = 72

    var body: some View {
        VStack(spacing: Theme.Spacing.l) {
            CompassCompanion(size: .large)
                .frame(width: companionHeight * 54 / 62, height: companionHeight)
            ProgressView()
                .accessibilityHidden(true)
            Text(Wording.App.loading)
                .font(Typo.body)
                .foregroundStyle(Palette.inkSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(Theme.Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.page)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Disabled / failed

/// Notabschaltung und Ladefehler. Logik und Knöpfe wie bisher; Einstellungen bleiben über das Sheet an der Wurzel
/// erreichbar (Export, Löschen). Aufbau wie der Sperrbildschirm: senkrecht zentriert, oben eine ruhige Szene statt
/// eines Warnsymbols (ab AX-Größen ausgeblendet, wie in `EmptyStateView`). Unter der Nachricht eine Entwarnung zum
/// Profil: bei der Abschaltung `disabledFooter`, bei einem Katalogfehler `catalogFailedFooter`, nie bei Profilfehlern.
private struct AppStatusView: View {
    enum Kind {
        case disabled(String)
        /// Der Studienkatalog konnte nicht geladen werden (`model.isCatalogFailure`); das Profil ist unberührt.
        case catalogFailed(String)
        /// Sonstiger Ladefehler: Das Profil lässt sich nicht öffnen.
        case failed(String)
    }

    let kind: Kind
    let model: AppModel
    @State private var isDeleteConfirmationPresented = false
    @State private var isRetrying = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var sceneWidth: CGFloat = 200

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.xl) {
                if !dynamicTypeSize.isAccessibilitySize {
                    EmptyScene(.path)
                        .frame(width: min(sceneWidth, 240))
                }

                VStack(spacing: Theme.Spacing.m) {
                    Text(title)
                        .font(Typo.question)
                        .foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(Typo.body)
                        .lineSpacing(Typo.bodyLineSpacing)
                        .foregroundStyle(Palette.ink)
                    if let footer {
                        Text(footer)
                            .font(Typo.secondary)
                            .foregroundStyle(Palette.inkSecondary)
                            .accessibilityIdentifier("status.footer")
                    }
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: Theme.Spacing.m) {
                    if isRetryable {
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
                        .buttonStyle(.primary)
                        .disabled(isRetrying)
                    }

                    Button(Wording.App.openSettings) {
                        model.isSettingsPresented = true
                    }
                    .buttonStyle(.secondaryFullWidth)

                    if model.profileUnreadable {
                        Button(Wording.Settings.deleteAll, role: .destructive) {
                            isDeleteConfirmationPresented = true
                        }
                        .buttonStyle(.secondaryFullWidth)
                    }
                }
            }
            .padding(Theme.Spacing.xl)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        // Senkrecht zentriert, solange der Inhalt passt; längerer Inhalt (AX-Größen) beginnt oben.
        .defaultScrollAnchor(.center, for: .alignment)
        .background(Palette.page)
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
        case .catalogFailed, .failed: Wording.App.failedTitle
        }
    }

    private var message: String {
        switch kind {
        case .disabled(let message), .catalogFailed(let message), .failed(let message): message
        }
    }

    /// Entwarnung zum Profil unter der Nachricht; nil bei Profilfehlern.
    private var footer: String? {
        switch kind {
        case .disabled: Wording.App.disabledFooter
        case .catalogFailed: Wording.App.catalogFailedFooter
        case .failed: nil
        }
    }

    private var isRetryable: Bool {
        switch kind {
        case .disabled: false
        case .catalogFailed, .failed: true
        }
    }
}
