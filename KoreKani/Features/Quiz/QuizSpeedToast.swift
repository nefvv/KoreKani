import SwiftUI
import KoreanCore

/// The small floating notice of speed mode (R18.2): "Richtig", with ↑ / ↓ and the new stage when
/// the word moved. Icon and text, never color alone. `QuestionView` owns, shows and hides it.
struct QuizSpeedToast: View {
    let notice: QuizSpeedNotice
    @Environment(\.theme) private var theme

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.success)
            Text("quiz.speed.correct", tableName: "Quiz")
            if case .moved(let change) = notice {
                let color: Color = change.direction == .up ? theme.success : theme.warning
                HStack(spacing: 4) {
                    Image(systemName: change.direction == .up ? "arrow.up" : "arrow.down")
                        .foregroundStyle(color)
                    Text(change.stage.displayName)
                }
            }
        }
        .font(.callout.weight(.semibold))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .foregroundStyle(theme.text)
        .background(theme.surface, in: Capsule())
        .overlay(Capsule().strokeBorder(theme.border))
        .shadow(color: theme.text.opacity(0.12), radius: 6, y: 2)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        // Announced through `QuizAnnouncer`; hidden here so it is not read twice.
        .accessibilityHidden(true)
    }
}

#if DEBUG
#Preview("Notice: up") {
    QuizSpeedToast(notice: .moved(StageChange(from: 1, to: 2)))
}

#Preview("Notice: down") {
    QuizSpeedToast(notice: .moved(StageChange(from: 6, to: 5)))
}

#Preview("Notice: plain") {
    QuizSpeedToast(notice: .plain)
}

#Preview("Notice: dark") {
    QuizSpeedToast(notice: .moved(StageChange(from: 1, to: 2)))
        .padding()
        .background(Color(.systemBackground))
        .preferredColorScheme(.dark)
}

#Preview("Notice: accessibility size") {
    QuizSpeedToast(notice: .moved(StageChange(from: 6, to: 5)))
        .environment(\.dynamicTypeSize, .accessibility3)
}

#Preview("Notice over a question") {
    QuestionView(question: Question.previewMeaning, outcome: nil, canCorrect: false, submit: { _ in nil }, onContinue: {}, onCorrect: {})
        .overlay(alignment: .top) { QuizSpeedToast(notice: .moved(StageChange(from: 1, to: 2))) }
        .environment(AppModel.firstLaunch)
}
#endif
