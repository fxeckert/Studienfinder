//  ProfileOverviewView.swift
//  Studienfinder
//
//  „Alle Angaben“ (Bauplan 5.7): alle 11 Abschnitte mit Kurztext und Ausfüllstand, jeweils als `ListRowLabel` zum
//  Detail-Editor. Erreichbar über „Mein Weg“ → „Alle Angaben ansehen“ und über die Steckbriefe. Legt keinen eigenen
//  NavigationStack an. Im Beispielmodus: FIKTIV-Leiste und oben der Hinweis mit „Eigenes Profil anlegen“.
//  IDs: Zeilen `profile.section.<raw>`.

import SwiftUI
import StudienfinderCore

struct ProfileOverviewView: View {
    let model: AppModel

    var body: some View {
        Group {
            if let profile = model.profile {
                overview(ProfileOverviewSummary(profile: profile, placeName: model.state?.placeName))
            } else {
                ContentUnavailableView(
                    ProfileWording.noProfileTitle,
                    systemImage: "person.crop.circle.badge.questionmark",
                    description: Text(ProfileWording.noProfileBody)
                )
            }
        }
        .background(Palette.page)
        .navigationTitle(ProfileWording.title)
        // Über der FIKTIV-Leiste zeichnet iOS 26 keinen großen Titel (4.5).
        .navigationBarTitleDisplayMode(model.showsFictionalMarker ? .inline : .large)
        .exampleProfileMarker(model.showsFictionalMarker)
    }

    private func overview(_ summary: ProfileOverviewSummary) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                if model.isExampleProfile {
                    ProfileExampleNotice(model: model)
                        .sfCard(padding: Theme.Spacing.l)
                } else {
                    Label {
                        Text(ProfileWording.allDetailsIntro)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "lock.shield")
                            .accessibilityHidden(true)
                    }
                    .font(Typo.secondary)
                    .foregroundStyle(Palette.inkSecondary)
                }

                ForEach(ProfileOverviewGroup.allCases) { group in
                    let sections = group.sections.filter(summary.isVisible)
                    if !sections.isEmpty {
                        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
                            Text(group.rawValue)
                                .font(Typo.cardTitle)
                                .foregroundStyle(Palette.inkSecondary)
                                .accessibilityAddTraits(.isHeader)
                            ForEach(sections) { section in
                                row(section, info: summary.info(for: section))
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.l)
            .readableContentWidth()
        }
    }

    private func row(_ section: ProfileSection, info: ProfileSectionInfo) -> some View {
        NavigationLink {
            ProfileSectionEditor(model: model, section: section)
        } label: {
            // „Vollständig“ zeigt der Haken; nur „Teilweise ausgefüllt“ und „Noch offen“ stehen als Text dabei.
            ListRowLabel(
                title: section.title,
                subtitle: info.status == .complete ? info.summary : "\(info.summary) · \(info.status.title)",
                symbol: section.stationGlyph.map { .station($0) },
                systemImage: section.stationGlyph == nil ? section.systemImage : nil,
                isDone: info.status == .complete
            )
        }
        .buttonStyle(.plain)
        // VoiceOver sagt beim Haken weiter „Vollständig“ (statt „erledigt“ aus ListRowLabel).
        .accessibilityValue(info.status == .complete ? info.status.title : "")
        .accessibilityHint(model.isExampleProfile ? ProfileWording.rowHintView : ProfileWording.rowHintEdit)
        .accessibilityIdentifier("profile.section.\(section.rawValue)")
    }
}
