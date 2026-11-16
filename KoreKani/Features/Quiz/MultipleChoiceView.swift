import SwiftUI
import KoreanCore

/// Four options; tapping one answers at once (R5.4).
struct MultipleChoiceView: View {
    let question: Question
    /// The option the learner tapped, once answered.
    let chosenID: String?
    /// True while feedback is shown: options no longer react.
    let isAnswered: Bool
    let onChoose: (ChoiceOption) -> Void

    var body: some View {
        VStack(spacing: 12) {
            ForEach(question.options) { option in
                Button { onChoose(option) } label: {
                    HStack {
                        Text(option.text)
                            .font(.title3)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        mark(for: option)
                    }
                    .frame(maxWidth: .infinity, minHeight: 32)
                }
                .secondaryButtonStyle()
                .tint(tint(for: option))
                .disabled(isAnswered)
                .accessibilityIdentifier(identifier(for: option))
            }
        }
    }

    private func isRight(_ option: ChoiceOption) -> Bool { option.itemID == question.itemID }

    /// Says which option is right only under the UI-test launch argument (`UITestLaunch`).
    private func identifier(for option: ChoiceOption) -> String {
        #if DEBUG
        if UITestLaunch.isActive { return isRight(option) ? "mc-option-correct" : "mc-option-other" }
        #endif
        return "mc-option"
    }

    private func tint(for option: ChoiceOption) -> Color? {
        guard isAnswered else { return nil }
        if isRight(option) { return .green }
        return option.itemID == chosenID ? .red : nil
    }

    /// Icon next to the text so the result never rests on color alone (R11.5).
    @ViewBuilder private func mark(for option: ChoiceOption) -> some View {
        if isAnswered, isRight(option) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                .accessibilityLabel(Text("quiz.option.right", tableName: "Quiz"))
        } else if isAnswered, option.itemID == chosenID {
            Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                .accessibilityLabel(Text("quiz.option.wrong", tableName: "Quiz"))
        }
    }
}
