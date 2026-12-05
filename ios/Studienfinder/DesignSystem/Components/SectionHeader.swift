//  SectionHeader.swift
//  Studienfinder
//
//  Neutraler Abschnittskopf der Ergebnisse (Bauplan 2.4, 11.2, 11.3): Symbol + Statusname + Zahl, nie eine Farbe
//  als Bedeutung. `disclosure` macht den Kopf zum Auf-/Zuklappen (minHeight 56, Karte). Das (i) ist ein eigenes
//  Element „Erklärung zu {Titel}“. IDs vergibt der Aufrufer (`results.section.<section>`).

import SwiftUI

struct SectionHeader: View {
    enum Style {
        case plain
        case disclosure(isExpanded: Binding<Bool>)
    }

    let section: ResultSection
    let count: Int
    let style: Style
    let onInfo: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(section: ResultSection, count: Int, style: SectionHeader.Style = .plain, onInfo: (() -> Void)? = nil) {
        self.section = section
        self.count = count
        self.style = style
        self.onInfo = onInfo
    }

    var body: some View {
        HStack(spacing: Theme.Spacing.s10) {
            switch style {
            case .plain:
                headline
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Wording.Components.sectionHeader(section.title, count: count))
                    .accessibilityAddTraits(.isHeader)
            case .disclosure(let isExpanded):
                disclosureButton(isExpanded)
            }
            if let onInfo {
                Button(action: onInfo) {
                    Image(systemName: "info.circle")
                        .font(Typo.cardTitle)
                        .foregroundStyle(Palette.accent)
                        .frame(width: Theme.MinHeight.tap, height: Theme.MinHeight.tap)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Wording.Components.explanation(section.title))
            }
        }
        .padding(.top, Theme.Spacing.l)
        .padding(.bottom, Theme.Spacing.s)
    }

    private var headline: some View {
        HStack(spacing: Theme.Spacing.s10) {
            SectionStatusSymbol(section)
                .frame(width: 36, height: 36)
            if dynamicTypeSize.isAccessibilitySize {
                FlowLayout(spacing: Theme.Spacing.s) {
                    title
                    badge
                }
            } else {
                title
                badge
            }
            Spacer(minLength: 0)
        }
    }

    private var title: some View {
        Text(section.title)
            .font(Typo.cardTitle)
            .foregroundStyle(Palette.ink)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var badge: some View {
        Text("\(count)")
            .font(Typo.badge)
            .foregroundStyle(Palette.ink)
            .padding(.horizontal, 9)
            .frame(minWidth: 28)
            .background(Capsule().fill(Palette.card))
            .overlay(Capsule().strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
    }

    private func disclosureButton(_ isExpanded: Binding<Bool>) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.button)
        return Button {
            withAnimation(Motion.standard(reduceMotion)) {
                isExpanded.wrappedValue.toggle()
            }
        } label: {
            HStack(spacing: Theme.Spacing.s10) {
                headline
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Palette.inkSecondary)
                    .rotationEffect(.degrees(isExpanded.wrappedValue ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Theme.Spacing.m)
            .frame(maxWidth: .infinity, minHeight: Theme.MinHeight.primary)
            .background(shape.fill(Palette.card))
            .overlay(shape.strokeBorder(Palette.border, lineWidth: Theme.Stroke.hairline))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Wording.Components.sectionHeader(section.title, count: count))
        .accessibilityValue(isExpanded.wrappedValue ? Wording.Components.expanded : Wording.Components.collapsed)
        .accessibilityAddTraits([.isHeader, .isButton])
    }
}
