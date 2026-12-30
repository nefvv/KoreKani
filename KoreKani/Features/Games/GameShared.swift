import KoreanCore
import SwiftUI

/// Name, line about it and symbol of each game.
extension GameKind {
    var gamesName: LocalizedStringResource {
        switch self {
        case .jamo: LocalizedStringResource("games.jamo.name", table: "Games")
        case .wordSearch: LocalizedStringResource("games.wordSearch.name", table: "Games")
        case .sort: LocalizedStringResource("games.sort.name", table: "Games")
        case .cloze: LocalizedStringResource("games.cloze.name", table: "Games")
        }
    }

    var gamesAbout: LocalizedStringResource {
        switch self {
        case .jamo: LocalizedStringResource("games.jamo.about", table: "Games")
        case .wordSearch: LocalizedStringResource("games.wordSearch.about", table: "Games")
        case .sort: LocalizedStringResource("games.sort.about", table: "Games")
        case .cloze: LocalizedStringResource("games.cloze.about", table: "Games")
        }
    }

    var gamesSymbol: String {
        switch self {
        case .jamo: "character.textbox"
        case .wordSearch: "square.grid.3x3"
        case .sort: "tray.2"
        case .cloze: "text.badge.checkmark"
        }
    }
}

/// Says which option is right only under the UI-test launch argument (`UITestLaunch`).
func gamesOptionIdentifier(isRight: Bool) -> String {
    #if DEBUG
    if UITestLaunch.isActive { return isRight ? "game-option-correct" : "game-option-other" }
    #endif
    return "game-option"
}

/// VoiceOver announcements of the games; they do nothing while VoiceOver is off.
@MainActor
enum GameAnnouncer {
    /// "Richtig. …" or "Falsch. …"
    static func answer(isRight: Bool, _ text: AttributedString) {
        let result = isRight
            ? String(localized: "games.option.right", table: "Games") : String(localized: "games.option.wrong", table: "Games")
        post(AttributedString(result + ". ") + text)
    }

    static func post(_ text: AttributedString) {
        AccessibilityNotification.Announcement(text).post()
    }
}

/// An answer of a game; right and wrong show a tinted outline and a symbol (never colour alone).
struct GameOptionButtonStyle: ButtonStyle {
    enum State { case idle, right, wrong }
    let state: State
    @Environment(\.theme) private var theme

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let tint: Color? = switch state {
        case .idle: nil
        case .right: theme.success
        case .wrong: theme.error
        }
        HStack(spacing: 8) {
            configuration.label
            switch state {
            case .idle: EmptyView()
            case .right:
                Image(systemName: "checkmark.circle.fill").foregroundStyle(theme.success)
                    .accessibilityLabel(Text("games.option.right", tableName: "Games"))
            case .wrong:
                Image(systemName: "xmark.circle.fill").foregroundStyle(theme.error)
                    .accessibilityLabel(Text("games.option.wrong", tableName: "Games"))
            }
        }
        .foregroundStyle(theme.text)
        .multilineTextAlignment(.center)
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 60, maxHeight: .infinity)
        .background(shape.fill(theme.surface))
        .background { if let tint { shape.fill(tint.opacity(0.22)) } }
        .overlay(shape.strokeBorder(tint ?? theme.border, lineWidth: tint == nil ? 1 : 2))
        .opacity(configuration.isPressed ? 0.8 : 1)
        .contentShape(shape)
    }
}

/// A game that cannot start with the learner's words (R31.3).
struct GameUnavailableView: View {
    let message: Text
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                MascotView(mood: .thinking)
                message.font(.title3).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding()
        }
        .safeAreaInset(edge: .bottom) {
            Button(action: onClose) { Text("common.close") }
                .primaryButtonStyle()
                .padding()
        }
    }
}

#if DEBUG
extension AppModel {
    /// Every word of the first levels learned and nothing due.
    static var gamesPreview: AppModel {
        preview { store, content, now in
            let states = content.levels.prefix(4).flatMap(\.items).map {
                ItemState(
                    itemID: $0.id, stage: 3, unlockedAt: now, startedAt: now,
                    nextReviewAt: now.addingTimeInterval(86_400), burnedAt: nil
                )
            }
            store.overwrite(states, at: now)
        }
    }
}
#endif
