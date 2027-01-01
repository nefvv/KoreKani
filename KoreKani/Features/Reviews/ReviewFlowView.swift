import SwiftUI
import KoreanCore

/// A review session (T6.5), presented by `RootView` as a `fullScreenCover`. Builds one session
/// when it appears and drives the shared `QuestionView` (one instance, no `.id`, so the
/// keyboard stays up). Ends with `ReviewSummaryView`, or closes at once when nothing was
/// determined. With `practice` set it runs a practice session instead (R15): same questions,
/// nothing saved, a summary without stage changes.
struct ReviewFlowView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.pronouncer) private var pronouncer
    @State private var flow: ReviewFlowModel?
    private let practice: PracticeKind?

    init(practice: PracticeKind? = nil) {
        self.practice = practice
    }

    var body: some View {
        Group {
            if let flow {
                content(flow)
            } else {
                Color.clear
            }
        }
        .themedScreen()
        .onAppear { if flow == nil { flow = makeFlow() } }
    }

    private func makeFlow() -> ReviewFlowModel {
        if let practice {
            return ReviewFlowModel(
                session: model.makePracticeSession(practice, canSpeak: pronouncer.isAvailable),
                allowCorrection: { [model] in model.allowCorrection },
                save: { _ in },
                storeSynonym: { [model] in model.addSynonym(itemID: $0, $1) },
                isPractice: true,
                practiceFinished: { [model] in model.recordPracticeFinished() }
            )
        }
        return ReviewFlowModel(
            session: model.makeReviewSession(canSpeak: pronouncer.isAvailable),
            allowCorrection: { [model] in model.allowCorrection },
            save: { [model] in model.save($0) },
            storeSynonym: { [model] in model.addSynonym(itemID: $0, $1) }
        )
    }

    @ViewBuilder
    private func content(_ flow: ReviewFlowModel) -> some View {
        switch flow.screen {
        case .summary:
            NavigationStack {
                ReviewSummaryView(results: flow.results, isPractice: flow.isPractice) { dismiss() }
            }
        case .asking, .closed:
            SessionContainer(progress: flow.progress, onEnd: { flow.end() }, onWrapUp: flow.canWrapUp ? { flow.wrapUp() } : nil, mood: MascotMood(outcome: flow.outcome)) {
                if let question = flow.question {
                    QuestionView(
                        question: question,
                        outcome: flow.outcome,
                        canRetype: flow.canRetype,
                        submit: { flow.submit($0) },
                        onContinue: { flow.advance() },
                        onRetype: { flow.retype() },
                        onAddSynonym: { flow.addSynonym($0) },
                        stageChange: flow.stageChange
                    )
                } else {
                    Color.clear
                }
            }
            .onChange(of: flow.screen, initial: true) { _, screen in
                if screen == .closed { dismiss() }
            }
        }
    }
}

#if DEBUG
#Preview("Frage") {
    ReviewFlowView().environment(AppModel.reviewsAndLessons)
}

#Preview("Üben") {
    ReviewFlowView(practice: .harvested).environment(AppModel.everythingLearned)
}

#Preview("Nichts fällig") {
    ReviewFlowView().environment(AppModel.nothingDue)
}
#endif
