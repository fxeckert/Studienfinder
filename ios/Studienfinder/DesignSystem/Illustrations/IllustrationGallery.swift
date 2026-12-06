//  IllustrationGallery.swift
//  Studienfinder
//
//  Nur DEBUG (Bauplan 3.2): Liste aller Szenen und Piktogramme D1–D16 mit Namen. Mit dem Launch-Argument
//  `-uiTestingGallery` zeigt die App sie statt ihres Inhalts; daraus entstehen die Galerie-Screenshots in Hell und
//  Dunkel (Prüfung, dass die dynamischen `Palette`-Farben im `Canvas` umschalten). Entwicklerwerkzeug, nicht Teil der
//  App im Store.

#if DEBUG
import SwiftUI
import Catalog

struct IllustrationGallery: View {
    init() {}

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    entry("D1 StartLandscape") { StartLandscape().frame(maxWidth: 358) }
                    entry("D1 ConversationScene") { ConversationScene().frame(maxWidth: 188) }
                    entry("D2 CompassCompanion large / small / tiny") {
                        HStack(alignment: .bottom, spacing: Theme.Spacing.l) {
                            CompassCompanion(size: .large).frame(width: 54, height: 62)
                            CompassCompanion(size: .small).frame(width: 24, height: 34)
                            CompassCompanion(size: .tiny).frame(width: 16, height: 25)
                        }
                    }
                    entry("D3 PathProgressScene") { PathProgressScene().frame(maxWidth: PathProgressScene.size.width) }
                    entry("D4 StationIcon (done / current / open)") {
                        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                            ForEach(Self.glyphs, id: \.name) { glyph in
                                HStack(spacing: Theme.Spacing.s) {
                                    StationIcon(glyph.value, state: .done).frame(width: 44, height: 44)
                                    StationIcon(glyph.value, state: .current).frame(width: 44, height: 44)
                                    StationIcon(glyph.value, state: .open).frame(width: 44, height: 44)
                                    label(glyph.name)
                                }
                            }
                        }
                    }
                    entry("D4 StationStatusIcon / PathColumnSegment") {
                        HStack(spacing: Theme.Spacing.l) {
                            StationStatusIcon(.done).frame(width: 14, height: 14)
                            StationStatusIcon(.open).frame(width: 14, height: 14)
                            PathColumnSegment(position: .first, isDone: true).frame(height: 84)
                            PathColumnSegment(position: .middle, isDone: true).frame(height: 84)
                            PathColumnSegment(position: .last, isDone: false).frame(height: 84)
                        }
                    }
                    entry("D5 AnswerPictogram") {
                        grid(AnswerPictogram.Kind.allCases.map { ($0.rawValue, AnyView(AnswerPictogram($0))) }, size: 56)
                    }
                    entry("D6 OrganPictogram") {
                        grid(TrialTopic.allCases.map { ($0.rawValue, AnyView(OrganPictogram($0))) }, size: 52)
                    }
                    entry("D7 TrialHeaderScene (je Bereich)") {
                        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                            TrialHeaderScene(topic: .lunge).frame(maxWidth: 358)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: Theme.Spacing.s)],
                                      alignment: .leading, spacing: Theme.Spacing.s) {
                                ForEach(TrialTopic.allCases.filter { $0 != .lunge }, id: \.self) { topic in
                                    VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                                        TrialHeaderScene(topic: topic)
                                        label(topic.rawValue)
                                    }
                                }
                            }
                        }
                    }
                    entry("D8 SectionStatusSymbol (normal / small)") {
                        HStack(spacing: Theme.Spacing.m) {
                            ForEach(ResultSection.allCases, id: \.self) { section in
                                SectionStatusSymbol(section).frame(width: 36, height: 36)
                                SectionStatusSymbol(section, small: true).frame(width: 20, height: 20)
                            }
                        }
                    }
                    entry("D9 CriteriaTileSymbol (open / met / notMet)") {
                        HStack(spacing: Theme.Spacing.m) {
                            ForEach(CriterionTileKind.allCases, id: \.self) { kind in
                                CriteriaTileSymbol(kind).frame(width: 24, height: 24)
                            }
                        }
                    }
                    entry("D10 RowSymbol (question / clipboard / info / sites / more)") {
                        HStack(spacing: Theme.Spacing.m) {
                            ForEach(Self.rowKinds, id: \.name) { kind in
                                RowSymbol(kind.value).frame(width: 40, height: 40)
                            }
                        }
                    }
                    entry("D11 CenterBadge") { CenterBadge() }
                    entry("D12 CTAScene") {
                        HStack(alignment: .bottom, spacing: Theme.Spacing.m) {
                            CTAScene().frame(width: 64, height: 52)
                            CTAScene().frame(width: 128, height: 104)
                        }
                    }
                    entry("D13 AppLogo") { AppLogo().frame(width: 30, height: 30) }
                    entry("D14 Tab-Symbol tab-path (inaktiv) / tab-path-fill (aktiv)") {
                        HStack(spacing: Theme.Spacing.m) {
                            tabImage("tab-path", color: Palette.inkSecondary)
                            tabImage("tab-path-fill", color: Palette.accent)
                            tabImage("tab-path", color: Palette.inkSecondary, size: 48)
                            tabImage("tab-path-fill", color: Palette.accent, size: 48)
                        }
                    }
                    entry("D15 EmptyScene (discover / saved / path)") {
                        HStack(spacing: Theme.Spacing.s) {
                            EmptyScene(.discover).frame(width: 110)
                            EmptyScene(.saved).frame(width: 110)
                            EmptyScene(.path).frame(width: 110)
                        }
                    }
                    entry("D15 EmptyScene groß (path)") { EmptyScene(.path).frame(maxWidth: 320) }
                    entry("D16 StationDoneScene") { StationDoneScene().frame(maxWidth: 300) }
                }
                .padding(Theme.Spacing.l)
            }
            .background(Palette.page)
            .navigationTitle("Illustrationen")
            .navigationBarTitleDisplayMode(.inline)
        }
        .accessibilityIdentifier("gallery.view")
    }

    private static let glyphs: [(name: String, value: StationIcon.Glyph)] = [
        ("person", .person), ("clipboard", .clipboard), ("findings", .findings),
        ("therapies", .therapies), ("home", .home), ("goal", .goal),
    ]

    private static let rowKinds: [(name: String, value: RowSymbol.Kind)] = [
        ("question", .question), ("clipboard", .clipboard), ("info", .info), ("sites", .sites), ("more", .more),
    ]

    private func entry<Content: View>(_ name: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(name)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
            content()
        }
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(Typo.footnote)
            .foregroundStyle(Palette.inkSecondary)
    }

    private func grid(_ items: [(String, AnyView)], size: CGFloat) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: Theme.Spacing.s)], alignment: .leading,
                  spacing: Theme.Spacing.s) {
            ForEach(items, id: \.0) { item in
                VStack(spacing: Theme.Spacing.xxs) {
                    item.1.frame(width: size, height: size)
                    Text(item.0)
                        .font(.caption2)
                        .foregroundStyle(Palette.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
        }
    }

    /// Tab-Symbol als Vorlage eingefärbt wie in der Tab-Leiste (inaktiv inkSecondary, aktiv accent, 4.3).
    private func tabImage(_ name: String, color: Color, size: CGFloat = 24) -> some View {
        Image(name)
            .resizable()
            .renderingMode(.template)
            .foregroundStyle(color)
            .frame(width: size, height: size)
    }
}
#endif
