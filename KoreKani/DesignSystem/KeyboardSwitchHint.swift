import SwiftUI

/// "Tastatur umstellen: 🌐": one line under an answer field when the active keyboard does not
/// fit the facet (design §9 fallback). Show it when `AnswerTextField`'s `keyboardFits` is false.
struct KeyboardSwitchHint: View {
    @Environment(\.theme) private var theme

    var body: some View {
        Text("answerfield.keyboardhint")
            .font(.footnote)
            .foregroundStyle(theme.secondaryText)
    }
}
