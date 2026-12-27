import SwiftUI
import KoreanCore

/// A typed answer, German (Meaning) or Korean (Recall), on `AnswerTextField` (R10.3, R10.4).
/// The field stays in the tree between questions so the keyboard stays up.
struct TypingView: View {
    @Binding var text: String
    let facet: Facet
    let locale: String
    let isAnswered: Bool
    /// Bumped by the parent on a retry: shakes the field.
    let shake: Int
    /// The return key. Also called after the answer was judged: the parent decides what it does.
    let onSubmit: () -> Void

    @State private var keyboardFits = true

    var body: some View {
        VStack(spacing: 8) {
            AnswerTextField(
                text: $text,
                keyboardFits: $keyboardFits,
                facet: facet,
                locale: locale,
                accessibilityLabel: String(localized: "quiz.typing.label", table: "Quiz"),
                onSubmit: onSubmit
            )
            .frame(maxWidth: .infinity)
            .retryShake(trigger: shake)
            if !keyboardFits {
                KeyboardSwitchHint().frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}
