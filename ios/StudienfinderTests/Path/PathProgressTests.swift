//  PathProgressTests.swift
//  StudienfinderTests
//
//  Fortschritt (Bauplan 5.6, 12.1): beantwortet = Flow-Eintrag oder gespeicherter Wert, Sperre ohne Grunderkrankung,
//  Station „Ihre Erkrankung“ erst mit Grunderkrankung erledigt, „alle erledigt“ nur bei 5, Wiedereinstieg.

import Foundation
import Testing
import StudienfinderCore
import ProfileStore
@testable import Studienfinder

@MainActor
@Suite("Mein Weg: Fortschritt")
final class PathProgressTests {
    private let environment = PathTestEnvironment("PathProgressTests")

    deinit {
        environment.cleanUp()
    }

    private func progress(_ profile: Profile, flow: QuestionFlowState = QuestionFlowState(), placeName: String? = nil,
                          isExample: Bool = false) -> PathProgress {
        PathProgress(profile: profile, flow: flow, placeName: placeName, isExample: isExample)
    }

    @Test("Leeres Profil: Befunde und Behandlungen gesperrt, nichts erledigt, Start bei „Über Sie“")
    func emptyProfile() throws {
        let result = progress(Profile(id: "test"))
        #expect(result.stations.map(\.station) == PathStation.allCases)
        #expect(result.completedCount == 0)
        #expect(try #require(result.station(.findings)).isLocked)
        #expect(try #require(result.station(.therapies)).isLocked)
        #expect(!(try #require(result.station(.aboutYou)).isLocked))
        #expect(!(try #require(result.station(.disease)).isLocked))
        #expect(!(try #require(result.station(.home)).isLocked))
        #expect(!result.hasAnyAnswer)
        #expect(result.nextStation == .aboutYou)
        #expect(result.resumeQuestionID == "about.birth")
    }

    @Test("Beantwortet = Flow-Eintrag (auch „Weiß nicht“) oder gespeicherter Wert")
    func answeredByFlowOrValue() throws {
        var profile = Profile(id: "test")
        profile.sex = "male"
        let flow = QuestionFlowState(answeredQuestionIDs: ["about.birth"])
        let about = try #require(progress(profile, flow: flow).station(.aboutYou))
        #expect(about.applicableIDs == ["about.birth", "about.sex"])
        #expect(about.answeredIDs == ["about.birth", "about.sex"])
        #expect(about.isDone)
        #expect(about.remaining == 0)
        #expect(progress(profile, flow: flow).hasAnyAnswer)

        let place = try #require(progress(profile, placeName: "Stuttgart").station(.home))
        #expect(place.isDone, "Gespeicherter Ort zählt als beantwortet")
    }

    @Test("„Ihre Erkrankung“ ist ohne Grunderkrankung nie erledigt, auch nach „Weiß nicht“")
    func diseaseNeedsPrimary() throws {
        let ids = ["disease.primary", "disease.otherConditions", "disease.infections", "disease.conditionsComplete"]
        let flow = QuestionFlowState(answeredQuestionIDs: ids)
        let result = progress(Profile(id: "test"), flow: flow)
        let disease = try #require(result.station(.disease))
        #expect(!disease.isDone)
        #expect(disease.remaining >= 1)
        #expect(disease.openIDs == ["disease.primary"])
        #expect(try #require(result.station(.findings)).isLocked)
        // Wiedereinstieg landet bei der Erkrankung, nicht bei den gesperrten Stationen
        var answeredAboutYou = flow
        for id in ["about.birth", "about.sex", "about.pregnancy", "about.childbearing", "home.place"] {
            answeredAboutYou.markAnswered(id)
        }
        let rest = progress(Profile(id: "test"), flow: answeredAboutYou)
        #expect(rest.resumeQuestionID == "disease.primary")
        #expect(rest.nextStation == .disease)
        #expect(rest.completedCount == 2)
    }

    @Test("Beispiel P1: Befunde nicht gesperrt, Wiedereinstieg nil im Beispiel")
    func exampleProfile() async throws {
        let p1 = try await environment.exampleProfile("P1")
        let own = progress(p1)
        #expect(own.stations.allSatisfy { !$0.isLocked })
        #expect(own.hasAnyAnswer)
        let disease = try #require(own.station(.disease))
        #expect(disease.openIDs == ["disease.infections"])
        #expect(own.resumeQuestionID == "disease.infections")
        #expect(progress(p1, isExample: true).resumeQuestionID == nil)
    }

    @Test("Alle erledigt erst bei 5 von 5")
    func allDoneOnlyAtFive() async throws {
        let p3 = try await environment.exampleProfile("P3")
        var flow = QuestionFlowState()
        let context = pathContext(p3, flow: flow, placeName: "Stuttgart")
        for station in PathStation.allCases {
            for question in PathQuestionCatalog.applicable(station, context) where station != .therapies {
                flow.markAnswered(question.id)
            }
        }
        let four = progress(p3, flow: flow, placeName: "Stuttgart")
        #expect(four.completedCount == 4)
        #expect(four.nextStation == .therapies)
        #expect(four.resumeQuestionID == "therapies.comedication")
        flow.markAnswered("therapies.comedication")
        let five = progress(p3, flow: flow, placeName: "Stuttgart")
        #expect(five.completedCount == 5)
        #expect(five.nextStation == nil)
        #expect(five.resumeQuestionID == nil)
    }

    @Test("Wiedereinstieg: gespeicherter Punkt, wenn noch offen; sonst die erste offene Frage")
    func resumeTarget() {
        var female = Profile(id: "test")
        female.sex = "female"
        let paused = QuestionFlowState(answeredQuestionIDs: ["about.birth"], resumeQuestionID: "about.childbearing")
        #expect(progress(female, flow: paused).resumeQuestionID == "about.childbearing")
        let stale = QuestionFlowState(answeredQuestionIDs: ["about.birth"], resumeQuestionID: "about.sex")
        #expect(progress(female, flow: stale).resumeQuestionID == "about.pregnancy", "about.sex ist schon gespeichert")
        let locked = QuestionFlowState(resumeQuestionID: "findings.stage")
        #expect(progress(female, flow: locked).resumeQuestionID == "about.birth", "Gesperrte Frage ist kein Ziel")
    }

    @Test("Station einer Frage")
    func stationOfQuestion() {
        #expect(PathProgress.station(of: "about.birth") == .aboutYou)
        #expect(PathProgress.station(of: "findings.marker.EGFR") == .findings)
        #expect(PathProgress.station(of: "therapies.list") == .therapies)
        #expect(PathProgress.station(of: "home.place") == .home)
        #expect(PathProgress.station(of: "unbekannt") == nil)
    }
}
