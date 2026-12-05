//  ProfileOverviewView.swift
//  Studienfinder
//
//  Einstieg des Profil-Tabs: Abschnitte mit Ausfüllstand (Symbol + Text) und Kurztext. Legt keinen eigenen
//  NavigationStack an (RootView umschließt jeden Tab mit einem). Öffnet den Abschnitt zu `model.profileFocus`
//  („Angabe ergänzen“ aus den Ergebnissen) und quittiert ihn mit `model.consumeProfileFocus()`.

import SwiftUI
import StudienfinderCore

struct ProfileOverviewView: View {
    let model: AppModel
    @State private var focusedSection: ProfileSection?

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
        .navigationTitle(ProfileWording.title)
        .navigationDestination(item: $focusedSection) { section in
            ProfileSectionEditor(model: model, section: section)
        }
        .onChange(of: model.profileFocus, initial: true) { _, focus in
            openFocus(focus)
        }
    }

    private func overview(_ summary: ProfileOverviewSummary) -> some View {
        List {
            if model.isExampleProfile {
                Section {
                    ProfileExampleNotice(model: model)
                }
            }

            Section {
                ProfileProgressHeader(complete: summary.completeCount, total: summary.visibleSections.count)
            }

            ForEach(ProfileOverviewGroup.allCases) { group in
                let sections = group.sections.filter(summary.isVisible)
                if !sections.isEmpty {
                    Section(group.rawValue) {
                        ForEach(sections) { section in
                            NavigationLink {
                                ProfileSectionEditor(model: model, section: section)
                            } label: {
                                ProfileOverviewRow(section: section, info: summary.info(for: section))
                            }
                            .accessibilityHint(model.isExampleProfile ? ProfileWording.rowHintView : ProfileWording.rowHintEdit)
                            .accessibilityIdentifier("profile.section.\(section.rawValue)")
                        }
                    }
                }
            }
        }
    }

    /// Öffnet den Abschnitt zur fehlenden Angabe und quittiert den Sprungwunsch.
    private func openFocus(_ focus: String?) {
        guard let focus else { return }
        let label = focus.trimmingCharacters(in: .whitespacesAndNewlines)
        if !label.isEmpty, model.profile != nil {
            focusedSection = ProfileSection.forMissingLabel(label, profile: model.profile)
        }
        model.consumeProfileFocus()
    }
}

/// „7 von 11 Abschnitten vollständig“ mit Fortschrittsbalken und Datenschutzhinweis.
private struct ProfileProgressHeader: View {
    let complete: Int
    let total: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text(ProfileWording.progress(complete: complete, total: total))
                .font(.headline)
            ProgressView(value: Double(complete), total: Double(max(total, 1)))
                .accessibilityHidden(true)
            Label {
                Text(ProfileWording.intro)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "lock.shield")
                    .accessibilityHidden(true)
            }
            .font(.footnote)
            .foregroundStyle(Theme.Colors.secondaryText)
        }
        .padding(.vertical, Theme.Spacing.xs)
        .accessibilityElement(children: .combine)
    }
}

/// Zeile der Übersicht: Symbol, Titel, Kurztext und Ausfüllstand.
private struct ProfileOverviewRow: View {
    let section: ProfileSection
    let info: ProfileSectionInfo
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = 28

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.m) {
            Image(systemName: section.systemImage)
                .foregroundStyle(Color.accentColor)
                .frame(width: iconWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(section.title)
                    .font(.body.weight(.semibold))
                Text(info.summary)
                    .font(.subheadline)
                    .foregroundStyle(Theme.Colors.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                ProfileStatusLabel(status: info.status)
            }
        }
        .padding(.vertical, Theme.Spacing.xs)
        .frame(minHeight: Theme.minTapTarget)
        .accessibilityElement(children: .combine)
    }
}
