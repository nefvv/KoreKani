import SwiftUI

/// "Tastatur umstellen: 🌐": one line under an answer field when the active keyboard does not
/// fit the facet (design §9 fallback). Show it when `AnswerTextField`'s `keyboardFits` is false.
struct KeyboardSwitchHint: View {
    var body: some View {
        Text("answerfield.keyboardhint")
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}
