//  Motion.swift
//  Studienfinder
//
//  Haptik und Animation (Bauplan 2.5). Mit „Bewegung reduzieren“ gibt es keine Bewegung und keine
//  Bestätigungs-Haptik; nur die Fehler-Haptik bleibt (Leitplanken: kleine Animationen, abschaltbar).
//
//  Verboten: Konfetti, Partikel, Dauerschleifen, pulsierende Elemente, hochzählende Zähler, Haptik bei Ergebnissen
//  und Animationen, die einen Status feiern. Belohnt wird nur das Erledigen der Eingabe.

import SwiftUI

enum Motion {
    /// Art des Fragewechsels; reine Entscheidung, testbar ohne UI (`MotionTests`).
    enum QuestionTransitionKind: Equatable, Sendable {
        /// Neue Frage kommt von rechts, alte geht nach links (jeweils mit Überblendung).
        case slide
        /// Nur Überblenden (mit „Bewegung reduzieren“).
        case fade
    }

    /// Standard-Animation 0,25 s; nil mit „Bewegung reduzieren“ (Änderung sofort).
    static func standard(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.25)
    }

    static func questionTransitionKind(_ reduceMotion: Bool) -> QuestionTransitionKind {
        reduceMotion ? .fade : .slide
    }

    static func questionTransition(_ reduceMotion: Bool) -> AnyTransition {
        switch questionTransitionKind(reduceMotion) {
        case .fade:
            .opacity
        case .slide:
            .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity))
        }
    }

    /// Reine Entscheidung, testbar ohne UI (`MotionTests`, 12.1): Fehler-Haptik immer, Bestätigungen nur ohne
    /// Reduce Motion.
    static func feedbackEnabled(isError: Bool, reduceMotion: Bool) -> Bool {
        isError || !reduceMotion
    }

    /// Skalierung beim Drücken (Antwortkarte); 1 mit „Bewegung reduzieren“.
    static func pressedScale(isPressed: Bool, reduceMotion: Bool) -> CGFloat {
        isPressed && !reduceMotion ? 0.98 : 1
    }
}

extension View {
    /// Skaliert gedrückte Elemente auf 0,98 – nur ohne „Bewegung reduzieren“.
    func pressScale(_ isPressed: Bool) -> some View {
        modifier(PressScaleModifier(isPressed: isPressed))
    }

    /// Haptik für Eingabe-Bestätigungen; liest `accessibilityReduceMotion` und ist dann aus (Leitplanken).
    /// Für Fehler stattdessen `.sensoryFeedback(.error, trigger:)` direkt verwenden: Sie bleibt immer an.
    func gentleFeedback<T: Equatable>(_ feedback: SensoryFeedback, trigger: T) -> some View {
        modifier(GentleFeedbackModifier(feedback: feedback, trigger: trigger))
    }
}

private struct PressScaleModifier: ViewModifier {
    let isPressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(Motion.pressedScale(isPressed: isPressed, reduceMotion: reduceMotion))
            .animation(Motion.standard(reduceMotion), value: isPressed)
    }
}

private struct GentleFeedbackModifier<T: Equatable>: ViewModifier {
    let feedback: SensoryFeedback
    let trigger: T
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let enabled = Motion.feedbackEnabled(isError: false, reduceMotion: reduceMotion)
        content.sensoryFeedback(feedback, trigger: trigger) { _, _ in enabled }
    }
}
