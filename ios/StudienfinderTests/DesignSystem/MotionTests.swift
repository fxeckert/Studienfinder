//  MotionTests.swift
//  StudienfinderTests
//
//  Entscheidungen zu Haptik und Animation (Bauplan 2.5, 12.1, Leitplanken): Mit „Bewegung reduzieren“ keine
//  Bewegung und keine Bestätigungs-Haptik, Fehler-Haptik immer.

import SwiftUI
import Testing
@testable import Studienfinder

@Suite("Motion: Bewegung reduzieren")
struct MotionTests {
    @Test("Fehler-Haptik immer, Bestätigungen nur ohne „Bewegung reduzieren“")
    func feedbackEnabled() {
        #expect(Motion.feedbackEnabled(isError: true, reduceMotion: true))
        #expect(Motion.feedbackEnabled(isError: true, reduceMotion: false))
        #expect(Motion.feedbackEnabled(isError: false, reduceMotion: false))
        #expect(!Motion.feedbackEnabled(isError: false, reduceMotion: true))
    }

    @Test("Standard-Animation: nil mit „Bewegung reduzieren“, sonst 0,25 s")
    func standardAnimation() {
        #expect(Motion.standard(true) == nil)
        #expect(Motion.standard(false) == .easeOut(duration: 0.25))
    }

    @Test("Fragewechsel: Überblendung mit „Bewegung reduzieren“, sonst Schieben")
    func questionTransition() {
        #expect(Motion.questionTransitionKind(true) == .fade)
        #expect(Motion.questionTransitionKind(false) == .slide)
        let reduced = String(describing: Motion.questionTransition(true))
        #expect(!reduced.localizedCaseInsensitiveContains("move"), "\(reduced)")
    }

    @Test("Druck skaliert auf 0,98, nicht mit „Bewegung reduzieren“")
    func pressedScale() {
        #expect(Motion.pressedScale(isPressed: true, reduceMotion: false) == 0.98)
        #expect(Motion.pressedScale(isPressed: true, reduceMotion: true) == 1)
        #expect(Motion.pressedScale(isPressed: false, reduceMotion: false) == 1)
    }
}
