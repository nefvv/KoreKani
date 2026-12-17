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

    @Environment(\.theme) private var theme

    var body: some View {
        VStack(spacing: 12) {
            ForEach(question.options) { option in
                Button { onChoose(option) } label: {
                    HStack {
                        optionText(option)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        mark(for: option)
                    }
                    .frame(maxWidth: .infinity, minHeight: 32)
                }
                .buttonStyle(OptionButtonStyle(state: state(for: option)))
                .frame(maxWidth: .infinity)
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

    private func state(for option: ChoiceOption) -> OptionButtonStyle.State {
        guard isAnswered else { return .idle }
        if isRight(option) { return .right }
        return option.itemID == chosenID ? .wrong : .idle
    }

    /// A Recall question offers Korean words: those go through the Korean font, tagged `ko`.
    @ViewBuilder private func optionText(_ option: ChoiceOption) -> some View {
        if question.facet == .recall {
            KoreanText(option.text, size: .headline)
        } else {
            Text(option.text).font(.title3)
        }
    }

    /// Icon next to the text so the result never rests on color alone (R11.5).
    @ViewBuilder private func mark(for option: ChoiceOption) -> some View {
        if isAnswered, isRight(option) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.success)
                .accessibilityLabel(Text("quiz.option.right", tableName: "Quiz"))
        } else if isAnswered, option.itemID == chosenID {
            Image(systemName: "xmark.circle.fill").foregroundStyle(theme.error)
                .accessibilityLabel(Text("quiz.option.wrong", tableName: "Quiz"))
        }
    }
}

/// A rounded surface option with a soft bottom edge; right and wrong answers get a tinted fill
/// and outline (the checkmark / cross next to the text carries the meaning as well).
private struct OptionButtonStyle: ButtonStyle {
    enum State { case idle, right, wrong }
    let state: State
    @Environment(\.theme) private var theme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let tint: Color? = switch state {
        case .idle: nil
        case .right: theme.success
        case .wrong: theme.error
        }
        configuration.label
            .foregroundStyle(theme.text)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(shape.fill(theme.surface))
            .background { if let tint { shape.fill(tint.opacity(0.22)) } }
            .overlay(shape.strokeBorder(tint ?? theme.border, lineWidth: tint == nil ? 1 : 2))
            .background(shape.fill(tint ?? theme.border).offset(y: 3))
            .padding(.bottom, 3)
            .offset(y: configuration.isPressed ? 2 : 0)
            .opacity(isEnabled || state != .idle ? 1 : 0.6)
            .contentShape(shape)
    }
}
