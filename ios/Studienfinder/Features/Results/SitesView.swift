import Catalog
import MapKit
import StudienfinderCore
import SwiftUI

/// Zentren einer Studie (Bauplan 6.6, Spezifikation 5.5). Logik unverändert: Bezugspunkt ist `profile.home` (ohne
/// Standortzugriff), Luftlinie je Zentrum, Sortierung nach Entfernung, zentrale Kontakte, nicht rekrutierende Zentren
/// eingeklappt, Karte erst nach ausdrücklichem Tippen. „Anfrage an dieses Zentrum“ nur mit eigenem Profil; im Beispiel
/// ausgeblendet. Hat das Zentrum keine eigene E-Mail-Adresse, sagt eine Unterzeile, dass die Anfrage an den zentralen
/// Kontakt der Studie geht (`ContactRecipient`). `tel:`/`mailto:` ohne Inhalt bleiben auch im Beispiel.
/// ID `sites.view`.
struct SitesView: View {
    let model: AppModel
    let nctId: String

    var body: some View {
        TrialPage(model: model, nctId: nctId, title: ResultsWording.sitesTitle, viewID: "sites.view") { trial, _ in
            SitesContent(model: model, trial: trial)
        }
    }
}

/// Bezugspunkt für Entfernungen: `profile.home` (dieselbe Quelle wie die Engine), benannt nach dem gewählten Ort.
struct DistanceOrigin {
    let name: String
    let lat: Double
    let lon: Double

    /// Wohnort des Profils; ohne Wohnort `nil`.
    @MainActor
    static func from(_ model: AppModel) -> DistanceOrigin? {
        guard let home = model.profile?.home else { return nil }
        let name = model.place?.name ?? ResultsFormat.nonEmpty(home.city) ?? ResultsWording.yourHome
        return DistanceOrigin(name: name, lat: home.lat, lon: home.lon)
    }
}

/// Ein Zentrum mit (optional) berechneter Entfernung.
struct SiteItem: Identifiable {
    let id: Int
    let site: Site
    let km: Double?

    /// Luftlinie zum Wohnort; ohne Wohnort oder Koordinaten des Zentrums `nil`.
    static func distance(from origin: DistanceOrigin?, to site: Site) -> Double? {
        guard let origin, let lat = site.lat, let lon = site.lon else { return nil }
        return ResultsGeo.haversineKm(lat1: origin.lat, lon1: origin.lon, lat2: lat, lon2: lon)
    }

    /// Nach Entfernung (ohne Entfernung zuletzt), dann Ort und Name.
    static func ordered(_ lhs: SiteItem, _ rhs: SiteItem) -> Bool {
        switch (lhs.km, rhs.km) {
        case let (left?, right?) where left != right: return left < right
        case (.some, nil): return true
        case (nil, .some): return false
        default:
            let leftKey = (lhs.site.city ?? "", lhs.site.facility ?? "")
            let rightKey = (rhs.site.city ?? "", rhs.site.facility ?? "")
            return leftKey < rightKey
        }
    }

    /// Alle deutschen Zentren der Studie, sortiert nach `ordered`.
    static func items(for trial: TrialEntry, origin: DistanceOrigin?) -> [SiteItem] {
        trial.sitesDe.enumerated()
            .map { index, site in SiteItem(id: index, site: site, km: distance(from: origin, to: site)) }
            .sorted(by: ordered)
    }
}

private struct SitesContent: View {
    let model: AppModel
    let trial: TrialEntry

    @State private var isMapVisible = false
    @State private var areOthersExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let origin = DistanceOrigin.from(model)
        let items = SiteItem.items(for: trial, origin: origin)
        let recruiting = items.filter { RuleCodes.isRecruiting($0.site) }
        let others = items.filter { !RuleCodes.isRecruiting($0.site) }

        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Label {
                Text(origin.map { ResultsWording.distancesFrom($0.name) } ?? ResultsWording.sitesNoPlace)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: origin == nil ? "mappin.slash" : "mappin")
                    .foregroundStyle(Palette.accent)
                    .accessibilityHidden(true)
            }
            .font(Typo.secondary)
            .foregroundStyle(Palette.inkSecondary)
            ResultsNote(text: ResultsWording.sitesContactUse)
        }

        ResultsSectionHeader(title: ResultsWording.recruitingSitesTitle(recruiting.count))
        if recruiting.isEmpty {
            ResultsCard {
                Text(ResultsWording.noRecruitingSite)
                    .font(Typo.body)
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        ForEach(recruiting) { item in
            SiteCard(model: model, trial: trial, item: item, originName: origin?.name)
        }

        if !trial.centralContacts.isEmpty {
            ResultsSectionHeader(title: ResultsWording.centralContactsTitle)
            ResultsCard {
                ForEach(Array(trial.centralContacts.enumerated()), id: \.offset) { index, contact in
                    if index > 0 { Divider() }
                    ContactLinksView(contact: contact)
                }
            }
        }

        mapSection(recruiting, origin: origin)

        if !others.isEmpty {
            DisclosureGroup(isExpanded: $areOthersExpanded.animation(Motion.standard(reduceMotion))) {
                VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                    ForEach(others) { item in
                        Divider()
                        SiteSummaryView(item: item, originName: origin?.name, showsStatus: true)
                    }
                }
            } label: {
                ResultsDisclosureLabel(title: ResultsWording.otherSitesTitle(others.count))
            }
            .tint(Palette.inkSecondary)
            .sfCard()
            .accessibilityIdentifier("sites.others")
        }
    }

    @ViewBuilder
    private func mapSection(_ recruiting: [SiteItem], origin: DistanceOrigin?) -> some View {
        let markers = recruiting.compactMap { item -> SiteMapMarker? in
            guard let lat = item.site.lat, let lon = item.site.lon else { return nil }
            return SiteMapMarker(
                id: item.id,
                name: ResultsFormat.nonEmpty(item.site.facility) ?? ResultsFormat.nonEmpty(item.site.city)
                    ?? ResultsWording.siteFallbackName,
                coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon))
        }
        if !markers.isEmpty {
            ResultsSectionHeader(title: ResultsWording.mapTitle)
            ResultsCard {
                ResultsNote(text: ResultsWording.mapNotice)
                if isMapVisible {
                    SitesMapView(markers: markers, home: origin)
                        .frame(height: 320)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous))
                } else {
                    Button {
                        withAnimation(Motion.standard(reduceMotion)) { isMapVisible = true }
                    } label: {
                        Label(ResultsWording.showMap, systemImage: "map")
                    }
                    .buttonStyle(.secondaryFullWidth)
                    .accessibilityIdentifier("sites.showMap")
                }
            }
        }
    }
}

/// Karte eines rekrutierenden Zentrums mit Kontakten und – nur mit eigenem Profil – „Anfrage an dieses Zentrum“.
private struct SiteCard: View {
    let model: AppModel
    let trial: TrialEntry
    let item: SiteItem
    let originName: String?

    /// Unterzeile von „Anfrage an dieses Zentrum“, wenn das Zentrum keine eigene Adresse hat.
    private var requestRoute: String? {
        switch ContactRecipient.route(site: item.site, trial: trial) {
        case .site: nil
        case .centralContact: ResultsWording.requestViaCentralContact
        case .noAddress: ResultsWording.requestWithoutAddress
        }
    }

    var body: some View {
        ResultsCard {
            HStack(alignment: .top, spacing: Theme.Spacing.m) {
                CenterBadge()
                SiteSummaryView(item: item, originName: originName, showsStatus: false)
            }
            let contacts = item.site.contacts ?? []
            ForEach(Array(contacts.enumerated()), id: \.offset) { _, contact in
                Divider()
                ContactLinksView(contact: contact)
            }
            // Kein Kontakt-Einstieg mit dem fiktiven Beispielprofil (Bauplan 4.5, 6.6).
            if !model.isExampleProfile {
                Divider()
                let route = requestRoute
                NavigationLink {
                    ContactView(model: model, nctId: trial.nctId, site: item.site)
                } label: {
                    HStack(spacing: Theme.Spacing.s) {
                        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                            Label(ResultsWording.requestToSite, systemImage: "envelope")
                                .font(Typo.link)
                                .foregroundStyle(Palette.accent)
                            if let route {
                                Text(route)
                                    .font(Typo.secondary)
                                    .foregroundStyle(Palette.inkSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Palette.inkSecondary)
                            .accessibilityHidden(true)
                    }
                    .frame(minHeight: Theme.MinHeight.tap)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("sites.request.\(item.id)")
            }
        }
    }
}

/// Name, Ort, Entfernung und (optional) Status eines Zentrums.
private struct SiteSummaryView: View {
    let item: SiteItem
    let originName: String?
    let showsStatus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(ResultsFormat.nonEmpty(item.site.facility) ?? ResultsWording.siteWithoutName)
                .font(Typo.cardTitle)
                .foregroundStyle(Palette.ink)
            if let location {
                Text(location)
                    .font(Typo.body)
                    .foregroundStyle(Palette.ink)
            }
            if let km = item.km {
                PlaceLine(text: ResultsWording.distance(ResultsFormat.distance(km: km), from: originName))
            }
            if showsStatus, let status = ResultsFormat.registryStatus(item.site.status) {
                Text(ResultsWording.siteStatus(status))
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var location: String? {
        let text = [ResultsFormat.nonEmpty(item.site.zip), ResultsFormat.nonEmpty(item.site.city)]
            .compactMap(\.self)
            .joined(separator: " ")
        return text.isEmpty ? nil : text
    }
}

/// Kontaktperson mit Telefon- und Mail-Link (nur im Kontext der Studie, keine durchsuchbare Personenliste). Die Links
/// tragen nur Nummer bzw. Adresse, keinen Inhalt.
struct ContactLinksView: View {
    let contact: Contact

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            if let name = ResultsFormat.nonEmpty(contact.name) {
                Text(name)
                    .font(Typo.meta)
                    .foregroundStyle(Palette.ink)
            }
            if let role = ResultsFormat.contactRole(contact.role) {
                Text(role)
                    .font(Typo.footnote)
                    .foregroundStyle(Palette.inkSecondary)
            }
            if let phone = ResultsFormat.nonEmpty(contact.phone), let url = ResultsFormat.phoneURL(phone) {
                Link(destination: url) {
                    Label(phone, systemImage: "phone")
                        .font(Typo.link)
                        .foregroundStyle(Palette.accent)
                        .minimumTapTarget()
                }
                .accessibilityLabel(ResultsWording.callAccessibility(phone))
            }
            if let email = ResultsFormat.nonEmpty(contact.email), let url = ResultsFormat.emailURL(email) {
                Link(destination: url) {
                    Label(ResultsFormat.wrappableAddress(email), systemImage: "envelope")
                        .font(Typo.link)
                        .foregroundStyle(Palette.accent)
                        .fixedSize(horizontal: false, vertical: true)
                        .minimumTapTarget()
                }
                .accessibilityLabel(ResultsWording.mailAccessibility(email))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Karte

struct SiteMapMarker: Identifiable {
    let id: Int
    let name: String
    let coordinate: CLLocationCoordinate2D
}

/// MapKit-Karte der Zentren; wird erst nach „Karte anzeigen“ erzeugt (Kartenkacheln lädt Apple).
struct SitesMapView: View {
    let markers: [SiteMapMarker]
    let home: DistanceOrigin?

    var body: some View {
        Map(initialPosition: .automatic) {
            ForEach(markers) { marker in
                Marker(marker.name, systemImage: "building.2.fill", coordinate: marker.coordinate)
                    .tint(Palette.accent)
            }
            if let home {
                Marker(
                    ResultsWording.homeMarker(home.name), systemImage: "house",
                    coordinate: CLLocationCoordinate2D(latitude: home.lat, longitude: home.lon)
                )
                .tint(Palette.teal)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .accessibilityLabel(ResultsWording.mapAccessibilityLabel)
    }
}
