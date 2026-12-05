//  CompletenessDraftTests.swift
//  StudienfinderTests
//
//  Zwei getrennte Bestätigungen (Bauplan 5.7, 12.1): Erkrankungen und Behandlungen. `apply` schreibt nur Geändertes,
//  bei `completeness == nil` gilt der andere Wert als false; die Fragen wählen nur ein gespeichertes true vor.

import Foundation
import Testing
import StudienfinderCore
import ProfileStore
@testable import Studienfinder

@Suite("Mein Weg: Vollständigkeit")
struct CompletenessDraftTests {
    @Test("Getrennte Schalter: Erkrankungen ändern die Behandlungen nicht und umgekehrt")
    func separateSwitches() {
        var profile = Profile(id: "test")
        profile.completeness = Completeness(conditions: true, therapies: true)
        var draft = ProfileCompletenessDraft(profile: profile)
        draft.conditionsConfirmed = false
        draft.apply(to: &profile)
        #expect(profile.completeness?.conditions == false)
        #expect(profile.completeness?.therapies == true)

        var second = ProfileCompletenessDraft(profile: profile)
        second.therapiesConfirmed = false
        second.conditionsConfirmed = true
        second.apply(to: &profile)
        #expect(profile.completeness?.conditions == true)
        #expect(profile.completeness?.therapies == false)
        #expect(ProfileCompletenessDraft.isPartlyConfirmed(profile))
        #expect(!ProfileCompletenessDraft.isConfirmed(profile))
    }

    @Test("Ohne gespeicherte Vollständigkeit gilt der andere Wert als false")
    func nilMeansFalse() {
        var profile = Profile(id: "test")
        #expect(profile.completeness == nil)
        let untouched = ProfileCompletenessDraft(profile: profile)
        #expect(!untouched.conditionsConfirmed && !untouched.therapiesConfirmed)
        var draft = untouched
        draft.therapiesConfirmed = true
        draft.apply(to: &profile)
        #expect(profile.completeness?.therapies == true)
        #expect(profile.completeness?.conditions == false)
    }

    @Test("apply schreibt nur Geändertes: unverändert bleibt nil nil (R17)")
    func applyOnlyChanges() {
        var profile = Profile(id: "test")
        ProfileCompletenessDraft(profile: profile).apply(to: &profile)
        #expect(profile.completeness == nil, "Unverändert: kein completeness-Objekt anlegen")
        profile.completeness = Completeness(conditions: true, therapies: false)
        let before = profile
        ProfileCompletenessDraft(profile: profile).apply(to: &profile)
        #expect(profile == before)
    }

    @Test("Fragen: Vorauswahl nur bei gespeichertem true; „Noch nicht alle“ und „Weiß nicht“ schreiben false")
    func questions() throws {
        var profile = Profile(id: "test")
        profile.completeness = Completeness(conditions: false, therapies: true)
        let context = pathContext(profile)
        let conditions = try question("disease.conditionsComplete")
        let therapies = try question("therapies.complete")
        #expect(conditions.preselection(context).choice == nil, "false wird nicht vorgewählt")
        #expect(therapies.preselection(context).choice == PathOption.yes)
        #expect(!conditions.isAnswered(in: context))
        #expect(therapies.isAnswered(in: context))

        let notYet = applying(therapies.write(choice("notYet"), context), to: profile)
        #expect(notYet.completeness?.therapies == false)
        #expect(notYet.completeness?.conditions == false)
        #expect(therapies.notice(choice("notYet"), context) == PathWording.Notices.willBeRemoved("Ja, vollständig"))
        let unknown = applying(therapies.write(choice(PathOption.unknown), context), to: profile)
        #expect(unknown.completeness?.therapies == false)

        let confirmed = applying(conditions.write(choice(PathOption.yes), context), to: profile)
        #expect(confirmed.completeness?.conditions == true)
        #expect(confirmed.completeness?.therapies == true)
        #expect(conditions.write(PathInput(), context) == nil, "Ohne Auswahl kein „Weiter“")
    }
}
