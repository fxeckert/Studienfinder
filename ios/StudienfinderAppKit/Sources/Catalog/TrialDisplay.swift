import Foundation
import StudienfinderCore

/// Anzeige-Logik für Titel, Einzeiler und Kennung einer Studie.
///
/// Deutsche Kurztexte (`TrialEntry.displayTexts`) haben Vorrang. Fehlen sie, fällt der Titel auf den englischen
/// Registertitel zurück (in der App mit `Text(registryEnglish:)`), und es gibt weder Einzeiler noch KI-Merkmal. Ein Text,
/// der nur aus Leerzeichen besteht, gilt als fehlend. Die Kontakt-Vorlage nutzt diese Texte bewusst nicht.
public enum TrialDisplay {
    /// KI-Merkmal neben jedem angezeigten Kurztext (Kennungszeile, VoiceOver, Teilen-Vorlage).
    public static let aiMarker = "Kurztext von KI erstellt"

    public struct Heading: Equatable, Sendable {
        public let text: String
        /// `true` beim Rückfall auf den englischen Registertitel (bzw. die NCT-Nummer).
        public let isEnglish: Bool
        /// `true`, wenn der Text aus `displayTexts` stammt (KI-Merkmal zeigen).
        public let isAIText: Bool

        public init(text: String, isEnglish: Bool, isAIText: Bool) {
            self.text = text
            self.isEnglish = isEnglish
            self.isAIText = isAIText
        }
    }

    /// Kurztitel (getrimmt, nicht leer) → Registertitel → offizieller Titel → NCT-Nummer.
    /// Die NCT-Nummer ist kein englischer Text (`isEnglish == false`, VoiceOver liest sie deutsch).
    public static func title(_ t: TrialEntry) -> Heading {
        if let short = nonEmpty(t.displayTexts?.shortTitleDe) {
            return Heading(text: short, isEnglish: false, isAIText: true)
        }
        if let english = nonEmpty(t.title) ?? nonEmpty(t.officialTitle) {
            return Heading(text: english, isEnglish: true, isAIText: false)
        }
        return Heading(text: t.nctId, isEnglish: false, isAIText: false)
    }

    /// Nur der deutsche Einzeiler; kein Rückfall auf `brief_summary`.
    public static func oneLiner(_ t: TrialEntry) -> String? {
        nonEmpty(t.displayTexts?.oneLinerDe)
    }

    /// `true`, sobald ein Text aus `displayTexts` angezeigt wird (Kurztitel oder Einzeiler), unabhängig von `origin`.
    /// Wo nur der Titel steht (Karte), genügt `title(_:).isAIText`.
    public static func isAIText(_ t: TrialEntry) -> Bool {
        title(t).isAIText || oneLiner(t) != nil
    }

    /// Akronym (getrimmt), sonst NCT-Nummer.
    public static func identifier(_ t: TrialEntry) -> String {
        nonEmpty(t.acronym) ?? t.nctId
    }

    /// „COPERNICUS · NCT06667076“ bzw. „NCT06667076“ ohne Akronym.
    public static func identifierLine(_ t: TrialEntry) -> String {
        guard let acronym = nonEmpty(t.acronym), acronym != t.nctId else { return t.nctId }
        return "\(acronym) · \(t.nctId)"
    }

    private static func nonEmpty(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}
