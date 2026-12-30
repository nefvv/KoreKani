import KoreanCore
import SwiftUI

/// "Wortsalat" (R31.6): drag over a word, or tap its first and then its last syllable.
struct WordSearchGameView: View {
    private typealias Cell = WordSearchPuzzle.Cell

    @Environment(AppModel.self) private var model
    @Environment(\.feedbackPlayer) private var feedback
    @Environment(\.dismiss) private var dismiss
    @Environment(\.theme) private var theme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var game = WordSearchGameModel()
    @State private var drag: (from: Cell, to: Cell)?
    @State private var confirmsReveal = false
    @ScaledMetric(relativeTo: .title3) private var letterSize = 22
    @ScaledMetric(relativeTo: .subheadline) private var lineHeight = 20

    private static let gap: CGFloat = 3
    private static let space = "wordSearchGrid"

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
                PuzzlesUnavailableView(message: LocalizedStringResource("puzzles.search.unavailable", table: "Puzzles")) { dismiss() }
            } else {
                Color.clear
            }
        }
        .onAppear { if !game.hasStarted { game.start(model) } }
    }

    private func summary(_ puzzle: WordSearchPuzzle) -> some View {
        NavigationStack {
            GameSummaryView(
                kind: .wordSearch,
                blossoms: puzzle.blossoms,
                detail: Text("puzzles.search.summary \(puzzle.found.count) \(puzzle.entries.count)", tableName: "Puzzles"),
                words: puzzle.entries.map(\.item),
                onAgain: { game.start(model) },
                onDone: { dismiss() }
            )
            .themedScreen()
        }
    }

    private func board(_ puzzle: WordSearchPuzzle) -> some View {
        GeometryReader { proxy in
            let count = CGFloat(puzzle.size)
            let widthFit = (proxy.size.width - 24 - (count - 1) * Self.gap) / count
            let clues = CGFloat((puzzle.entries.count + 1) / 2) * (lineHeight * 1.9)
            let heightFit = (proxy.size.height - clues - lineHeight * 2.2 - 56 - 36) / count - Self.gap
            let side = min(widthFit, max(44, min(56, heightFit), letterSize * 1.5))

            ScrollView {
                VStack(spacing: 10) {
                    Text("puzzles.search.rule", tableName: "Puzzles")
                        .font(.footnote)
                        .foregroundStyle(theme.secondaryText)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    grid(puzzle, side: side)
                    clueList(puzzle)
                    Spacer(minLength: 0)
                    actions(puzzle)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .confirmationDialog(
            Text("puzzles.search.reveal.title", tableName: "Puzzles"), isPresented: $confirmsReveal, titleVisibility: .visible
        ) {
            Button {
                game.reveal(model)
            } label: {
                Text("puzzles.search.reveal", tableName: "Puzzles")
            }
        }
    }

    // MARK: - Grid

    private func grid(_ puzzle: WordSearchPuzzle, side: CGFloat) -> some View {
        VStack(spacing: Self.gap) {
            ForEach(0..<puzzle.size, id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(0..<puzzle.size, id: \.self) { column in
                        cellView(puzzle, Cell(row: row, column: column), side: side)
                    }
                }
            }
        }
        .coordinateSpace(.named(Self.space))
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
                .onChanged { value in
                    if drag == nil { game.touch() }
                    let from = cell(at: value.startLocation, side: side, size: puzzle.size)
                    var to = cell(at: value.location, side: side, size: puzzle.size)
                    // Snap to the row or the column, whichever the finger followed further.
                    to = abs(to.column - from.column) >= abs(to.row - from.row)
                        ? Cell(row: from.row, column: to.column) : Cell(row: to.row, column: from.column)
                    drag = (from, to)
                }
                .onEnded { _ in
                    guard let drag else { return }
                    self.drag = nil
                    if drag.from == drag.to {
                        tap(drag.from)
                    } else if let index = game.select(drag.from, drag.to, model: model, feedback: feedback) {
                        announce(index)
                    }
                }
        )
    }

    private func cell(at point: CGPoint, side: CGFloat, size: Int) -> Cell {
        func index(_ value: CGFloat) -> Int { min(size - 1, max(0, Int(value / (side + Self.gap)))) }
        return Cell(row: index(point.y), column: index(point.x))
    }

    private func tap(_ cell: Cell) {
        let before = game.puzzle?.found.count
        game.tap(cell, model: model, feedback: feedback)
        if let found = game.puzzle?.found, found.count != before, let index = found.last { announce(index) }
    }

    private func announce(_ index: Int) {
        guard let entry = game.puzzle?.entries[index] else { return }
        AccessibilityNotification.Announcement(
            String(localized: "puzzles.search.found.announcement \(entry.clue)", table: "Puzzles")
        ).post()
    }

    private func color(of index: Int) -> Color {
        let groups: [StageGroup] = [.seedling, .plant, .tree, .blossom, .harvested]
        return index < groups.count ? theme.stageColor(groups[index]) : theme.success
    }

    private func isDragged(_ cell: Cell) -> Bool {
        guard let drag else { return false }
        return (min(drag.from.row, drag.to.row)...max(drag.from.row, drag.to.row)).contains(cell.row)
            && (min(drag.from.column, drag.to.column)...max(drag.from.column, drag.to.column)).contains(cell.column)
    }

    private func cellView(_ puzzle: WordSearchPuzzle, _ cell: Cell, side: CGFloat) -> some View {
        let shown = puzzle.isRevealed ? Array(puzzle.entries.indices) : puzzle.found
        let owner = shown.last { puzzle.entries[$0].cells.contains(cell) }
        let isHint = owner == nil && puzzle.hinted.contains { puzzle.entries[$0].cells.first == cell }
        let isSelected = game.selected == cell || isDragged(cell)
        let shape = RoundedRectangle(cornerRadius: 8)
        return PuzzlesGlyph(text: String(puzzle[cell]), size: min(letterSize, side * 0.6))
            .foregroundStyle(isSelected ? theme.onAccent : theme.text)
            .frame(width: side, height: side)
            .background {
                shape.fill(isSelected ? theme.accent : theme.surface)
                if let owner, !isSelected { shape.fill(color(of: owner).opacity(0.3)) }
            }
            .overlay {
                if let owner {
                    shape.strokeBorder(color(of: owner), lineWidth: 2.5)
                } else if isHint {
                    shape.strokeBorder(theme.tint, style: StrokeStyle(lineWidth: 2.5, dash: [5, 3]))
                }
            }
            .overlay(alignment: .topTrailing) {
                if isHint {
                    Image(systemName: "lightbulb.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(theme.tint)
                        .padding(3)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(AttributedString.korean(String(puzzle[cell]))))
            .accessibilityValue(cellValue(cell, isFound: owner != nil, isHint: isHint))
            .accessibilityAddTraits(game.selected == cell ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { tap(cell) }
    }

    private func cellValue(_ cell: Cell, isFound: Bool, isHint: Bool) -> Text {
        var parts = [String(localized: "puzzles.search.cell \(cell.row + 1) \(cell.column + 1)", table: "Puzzles")]
        if isFound {
            parts.append(String(localized: "puzzles.search.cell.found", table: "Puzzles"))
        } else if isHint {
            parts.append(String(localized: "puzzles.search.cell.hint", table: "Puzzles"))
        }
        return Text(verbatim: parts.joined(separator: ", "))
    }

    // MARK: - Clues and buttons

    private func clueList(_ puzzle: WordSearchPuzzle) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), alignment: .leading), count: typeSize.isAccessibilitySize ? 1 : 2)
        return LazyVGrid(columns: columns, alignment: .leading, spacing: 6) {
            ForEach(puzzle.entries.indices, id: \.self) { index in
                let isFound = puzzle.found.contains(index)
                HStack(spacing: 6) {
                    Image(systemName: isFound ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isFound ? color(of: index) : theme.secondaryText)
                        .accessibilityHidden(true)
                    Text(puzzle.entries[index].clue)
                        .strikethrough(isFound)
                        .foregroundStyle(theme.text)
                    if isFound || puzzle.isRevealed {
                        KoreanText(puzzle.entries[index].item.korean, size: .body)
                            .foregroundStyle(theme.text)
                    }
                }
                .font(.subheadline)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .minimumScaleFactor(0.8)
                .accessibilityElement(children: .combine)
                .accessibilityValue(isFound ? Text("puzzles.search.cell.found", tableName: "Puzzles") : Text(verbatim: ""))
            }
        }
    }

    @ViewBuilder private func actions(_ puzzle: WordSearchPuzzle) -> some View {
        if puzzle.isComplete {
            Button {
                game.showSummary(feedback: feedback)
            } label: {
                Text("common.next")
            }
            .primaryButtonStyle()
        } else {
            HStack(spacing: 12) {
                Button {
                    game.hint()
                } label: {
                    Text("puzzles.hint", tableName: "Puzzles")
                }
                .secondaryButtonStyle()
                .disabled(puzzle.found.count + puzzle.hinted.filter { !puzzle.found.contains($0) }.count >= puzzle.entries.count)
                Button {
                    confirmsReveal = true
                } label: {
                    Text("puzzles.search.reveal", tableName: "Puzzles")
                }
                .secondaryButtonStyle()
            }
        }
    }
}

#if DEBUG
#Preview("Wortsalat") {
    WordSearchGameView().appEnvironment(AppModel.everythingLearned)
}
#endif
