import KoreanCore

/// Placement state of a syllable-tiles question (design §5). Tiles are placed and removed by
/// `id`, never by character, because a word can hold the same syllable twice (바나나).
struct TileBoard: Equatable {
    let tiles: [Tile]
    /// Ids of the placed tiles, in the order they were tapped.
    private(set) var placedIDs: [Int] = []

    init(tiles: [Tile]) {
        self.tiles = tiles
    }

    /// The placed tiles in answer order.
    var placed: [Tile] {
        placedIDs.compactMap { id in tiles.first { $0.id == id } }
    }

    var canSubmit: Bool { !placedIDs.isEmpty }

    /// What "Prüfen" hands in.
    var answer: String { TileGenerator.answer(from: placed) }

    func isPlaced(_ id: Int) -> Bool { placedIDs.contains(id) }

    /// Places a tile of the pool; unknown or already placed ids are ignored.
    mutating func place(_ id: Int) {
        guard tiles.contains(where: { $0.id == id }), !isPlaced(id) else { return }
        placedIDs.append(id)
    }

    /// Takes a placed tile back; the others keep their order.
    mutating func remove(_ id: Int) {
        placedIDs.removeAll { $0 == id }
    }

    mutating func toggle(_ id: Int) {
        if isPlaced(id) { remove(id) } else { place(id) }
    }
}
