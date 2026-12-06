//  ProblemReport.swift
//  Studienfinder
//
//  "Fehler melden": a mail template WITHOUT profile data. It contains only app version, iOS version and the
//  catalog release, plus empty fields the user fills in. Sent via the user's own Mail app (no server).
//  `open(model:dataAsOf:openURL:onUnavailable:)` ist der gemeinsame Ablauf für alle Stellen mit „Fehler melden“
//  (Info-Tab, Pflicht-Sheet; Befund vollstaendigkeit-5).

import Foundation
import StudienfinderCore
import SwiftUI
import UIKit

enum ProblemReport {
    /// Placeholder recipient until the domain exists (spec 5.8).
    static let recipient = Wording.Info.supportEmailPlaceholder

    static let subject = "Studienfinder: Fehler melden"

    static func makeBody(appVersion: String, systemVersion: String, dataAsOf: String, release: String?) -> String {
        """
        Bitte beschreiben Sie den Fehler. Bitte schicken Sie uns keine Gesundheitsdaten.

        Betroffene Studie (NCT-Nummer, falls zutreffend):


        Was ist passiert? Was hätten Sie erwartet?



        ––––
        Technische Angaben (ohne Profildaten):
        App-Version: \(appVersion)
        iOS-Version: \(systemVersion)
        Datenstand: \(dataAsOf)\(release.map { " (Release \($0))" } ?? "")
        """
    }

    /// `mailto:` URL with strictly percent-encoded subject and body.
    static func mailtoURL(appVersion: String, systemVersion: String, dataAsOf: String, release: String?) -> URL? {
        let text = makeBody(appVersion: appVersion, systemVersion: systemVersion, dataAsOf: dataAsOf, release: release)
        guard
            let encodedRecipient = encode(recipient),
            let encodedSubject = encode(subject),
            let encodedBody = encode(text)
        else { return nil }
        return URL(string: "mailto:\(encodedRecipient)?subject=\(encodedSubject)&body=\(encodedBody)")
    }

    /// Percent-encodes everything except unreserved characters (RFC 3986), so `&`, `=`, `+` and `?` are safe.
    /// ASCII only, so umlauts and line breaks are encoded as UTF-8 percent sequences.
    private static func encode(_ value: String) -> String? {
        value.addingPercentEncoding(withAllowedCharacters: unreserved)
    }

    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~@"
    )
}

extension ProblemReport {
    /// Öffnet die E-Mail-Vorlage in der Mail-App des Nutzers. `onUnavailable` läuft, wenn sich keine Adresse bilden
    /// lässt oder keine App sie annimmt (keine Mail-App eingerichtet); der Aufrufer zeigt dann `Wording.Info.mailUnavailable`.
    @MainActor
    static func open(model: AppModel, dataAsOf: CalendarDate?, openURL: OpenURLAction,
                     onUnavailable: @escaping @MainActor () -> Void) {
        let release = model.catalog.map { "\($0.manifest.sequence)" }
        guard let url = mailtoURL(
            appVersion: AppVersion.display,
            systemVersion: UIDevice.current.systemVersion,
            dataAsOf: Wording.formatted(dataAsOf),
            release: release
        ) else {
            onUnavailable()
            return
        }
        openURL(url) { accepted in
            if !accepted { onUnavailable() }
        }
    }
}
