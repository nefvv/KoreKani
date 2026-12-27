import SwiftUI
import KoreanCore

/// One word row: Korean, primary meaning, stage as icon + name in the group color. At
/// accessibility text sizes the stage moves below the word so nothing gets squeezed.
struct BrowseRow: View {
    let item: ContentItem
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.theme) private var theme

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        layout {
            VStack(alignment: .leading, spacing: 2) {
                KoreanText(item.korean, size: .body)
                Text(item.meaning(for: model.content.locale).primary)
                    .font(.subheadline)
                    .foregroundStyle(theme.secondaryText)
            }
            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }
            if let state = model.state(for: item.id) {
                StageChip(stage: state.stage)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
