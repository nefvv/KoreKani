import SwiftUI
import KoreanCore

/// The end-of-session summary (R5.10): ✓/✗ counts, items that went up or down with their new
/// stage, one primary "Fertig". After practice (R15.3) only the counts and a note that stages
/// stay unchanged.
struct ReviewSummaryView: View {
    let results: [ItemResult]
    var isPractice = false
    let onDone: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.theme) private var theme
    @Environment(\.showsMascot) private var showsMascot
    @Environment(\.feedbackPlayer) private var feedbackPlayer
    @State private var playedFinish = false

    var body: some View {
        let summary = ReviewSummary(results: results)
        List {
            if showsMascot {
                // Celebrates a mostly right session, otherwise just stands by (R30.2: never blames).
                Section {
                    MascotView(mood: summary.correct > summary.wrong ? .celebrating : .idle, size: 110)
                        .frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.clear)
            }
            Section {
                Label {
                    Text("reviews.summary.correct \(summary.correct)", tableName: "Reviews")
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.success)
                }
                Label {
                    Text("reviews.summary.wrong \(summary.wrong)", tableName: "Reviews")
                } icon: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(theme.error)
                }
            }
            .listRowBackground(theme.surface)
            if isPractice {
                Section {
                    Text("reviews.practice.unchanged", tableName: "Reviews")
                        .foregroundStyle(theme.secondaryText)
                }
                .listRowBackground(theme.surface)
            } else {
                stageSections(summary)
            }
        }
        .themedList()
        .safeAreaInset(edge: .bottom) {
            Button(action: onDone) {
                Text("common.done").frame(maxWidth: .infinity)
            }
            .primaryButtonStyle()
            .padding()
        }
        .navigationTitle(Text("reviews.summary.title", tableName: "Reviews"))
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard !playedFinish else { return }
            // In speed mode the last right chime is still sounding.
            if let delay = QuizCues.delay(followsCue: true, sounds: model.settings.sounds) {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }
            }
            playedFinish = true
            feedbackPlayer.play(.finish)
        }
    }

    @ViewBuilder
    private func stageSections(_ summary: ReviewSummary) -> some View {
        if !summary.promoted.isEmpty {
            section(Text("reviews.summary.up", tableName: "Reviews"), summary.promoted)
        }
        if !summary.demoted.isEmpty {
            section(Text("reviews.summary.down", tableName: "Reviews"), summary.demoted)
        }
    }

    private func section(_ title: Text, _ items: [ItemResult]) -> some View {
        Section {
            ForEach(items) { result in
                // At accessibility sizes the word and the chip stack, so neither gets truncated.
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                    : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    if let item = model.item(for: result.itemID) {
                        KoreanText(item.korean, size: .headline)
                    }
                    if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }
                    StageChip(stage: result.stageAfter)
                }
                .accessibilityElement(children: .combine)
            }
        } header: {
            title
        }
        .listRowBackground(theme.surface)
    }
}

#if DEBUG
#Preview("Auf und ab") {
    let model = AppModel.reviewsAndLessons
    let ids = model.content.allItems.prefix(4).map(\.id)
    return NavigationStack {
        ReviewSummaryView(results: [
            ItemResult(itemID: ids[0], stageBefore: 1, incorrectAnswers: 0),
            ItemResult(itemID: ids[1], stageBefore: 4, incorrectAnswers: 0),
            ItemResult(itemID: ids[2], stageBefore: 5, incorrectAnswers: 3),
            ItemResult(itemID: ids[3], stageBefore: 3, incorrectAnswers: 1),
        ], onDone: {})
    }
    .environment(model)
}

#Preview("Leer") {
    NavigationStack { ReviewSummaryView(results: [], onDone: {}) }
        .environment(AppModel.reviewsAndLessons)
}
#endif
