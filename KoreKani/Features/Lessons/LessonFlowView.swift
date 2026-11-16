import SwiftUI

/// A lesson session (T6.3), presented by `RootView` as a `fullScreenCover` after
/// `startSession(.lessons)`. Close with `@Environment(\.dismiss)`.
///
/// Must (R4): take `model.lessonBatch()` once when it appears and keep it in `@State` (never
/// started automatically, R4.1); show the lesson cards inside `SessionContainer`: the shared
/// `WordCard(item:locale: model.content.locale)` (Korean, meaning, "Auch: …", word class, note,
/// examples collapsed behind "Beispiel anzeigen"), "2 / 5", "Weiter"/swipe/"Zurück", last card
/// "Quiz starten". Then run `model.makeLessonQuiz(items:)` (kept in `@State`) with the shared
/// `QuestionView` (`canCorrect: false`; `submit` returns `quiz.submit(answer)?.outcome` after
/// calling `model.passLesson(itemID:)` for its `passedItemID` right away; `onContinue` →
/// `quiz.advance()`; never `.id(question.id)` on it). R4.5–R4.8: leaving early ("X") keeps only
/// passed items, wrong answers change nothing. When the quiz is finished, dismiss (or show a
/// short done state – the flow's choice).
struct LessonFlowView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SessionContainer(progress: 0, onEnd: { dismiss() }) {
            Text(verbatim: "LessonFlowView")
        }
    }
}

#if DEBUG
#Preview {
    LessonFlowView().environment(AppModel.firstLaunch)
}
#endif
