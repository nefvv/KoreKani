import KoreanCore
import SwiftUI

/// "Buchstabenrätsel" (R31.6).
struct JamoGameView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.feedbackPlayer) private var feedback
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @State private var game = JamoGameModel()
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .title3) private var letterSize = 20
    @ScaledMetric(relativeTo: .body) private var lineHeight = 22

    private static let keyRows: [[Character]] = ["ㅃㅉㄸㄲㅆㅒㅖ", "ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"].map(Array.init)
    private static let gap: CGFloat = 4

    var body: some View {
        Group {
            if let puzzle = game.puzzle {
                if game.showsSummary {
                    summary(puzzle)
                } else {
                    SessionContainer(progress: game.progress, onEnd: { dismiss() }, mood: game.mood, showsSpeedMode: false) {
                        board(puzzle)
                    }
                }
            } else if game.hasStarted {
                PuzzlesUnavailableView(message: LocalizedStringResource("puzzles.jamo.unavailable", table: "Puzzles")) { dismiss() }
            } else {
                Color.clear
            }
        }
        .onAppear { if !game.hasStarted { game.start(model) } }
    }

    private func summary(_ puzzle: JamoPuzzle) -> some View {
        NavigationStack {
            GameSummaryView(
                kind: .jamo,
                blossoms: puzzle.blossoms,
                detail: puzzle.isSolved
                    ? Text("puzzles.jamo.summary.solved \(puzzle.guesses.count)", tableName: "Puzzles")
                    : Text("puzzles.jamo.summary.failed", tableName: "Puzzles"),
                words: [puzzle.item],
                onAgain: { game.start(model) },
                onDone: { dismiss() }
            )
            .themedScreen()
        }
    }

    private var keyHeight: CGFloat { max(44, min(letterSize * 1.6, 64)) }

    private func board(_ puzzle: JamoPuzzle) -> some View {
        GeometryReader { proxy in
            let composedWidth = letterSize * 3
            let count = CGFloat(puzzle.target.count)
            // The syllables stand to the right of a row; the same space on the left keeps the board in the middle.
            let centers = !typeSize.isAccessibilitySize
            let widthFit = (proxy.size.width - 16 - composedWidth * (centers ? 2 : 1) - count * Self.gap) / count
            let header = lineHeight * (puzzle.guesses.isEmpty ? 3.2 : 1.2) + (puzzle.usedHint ? lineHeight : 0)
            let keyboard = keyHeight * 5 + 4 * 6
            let heightFit = (proxy.size.height - header - keyboard - 32) / CGFloat(JamoPuzzle.maxTries) - Self.gap
            let side = max(24, min(48, widthFit, max(heightFit, letterSize * 1.4)))

            ScrollView {
                VStack(spacing: 8) {
                    headerText(puzzle)
                    VStack(spacing: Self.gap) {
                        ForEach(0..<JamoPuzzle.maxTries, id: \.self) { row in
                            tiles(puzzle, row: row, side: side, composedWidth: composedWidth)
                                .padding(.leading, centers ? composedWidth + Self.gap : 0)
                        }
                    }
                    Spacer(minLength: 0)
                    if puzzle.isOver {
                        result(puzzle)
                    } else {
                        keys(puzzle, width: (proxy.size.width - 16 - 9 * Self.gap) / 10)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func headerText(_ puzzle: JamoPuzzle) -> some View {
        VStack(spacing: 4) {
            if puzzle.guesses.isEmpty {
                Text("puzzles.jamo.rule", tableName: "Puzzles")
                    .font(.footnote)
                    .foregroundStyle(theme.secondaryText)
            }
            Text("puzzles.jamo.syllables \(puzzle.syllableCount)", tableName: "Puzzles")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(theme.text)
            if puzzle.usedHint {
                Text("puzzles.jamo.meaning \(puzzle.item.meaning(for: model.content.locale).primary)", tableName: "Puzzles")
                    .font(.subheadline)
                    .foregroundStyle(theme.text)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func tiles(_ puzzle: JamoPuzzle, row: Int, side: CGFloat, composedWidth: CGFloat) -> some View {
        let guess = row < puzzle.guesses.count ? puzzle.guesses[row] : nil
        let letters = guess?.letters ?? (row == puzzle.guesses.count ? puzzle.typed : [])
        let composed = JamoPuzzle.compose(letters)
        return HStack(spacing: Self.gap) {
            ForEach(puzzle.target.indices, id: \.self) { index in
                let letter = index < letters.count ? String(letters[index]) : nil
                let mark = guess?.marks[index]
                PuzzlesGlyph(text: letter ?? " ", size: min(letterSize, side * 0.6))
                    .foregroundStyle(theme.text)
                    .frame(width: side, height: side)
                    .modifier(JamoMarkStyle(mark: mark, symbolSize: side * 0.22))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(AttributedString.korean(letter ?? " ")))
                    .accessibilityValue(mark.map(markName) ?? Text(verbatim: ""))
                    .accessibilityHidden(letter == nil)
            }
            PuzzlesGlyph(text: composed.contains(where: Hangul.isHangulSyllable) ? composed : " ", size: min(letterSize, side * 0.6))
                .foregroundStyle(theme.secondaryText)
                .frame(width: composedWidth, alignment: .leading)
                .accessibilityHidden(!composed.contains(where: Hangul.isHangulSyllable))
        }
    }

    private func markName(_ mark: JamoPuzzle.Mark) -> Text {
        switch mark {
        case .correct: Text("puzzles.jamo.mark.correct", tableName: "Puzzles")
        case .present: Text("puzzles.jamo.mark.present", tableName: "Puzzles")
        case .absent: Text("puzzles.jamo.mark.absent", tableName: "Puzzles")
        }
    }

    private func keys(_ puzzle: JamoPuzzle, width: CGFloat) -> some View {
        let known = puzzle.knownLetters
        return VStack(spacing: 6) {
            ForEach(Self.keyRows.indices, id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(Self.keyRows[row], id: \.self) { letter in
                        key(letter, mark: known[letter], width: width)
                    }
                    if row == Self.keyRows.count - 1 {
                        Button {
                            game.delete(feedback: feedback)
                        } label: {
                            Image(systemName: "delete.backward")
                                .font(.system(size: min(letterSize, 28)))
                                .foregroundStyle(theme.text)
                                .frame(width: max(44, width * 1.6), height: keyHeight)
                                .modifier(JamoMarkStyle(mark: nil, symbolSize: 0))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("puzzles.jamo.delete", tableName: "Puzzles"))
                    }
                }
            }
            HStack(spacing: 12) {
                Button {
                    game.useHint()
                } label: {
                    Text("puzzles.hint", tableName: "Puzzles")
                }
                .secondaryButtonStyle()
                .disabled(puzzle.usedHint)
                Button {
                    game.submit(model, feedback: feedback)
                } label: {
                    Text("common.check")
                }
                .primaryButtonStyle()
                .disabled(!puzzle.isRowFull)
            }
        }
    }

    private func key(_ letter: Character, mark: JamoPuzzle.Mark?, width: CGFloat) -> some View {
        Button {
            game.type(letter, feedback: feedback)
        } label: {
            PuzzlesGlyph(text: String(letter), size: min(letterSize, 30))
                .foregroundStyle(mark == .absent ? theme.secondaryText : theme.text)
                .frame(width: width, height: keyHeight)
                .modifier(JamoMarkStyle(mark: mark, symbolSize: 8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(AttributedString.korean(String(letter))))
        .accessibilityValue(mark.map(markName) ?? Text(verbatim: ""))
    }

    private func result(_ puzzle: JamoPuzzle) -> some View {
        VStack(spacing: 8) {
            Group {
                if puzzle.isSolved {
                    Text("puzzles.jamo.solved", tableName: "Puzzles")
                } else {
                    Text("puzzles.jamo.answer", tableName: "Puzzles")
                }
            }
            .font(.headline)
            KoreanText(puzzle.item.korean, size: .title)
            Text(puzzle.item.meaning(for: model.content.locale).primary)
            Button {
                game.showSummary(feedback: feedback)
            } label: {
                Text("common.next")
            }
            .primaryButtonStyle()
        }
        .foregroundStyle(theme.text)
        .multilineTextAlignment(.center)
    }
}

/// Colour, border and a symbol for what is known about a letter: never colour alone.
private struct JamoMarkStyle: ViewModifier {
    let mark: JamoPuzzle.Mark?
    let symbolSize: CGFloat
    @Environment(\.theme) private var theme

    private var color: Color {
        switch mark {
        case .correct: theme.success
        case .present: theme.warning
        case .absent, nil: theme.secondaryText
        }
    }

    private var symbol: String? {
        switch mark {
        case .correct: "checkmark"
        case .present: "arrow.left.arrow.right"
        case .absent: "xmark"
        case nil: nil
        }
    }

    func body(content: Self.Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: 8)
                    .fill(theme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 8).fill(color.opacity(mark == nil ? 0 : mark == .absent ? 0.15 : 0.35)))
            }
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(color.opacity(mark == nil ? 0.4 : 1), lineWidth: mark == nil ? 1 : 2))
            .overlay(alignment: .topTrailing) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: max(7, symbolSize), weight: .bold))
                        .foregroundStyle(theme.text)
                        .padding(3)
                        .accessibilityHidden(true)
                }
            }
    }
}

#if DEBUG
#Preview("Buchstabenrätsel") {
    JamoGameView().appEnvironment(AppModel.everythingLearned)
}
#endif
