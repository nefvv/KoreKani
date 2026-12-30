import SwiftUI

/// A topic's symbol on a rounded square. The square is the theme colour moved towards the text
/// colour and the symbol has the surface colour, so it is light on dark in the light appearance and
/// the other way round in the dark one, on every design. Decorative: the row's name says it all.
struct SettingsIcon: View {
    let symbol: String
    let color: Color
    @Environment(\.theme) private var theme
    @ScaledMetric(relativeTo: .body) private var side = 30.0

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: side * 0.52, weight: .semibold))
            .foregroundStyle(theme.surface)
            .frame(width: side, height: side)
            .background(color.mix(with: theme.text, by: 0.3), in: RoundedRectangle(cornerRadius: side * 0.24, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// One row of the overview: icon, name, current value. At accessibility sizes the icon goes on top.
struct SettingsTopicRow: View {
    let topic: SettingsTopic
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            SettingsIcon(symbol: topic.symbol, color: topic.color(in: theme))
            VStack(alignment: .leading, spacing: 2) {
                Text(topic.title)
                    .foregroundStyle(theme.text)
                Text(verbatim: topic.summary(model))
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}
