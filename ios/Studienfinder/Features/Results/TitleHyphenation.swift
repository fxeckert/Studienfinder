//  TitleHyphenation.swift
//  Studienfinder
//
//  Weiche Trennstellen für den Studientitel ab AX-Größen. Bei AX5 passt ein Wortteil wie „Amivantamab-“ nicht in eine
//  Zeile. Die Silbentrennung des Systems lässt Wortteile vor einem Bindestrich aus; der Text brach deshalb zeichenweise
//  nach „Amivantamab“, und der Bindestrich stand allein in der nächsten Zeile. Hier bekommt jeder Buchstabenblock eines
//  Titels eigene weiche Trennstellen (U+00AD) aus der Silbentrennung des Systems, auch die Teile von
//  Bindestrich-Wörtern. Dynamic Type bleibt ungedeckelt (Bauplan 2.2).
//
//  Weiche Trennstellen sind unsichtbar, solange die Zeile dort nicht bricht; VoiceOver überliest sie.

import CoreFoundation
import Foundation

enum TitleHyphenation {
    static let softHyphen = "\u{00AD}"

    /// `text` mit weichen Trennstellen in jedem Buchstabenblock ab `minimumLength` Zeichen. Silbentrennung nach den
    /// Regeln für Deutsch bzw. beim englischen Rückfall für Englisch. Steht keine Silbentrennung zur Verfügung, bleibt
    /// der Text unverändert.
    static func hyphenated(_ text: String, isEnglish: Bool = false, minimumLength: Int = 6) -> String {
        let locale = Locale(identifier: isEnglish ? "en_US" : "de_DE") as CFLocale
        guard CFStringIsHyphenationAvailableForLocale(locale) else { return text }
        var result = ""
        var word = ""
        func flush() {
            result += word.count >= minimumLength ? hyphenatedWord(word, locale: locale) : word
            word = ""
        }
        for character in text {
            if character.isLetter {
                word.append(character)
            } else {
                flush()
                result.append(character)
            }
        }
        flush()
        return result
    }

    /// Ein Wort ohne Bindestrich mit weichen Trennstellen; mindestens zwei Buchstaben vor und nach jeder Trennstelle,
    /// keine Silbe aus einem einzelnen Buchstaben.
    private static func hyphenatedWord(_ word: String, locale: CFLocale) -> String {
        let utf16 = Array(word.utf16)
        let source = word as CFString
        let length = CFStringGetLength(source)
        var points: [Int] = []
        var index = length
        while index > 0 {
            var character: UTF32Char = 0
            let location = CFStringGetHyphenationLocationBeforeIndex(
                source, index, CFRange(location: 0, length: length), 0, locale, &character)
            guard location != kCFNotFound, location > 0, location < index else { break }
            points.append(location)
            index = location
        }
        var kept: [Int] = []
        for point in points.reversed() where point - (kept.last ?? 0) >= 2 && length - point >= 2 {
            kept.append(point)
        }
        guard !kept.isEmpty else { return word }
        var pieces: [String] = []
        var start = 0
        for point in kept + [length] {
            pieces.append(String(decoding: utf16[start..<point], as: UTF16.self))
            start = point
        }
        return pieces.joined(separator: softHyphen)
    }
}
