import Testing
import KoreanCore
@testable import KoreKani

@Suite("QuizTileBoardTests")
struct QuizTileBoardTests {
    private func board() -> TileBoard {
        // 바나나 plus a distractor: two tiles with the same syllable.
        TileBoard(tiles: [Tile(id: 0, syllable: "나"), Tile(id: 1, syllable: "바"), Tile(id: 2, syllable: "나"), Tile(id: 3, syllable: "물")])
    }

    @Test func placesInTapOrderAndBuildsAnswer() {
        var b = board()
        b.place(1); b.place(0); b.place(2)
        #expect(b.answer == "바나나")
        #expect(b.placed.map(\.id) == [1, 0, 2])
    }

    @Test func removesByIdNotCharacter() {
        var b = board()
        b.place(1); b.place(0); b.place(2)
        b.remove(0)
        #expect(b.placed.map(\.id) == [1, 2])
        #expect(b.isPlaced(2) && !b.isPlaced(0))
        #expect(b.answer == "바나")
    }

    @Test func ignoresDoublePlacementAndUnknownIDs() {
        var b = board()
        b.place(1); b.place(1); b.place(99)
        #expect(b.placedIDs == [1])
    }

    @Test func toggleAndSubmitState() {
        var b = board()
        #expect(!b.canSubmit)
        b.toggle(3)
        #expect(b.canSubmit)
        b.toggle(3)
        #expect(!b.canSubmit)
        #expect(b.answer == "")
    }
}
