import Catalog
import MapKit
import StudienfinderCore
import SwiftUI

/// Studienzentren in Deutschland (Spezifikation 5.5): rekrutierende Zentren nach Entfernung zum gewählten Wohnort
/// (lokal berechnet, Luftlinie), Kontakte als Telefon- und Mail-Links, Karte erst nach ausdrücklichem Tippen.
struct SitesView: View {
    let model: AppModel
    let nctId: String

    var body: some View {
        Group {
            if let trial = model.trial(for: nctId) {
                SitesContent(model: model, trial: trial)
            } else {
                ContentUnavailableView {
                    Label(ResultsWording.trialGoneTitle, systemImage: "doc.questionmark")
                } description: {
                    Text(ResultsWording.trialGoneText)
                }
            }
        }
        .navigationTitle(ResultsWording.sitesTitle)
        .navigationBarTitleDisplayMode(.inline)
        .exampleProfileMarker(model.isExampleProfile)
    }
}

/// Bezugspunkt für Entfernungen: `profile.home` (dieselbe Quelle wie die Engine), benannt nach dem gewählten Ort.
struct DistanceOrigin {
    let name: String
    let lat: Double
    let lon: Double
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
}

private struct SitesContent: View {
    let model: AppModel
    let trial: TrialEntry

    @State private var isMapVisible = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let origin = distanceOrigin
        let items = trial.sitesDe.enumerated()
            .map { index, site in SiteItem(id: index, site: site, km: SiteItem.distance(from: origin, to: site)) }
            .sorted(by: SiteItem.ordered)
        let recruiting = items.filter { RuleCodes.isRecruiting($0.site) }
        let others = items.filter { !RuleCodes.isRecruiting($0.site) }

        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.l) {
                ResultsCard {
                    Text(registryEnglish: trial.title)
                        .font(.headline)
                    Text(trial.nctId)
                        .font(.footnote.monospaced())
                        .foregroundStyle(Theme.Colors.secondaryText)
                    if let origin {
                        Label("Entfernungen ab \(origin.name), Luftlinie", systemImage: "location")
                            .font(.subheadline)
                    } else {
                        Label(ResultsWording.sitesNoPlace, systemImage: "mappin.slash")
                            .font(.subheadline)
                    }
                    Text(ResultsWording.sitesContactUse)
                        .font(.footnote)
                }

                ResultsSectionHeader(title: "Rekrutierende Zentren in Deutschland (\(recruiting.count))")
                if recruiting.isEmpty {
                    ResultsCard {
                        Text(ResultsWording.noRecruitingSite)
                            .font(.subheadline)
                    }
                }
                ForEach(recruiting) { item in
                    SiteCard(model: model, trial: trial, item: item, originName: origin?.name)
                }

                if !trial.centralContacts.isEmpty {
                    ResultsSectionHeader(title: "Zentrale Kontakte der Studie")
                    ResultsCard {
                        ForEach(Array(trial.centralContacts.enumerated()), id: \.offset) { index, contact in
                            if index > 0 { Divider() }
                            ContactLinksView(contact: contact)
                        }
                    }
                }

                mapSection(recruiting, origin: origin)

                if !others.isEmpty {
                    ResultsCard {
                        DisclosureGroup {
                            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                                ForEach(others) { item in
                                    Divider()
                                    SiteSummaryView(item: item, originName: origin?.name, showsStatus: true)
                                }
                            }
                        } label: {
                            ResultsDisclosureLabel(title: "Weitere Zentren, derzeit nicht rekrutierend (\(others.count))")
                        }
                    }
                }
            }
            .padding(Theme.Spacing.l)
            .readableContentWidth()
        }
        .background(Theme.Colors.groupedBackground)
    }

    private var distanceOrigin: DistanceOrigin? {
        guard let home = model.profile?.home else { return nil }
        let name = model.place?.name ?? ResultsFormat.nonEmpty(home.city) ?? "Ihrem Wohnort"
        return DistanceOrigin(name: name, lat: home.lat, lon: home.lon)
    }

    @ViewBuilder
    private func mapSection(_ recruiting: [SiteItem], origin: DistanceOrigin?) -> some View {
        let markers = recruiting.compactMap { item -> SiteMapMarker? in
            guard let lat = item.site.lat, let lon = item.site.lon else { return nil }
            return SiteMapMarker(
                id: item.id,
                name: ResultsFormat.nonEmpty(item.site.facility) ?? ResultsFormat.nonEmpty(item.site.city) ?? "Zentrum",
                coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon))
        }
        if !markers.isEmpty {
            ResultsSectionHeader(title: "Karte")
            ResultsCard {
                Text(ResultsWording.mapNotice)
                    .font(.footnote)
                if isMapVisible {
                    SitesMapView(markers: markers, home: origin)
                        .frame(height: 320)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
                } else {
                    Button {
                        withAnimation(reduceMotion ? nil : .default) { isMapVisible = true }
                    } label: {
                        Label(ResultsWording.showMap, systemImage: "map")
                    }
                    .buttonStyle(.secondaryAction)
                }
            }
        }
    }
}

/// Karte eines rekrutierenden Zentrums mit Kontakten und Kontakt-Vorlage.
private struct SiteCard: View {
    let model: AppModel
    let trial: TrialEntry
    let item: SiteItem
    let originName: String?

    var body: some View {
        ResultsCard {
            SiteSummaryView(item: item, originName: originName, showsStatus: false)
            let contacts = item.site.contacts ?? []
            ForEach(Array(contacts.enumerated()), id: \.offset) { _, contact in
                Divider()
                ContactLinksView(contact: contact)
            }
            Divider()
            NavigationLink {
                ContactView(model: model, nctId: trial.nctId, site: item.site)
            } label: {
                ResultsLinkLabel(title: "Kontakt-Vorlage für dieses Zentrum", systemImage: "envelope")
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
            Text(ResultsFormat.nonEmpty(item.site.facility) ?? "Zentrum ohne Namensangabe")
                .font(.headline)
            if let location = location {
                Text(location)
            }
            if let km = item.km {
                Label(
                    originName.map { "\(ResultsFormat.distance(km: km)) ab \($0)" } ?? ResultsFormat.distance(km: km),
                    systemImage: "location")
                    .font(.subheadline)
            }
            if showsStatus, let status = ResultsFormat.registryStatus(item.site.status) {
                Text("Status: \(status)")
                    .font(.subheadline)
            }
        }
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

/// Kontaktperson mit Telefon- und Mail-Link (nur im Kontext der Studie, keine durchsuchbare Personenliste).
struct ContactLinksView: View {
    let contact: Contact

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            if let name = ResultsFormat.nonEmpty(contact.name) {
                Text(name)
                    .font(.subheadline.weight(.semibold))
            }
            if let role = ResultsFormat.contactRole(contact.role) {
                Text(role)
                    .font(.footnote)
                    .foregroundStyle(Theme.Colors.secondaryText)
            }
            if let phone = ResultsFormat.nonEmpty(contact.phone), let url = ResultsFormat.phoneURL(phone) {
                Link(destination: url) {
                    Label(phone, systemImage: "phone")
                        .minimumTapTarget()
                }
                .accessibilityLabel("Anrufen: \(phone)")
            }
            if let email = ResultsFormat.nonEmpty(contact.email), let url = ResultsFormat.emailURL(email) {
                Link(destination: url) {
                    Label(email, systemImage: "envelope")
                        .minimumTapTarget()
                }
                .accessibilityLabel("E-Mail an \(email)")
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
                Marker(marker.name, systemImage: "cross.case", coordinate: marker.coordinate)
            }
            if let home {
                Marker(
                    "Wohnort: \(home.name)", systemImage: "house",
                    coordinate: CLLocationCoordinate2D(latitude: home.lat, longitude: home.lon)
                )
                .tint(.blue)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .accessibilityLabel("Karte der rekrutierenden Studienzentren")
    }
}
