/// Top-Level-Domains, die auf eine Stelle in EU oder EWR hindeuten (Heuristik für `isLikelyOutsideEU`).
enum EUDomains {
    static let topLevelDomains: Set<String> = euMemberStates.union(eeaStates).union(euWide).union(outermostRegions)
        .union(regional)

    /// Länderkennungen der 27 EU-Mitgliedstaaten.
    private static let euMemberStates: Set<String> = [
        "at", "be", "bg", "cy", "cz", "de", "dk", "ee", "es", "fi", "fr", "gr", "hr", "hu", "ie", "it", "lt",
        "lu", "lv", "mt", "nl", "pl", "pt", "ro", "se", "si", "sk",
    ]

    /// EWR-Staaten außerhalb der EU (DSGVO gilt dort ebenfalls).
    private static let eeaStates: Set<String> = ["is", "li", "no"]

    /// .eu in lateinischer, griechischer (.ευ) und kyrillischer (.ею) Schrift, dazu .ελ (Griechenland).
    private static let euWide: Set<String> = ["eu", "xn--qxa6a", "xn--e1a4c", "xn--qxam"]

    /// Gebiete in äußerster Randlage und Åland, die zur EU gehören, aber eigene Kennungen haben.
    private static let outermostRegions: Set<String> = ["re", "gp", "mq", "gf", "yt", "mf", "ax"]

    /// Häufige regionale Domains in der EU.
    private static let regional: Set<String> = [
        "berlin", "hamburg", "bayern", "koeln", "cologne", "nrw", "ruhr", "saarland", "wien", "tirol",
        "amsterdam", "brussels", "vlaanderen", "gent", "paris", "alsace", "bzh", "corsica", "cat", "eus", "gal",
        "madrid", "barcelona", "frl", "helsinki", "stockholm",
    ]
}
