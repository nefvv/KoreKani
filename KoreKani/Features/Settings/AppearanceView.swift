import SwiftUI

/// "Design & Schrift" (R22.1, R22.4, design §16, §21): the mascot switch, the designs as small
/// preview tiles (pastel ones first) and the Korean font list with a sample. A choice applies at
/// once; the checkmark marks the selection (not colour alone). Pushed from `SettingsView`.
struct AppearanceView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title3) private var sampleSize = 22.0

    // A ScrollView with cards, not a Form: a Form scrolled back to the top whenever the Korean font
    // changed (every preview row re-renders), so the tapped row vanished from view.
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                mascotCard
                themeGroup(Text("settings.appearance.pastel", tableName: "Settings"), Self.pastel)
                themeGroup(Text("settings.appearance.classic", tableName: "Settings"), Self.classic)
                group(
                    Text("settings.appearance.section.font", tableName: "Settings"),
                    footer: Text("settings.appearance.font.footer", tableName: "Settings")
                ) {
                    ForEach(Array(KoreanFont.allCases.enumerated()), id: \.element) { index, font in
                        if index > 0 { Divider() }
                        fontRow(font)
                    }
                }
            }
            .padding()
        }
        .themedScreen()
        .navigationTitle(Text("settings.appearance.title", tableName: "Settings"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The raw values of the pastel designs (R22.7), in the order shown.
    private static let pastelOrder = ["bluete", "seoul", "jeju", "busan"]
    private static let pastel = pastelOrder.compactMap(ThemeID.init(rawValue:))
    private static let classic = ThemeID.allCases.filter { !pastelOrder.contains($0.rawValue) }

    private var mascotCard: some View {
        @Bindable var settings = model.settings
        return Card {
            Toggle(isOn: $settings.showsMascot) {
                Text("settings.mascot", tableName: "Settings")
                    .foregroundStyle(theme.text)
            }
            .accessibilityIdentifier("mascot-toggle")
        }
    }

    /// A heading and the tiles of some designs, two side by side (one at accessibility sizes).
    @ViewBuilder private func themeGroup(_ header: Text, _ ids: [ThemeID]) -> some View {
        if !ids.isEmpty {
            let columns = typeSize.isAccessibilitySize ? 1 : 2
            VStack(alignment: .leading, spacing: 8) {
                heading(header)
                Grid(alignment: .top, horizontalSpacing: 12, verticalSpacing: 12) {
                    ForEach(Array(stride(from: 0, to: ids.count, by: columns)), id: \.self) { start in
                        GridRow {
                            ForEach(ids[start..<min(start + columns, ids.count)]) { themeTile($0) }
                            // Keeps a lone last tile as wide as the others.
                            if columns == 2, start + 1 == ids.count {
                                Color.clear.gridCellUnsizedAxes([.horizontal, .vertical])
                            }
                        }
                    }
                }
            }
        }
    }

    private func heading(_ text: Text) -> some View {
        text
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(theme.secondaryText)
            .padding(.horizontal, 4)
            .accessibilityAddTraits(.isHeader)
    }

    /// A header, the rows on one themed card, and an optional footer (the look of a Form section).
    private func group<Rows: View>(_ header: Text, footer: Text? = nil, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            heading(header)
            Card {
                VStack(spacing: 0) { rows() }
            }
            if let footer {
                footer
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func themeTile(_ id: ThemeID) -> some View {
        let selected = model.settings.theme == id
        return Button {
            model.settings.theme = id
        } label: {
            VStack(spacing: 8) {
                ThemePreview(themeID: id, koreanFont: model.settings.koreanFont)
                    .accessibilityHidden(true)
                HStack(spacing: 6) {
                    Text(id.displayName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(theme.text)
                        .multilineTextAlignment(.center)
                    checkmark(selected)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity, alignment: .top)
            .background(theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(theme.tint, lineWidth: 2)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("theme-\(id.rawValue)")
    }

    private func fontRow(_ font: KoreanFont) -> some View {
        let selected = model.settings.koreanFont == font
        return Button {
            model.settings.koreanFont = font
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(font.displayName)
                        .font(.subheadline)
                        .foregroundStyle(theme.secondaryText)
                    Text(AttributedString.korean("학교 · 물 · 한국어"))
                        .hangulFont(font.font(size: sampleSize, weight: .regular))
                        .foregroundStyle(theme.text)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                checkmark(selected)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("font-\(font.rawValue)")
    }

    @ViewBuilder private func checkmark(_ selected: Bool) -> some View {
        if selected {
            Image(systemName: "checkmark.circle.fill")
                .font(.title3)
                .foregroundStyle(theme.tint)
                .accessibilityHidden(true)
        }
    }
}

/// A small picture of one design: its background, a card in its card style with "학교" in the
/// chosen Korean font, and an accent capsule. Drawn only from that design's tokens.
private struct ThemePreview: View {
    let themeID: ThemeID
    let koreanFont: KoreanFont
    @ScaledMetric(relativeTo: .title3) private var wordSize = 20.0

    var body: some View {
        let preview = themeID.theme
        VStack(spacing: 8) {
            Card {
                Text(AttributedString.korean("학교"))
                    .hangulFont(koreanFont.font(size: wordSize, weight: .semibold))
                    .foregroundStyle(preview.text)
                    .frame(maxWidth: .infinity)
            }
            .environment(\.theme, preview)
            .padding(.trailing, 4)
            Capsule()
                .fill(preview.primaryFill)
                .frame(width: 56, height: 12)
        }
        .padding(10)
        // Room below the card for the design's drawing (R22.7).
        .padding(.bottom, preview.backdrop == nil ? 0 : 56)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                preview.background
                if let backdrop = preview.backdrop { BackdropView(backdrop: backdrop) }
            }
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(preview.border, lineWidth: 1)
        }
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack { AppearanceView() }
        .appEnvironment(AppModel.nothingDue)
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    NavigationStack { AppearanceView() }
        .appEnvironment(AppModel.nothingDue)
        .preferredColorScheme(.dark)
}
#endif
