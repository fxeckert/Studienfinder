//  Text+Registry.swift
//  Studienfinder
//
//  Englische Registertexte (Titel, Originalkriterien, Kohorten) mit Sprachattribut, damit VoiceOver sie englisch
//  ausspricht (Bauplan 11.1). Aus Features/Results/ResultsComponents.swift hierher verschoben, weil Dateien mehrerer
//  Pakete es nutzen.

import SwiftUI

extension Text {
    /// Englischer Text aus dem Register; die Sprachkennung en-US hilft VoiceOver bei der Aussprache.
    init(registryEnglish string: String) {
        var attributed = AttributedString(string)
        attributed.languageIdentifier = "en-US"
        self.init(attributed)
    }
}
