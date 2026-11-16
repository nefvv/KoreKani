import SwiftUI

/// A review session (T6.5), presented by `RootView` as a `fullScreenCover` after
/// `startSession(.reviews)`. Close with `@Environment(\.dismiss)`.
///
/// Must (R5): build `model.makeReviewSession()` once when it appears and keep it in `@State`;
/// drive it inside `SessionContainer(progress: session.progress, …)` with the shared
/// `QuestionView`: `outcome: session.lastOutcome`, `canCorrect: session.canCorrectLast &&
/// model.allowCorrection`, `submit` calls `session.submit(answer)`, saves its `completed` with
/// `model.save(_:)` right away (R5.9) and returns its `outcome`; `onContinue` → `advance()`;
/// `onCorrect` → `correctLast()` and save its `completed`. Never `.id(question.id)` on it.
/// The "X" ("Beenden") calls `session.end()`; with no result yet just dismiss (no summary),
/// otherwise show the summary. When the session finishes by itself, show the summary too.
///
/// `ReviewSummaryView` (own file here, R5.10): from `session.results` (`ItemResult`:
/// `isCorrect`, `stageBefore`, `stageAfter`; the item via `model.item(for:)`): ✓/✗ counts,
/// "Aufgestiegen" (`stageAfter > stageBefore`) and "Abgestiegen" (`<`) lists with the Korean
/// word and `StageChip(stage: result.stageAfter)`, primary button "Fertig" → dismiss.
struct ReviewFlowView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SessionContainer(progress: 0, onEnd: { dismiss() }) {
            Text(verbatim: "ReviewFlowView")
        }
    }
}

#if DEBUG
#Preview {
    ReviewFlowView().environment(AppModel.reviewsAndLessons)
}
#endif
