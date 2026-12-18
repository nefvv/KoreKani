import SwiftUI

/// "Design & Schrift" (R22.1, R22.4, design §16): the five designs as small previews and the
/// Korean font list with a sample. A choice applies at once; the checkmark marks the selection
/// (not colour alone). Pushed from the "Darstellung" section of `SettingsView`.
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
                group(Text("settings.appearance.section.design", tableName: "Settings")) {
                    ForEach(Array(ThemeID.allCases.enumerated()), id: \.element) { index, id in
                        if index > 0 { Divider() }
                        themeRow(id)
                    }
                }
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

    /// A header, the rows on one themed card, and an optional footer (the look of a Form section).
    private func group<Rows: View>(_ header: Text, footer: Text? = nil, @ViewBuilder rows: () -> Rows) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            header
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.secondaryText)
                .padding(.horizontal, 4)
                .accessibilityAddTraits(.isHeader)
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

    private func themeRow(_ id: ThemeID) -> some View {
        let selected = model.settings.theme == id
        return Button {
            model.settings.theme = id
        } label: {
            // At accessibility sizes the name goes under the preview instead of wrapping beside it.
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout(spacing: 16))
            layout {
                ThemePreview(themeID: id, koreanFont: model.settings.koreanFont)
                    .frame(width: 124)
                    .accessibilityHidden(true)
                Text(id.displayName)
                    .font(.headline)
                    .foregroundStyle(theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                checkmark(selected)
            }
            .padding(.vertical, 10)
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
        .frame(maxWidth: .infinity)
        .background(preview.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
