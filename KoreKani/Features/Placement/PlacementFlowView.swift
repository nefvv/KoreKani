import SwiftUI
import KoreanCore

/// The placement test (R14), presented by `RootView` as a `fullScreenCover` from onboarding
/// (R14.1) or from "Vorwissen" in Settings. Intro → questions (the shared `QuestionView`, one
/// instance, no `.id`) → result with "Übernehmen" / "Verwerfen".
struct PlacementFlowView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var flow: PlacementFlowModel?
    @Environment(\.theme) private var theme

    var body: some View {
        SessionContainer(progress: flow?.progress ?? 0, onEnd: { flow?.end() }, mood: MascotMood(outcome: flow?.outcome)) {
            if let flow {
                content(flow)
            }
        }
        .onAppear { if flow == nil { flow = PlacementFlowModel(model: model) } }
        .onChange(of: flow?.screen) { _, screen in
            if screen == .closed { dismiss() }
        }
    }

    @ViewBuilder
    private func content(_ flow: PlacementFlowModel) -> some View {
        switch flow.screen {
        case .intro:
            PlacementIntroView(onStart: flow.start)
        case .asking, .closed:
            if let question = flow.question {
                VStack(spacing: 0) {
                    if let level = flow.currentLevel {
                        Text("placement.level \(level)", tableName: "Placement")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(theme.secondaryText)
                            .padding(.top, 8)
                    }
                    QuestionView(
                        question: question,
                        outcome: flow.outcome,
                        canCorrect: flow.canCorrect,
                        submit: { flow.submit($0) },
                        onContinue: { flow.advance() },
                        onCorrect: { flow.correct() }
                    )
                }
            }
        case .result:
            PlacementResultView(flow: flow)
        }
    }
}

private struct PlacementIntroView: View {
    let onStart: () -> Void
    @Environment(\.theme) private var theme

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "checklist")
                    .font(.system(size: 56))
                    .foregroundStyle(theme.tint)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                Text("placement.intro.title", tableName: "Placement")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                Text("placement.intro.how", tableName: "Placement")
                Text("placement.intro.modes", tableName: "Placement")
                    .foregroundStyle(theme.secondaryText)
                Text("placement.intro.stop", tableName: "Placement")
                    .foregroundStyle(theme.secondaryText)
            }
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: onStart) {
                Text("placement.intro.start", tableName: "Placement")
            }
            .primaryButtonStyle()
            .padding()
        }
    }
}

private struct PlacementResultView: View {
    let flow: PlacementFlowModel
    @Environment(AppModel.self) private var model
    @Environment(\.theme) private var theme
    @Environment(\.feedbackPlayer) private var feedbackPlayer
    @State private var playedFinish = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: flow.lastPassedLevel == nil ? "flag.fill" : "star.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(theme.tint)
                    .accessibilityHidden(true)
                Text("placement.result.title", tableName: "Placement")
                    .font(.largeTitle.bold())
                    .accessibilityAddTraits(.isHeader)
                headline.font(.title2.weight(.semibold))
                detail.foregroundStyle(theme.secondaryText)
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 12) {
                if flow.lastPassedLevel != nil {
                    Button(action: flow.accept) {
                        Text("placement.result.accept", tableName: "Placement")
                    }
                    .primaryButtonStyle()
                    Button(action: flow.discard) {
                        Text("placement.result.discard", tableName: "Placement")
                    }
                    .secondaryButtonStyle()
                } else {
                    Button(action: flow.discard) {
                        Text("common.done")
                    }
                    .primaryButtonStyle()
                }
            }
            .padding()
        }
        .task {
            guard !playedFinish else { return }
            if let delay = QuizCues.delay(followsCue: true, sounds: model.settings.sounds) {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }
            }
            playedFinish = true
            feedbackPlayer.play(.finish)
        }
    }

    private var headline: Text {
        if let start = flow.startLevel {
            Text("placement.result.start \(start)", tableName: "Placement")
        } else {
            Text("placement.result.all", tableName: "Placement")
        }
    }

    private var detail: Text {
        if flow.lastPassedLevel == 1 {
            Text("placement.result.detail.first \(flow.wordsToMark)", tableName: "Placement")
        } else if let last = flow.lastPassedLevel {
            Text("placement.result.detail \(last) \(flow.wordsToMark)", tableName: "Placement")
        } else {
            Text("placement.result.none", tableName: "Placement")
        }
    }
}

#if DEBUG
#Preview("Einstufungstest") {
    PlacementFlowView().environment(AppModel.firstLaunch)
}
#endif
