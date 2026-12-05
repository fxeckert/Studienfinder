//  PathQuestionSheet.swift
//  Studienfinder
//
//  Frage-Sheet von „Mein Weg“ (Bauplan 5.3), gezeigt von RootView für `model.pathRequest`. Signatur eingefroren
//  (13.4). Innen ein `NavigationStack` für Unterlisten (Ortssuche, Detail-Editor bei Mischständen).
//
//  • Wischen zum Schließen = „Später weiter“ (R12): `.onDisappear` am äußeren Container pausiert, wenn das Sheet
//    nicht regulär geschlossen wurde (`didFinish`). Während des Speicherns ist Wischen gesperrt.
//  • Beispielprofil (R16): nur „Im Beispielprofil nicht verfügbar.“ und „Eigenes Profil anlegen“.
//  • Keine passende Frage zu einer fehlenden Angabe (5.8): Detail-Editor des Abschnitts.
//  • Speicherfehler (R15): Das Alert aus `commit` erscheint hier, weil das Alert von RootView unter dem Sheet liegt.
//  • FIKTIV-Leiste bei Beispiel oder DEBUG-Fixture (4.5).

import SwiftUI
import StudienfinderCore

struct PathQuestionSheet: View {
    let model: AppModel
    let request: PathRequest

    @State private var controller: PathFlowController
    @Environment(\.dismiss) private var dismiss

    init(model: AppModel, request: PathRequest) {
        self.model = model
        self.request = request
        _controller = State(initialValue: PathFlowController(model: model, request: request))
    }

    var body: some View {
        NavigationStack {
            content
                .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(isEditor ? .visible : .automatic)
        .interactiveDismissDisabled(controller.isSaving)
        .onChange(of: controller.didFinish) { _, finished in
            if finished { dismiss() }
        }
        .onDisappear {
            controller.pauseOnDismiss(model: model)
        }
        .alert(Wording.App.alertTitle, isPresented: alertBinding, presenting: model.alertMessage) { _ in
            Button(Wording.App.ok, role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    @ViewBuilder private var content: some View {
        switch controller.screen {
        case .question:
            PathQuestionScreen(model: model, controller: controller)
                .exampleProfileMarker(model.showsFictionalMarker)
        case .stationDone(let station):
            StationDoneView(model: model, controller: controller, station: station)
                .exampleProfileMarker(model.showsFictionalMarker)
        case .allDone:
            StationDoneView(model: model, controller: controller, station: nil)
                .exampleProfileMarker(model.showsFictionalMarker)
        case .editor(let section):
            // Trägt die FIKTIV-Leiste selbst; „Speichern“ und „Abbrechen“ des Editors schließen das Sheet.
            ProfileSectionEditor(model: model, section: section)
        case .example:
            exampleNotice
                .exampleProfileMarker(model.showsFictionalMarker)
        }
    }

    /// R16: Im Beispielprofil gibt es keinen Fragenfluss.
    private var exampleNotice: some View {
        ActionBarScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                Text(PathWording.Question.exampleUnavailable)
                    .font(Typo.question)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("question.exampleUnavailable")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        } bar: {
            StartOwnProfileButton(model: model, style: .primaryBar)
        }
        .background(Palette.page)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(PathWording.Question.finish) { controller.didFinish = true }
                    .accessibilityIdentifier("question.close")
            }
        }
    }

    private var isEditor: Bool {
        if case .editor = controller.screen { return true }
        return false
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
