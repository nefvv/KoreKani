import SwiftUI

/// The sheet `RootView` presents on Home, once per level (design §3 "Sheets", T6.6).
///
/// Variants by `kind` (`LevelUpKind`, `App/RootView.swift`):
/// - `.levelUp(level:newWordCount:)`: "Level 3 freigeschaltet!", the number of new words
///   (plural), subtle confetti (none with Reduce Motion), primary button "Neue Wörter lernen"
///   (R3.3),
/// - `.allUnlocked(level:)`: "Du hast alle Level freigeschaltet", primary button "Fertig" (R3.5).
///
/// `RootView` already sets the shown flag when it presents the sheet. `onStartLessons` is for the
/// "Neue Wörter lernen" button only: call it, then `dismiss()`; `RootView` starts the lessons
/// after the sheet is gone. Any other button just dismisses.
struct LevelUpSheet: View {
    let kind: LevelUpKind
    let onStartLessons: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack {
            Text(verbatim: "LevelUpSheet")
            Button { dismiss() } label: { Text("common.done") }.primaryButtonStyle()
        }
        .padding()
    }
}

#if DEBUG
#Preview("Level up") {
    LevelUpSheet(kind: .levelUp(level: 3, newWordCount: 20)) {}
}

#Preview("All unlocked") {
    LevelUpSheet(kind: .allUnlocked(level: 10)) {}
}
#endif
