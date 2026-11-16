import Testing
@testable import KoreanCore

@Suite struct SeededGeneratorTests {
    private func values(seed: UInt64, count: Int) -> [UInt64] {
        var generator = SeededGenerator(seed: seed)
        return (0..<count).map { _ in generator.next() }
    }

    @Test func sameSeedSameSequence() {
        #expect(values(seed: 42, count: 20) == values(seed: 42, count: 20))
    }

    @Test func differentSeedsDiffer() {
        #expect(values(seed: 1, count: 5) != values(seed: 2, count: 5))
    }

    @Test func knownSplitMix64Values() {
        // Reference outputs of SplitMix64 with seed 0.
        #expect(values(seed: 0, count: 2) == [0xE220_A839_7B1D_CDAF, 0x6E78_9E6A_A1B9_65F4])
    }

    @Test func valuesDoNotRepeatEarly() {
        #expect(Set(values(seed: 7, count: 1000)).count == 1000)
    }

    @Test func shuffleIsReproducible() {
        var first = SeededGenerator(seed: 99)
        var second = SeededGenerator(seed: 99)
        let items = Array(1...30)
        #expect(items.shuffled(using: &first) == items.shuffled(using: &second))
    }

    @Test func shuffleKeepsElements() {
        var generator = SeededGenerator(seed: 5)
        let items = Array(1...30)
        #expect(items.shuffled(using: &generator).sorted() == items)
    }

    @Test func randomRangeStaysInside() {
        var generator = SeededGenerator(seed: 3)
        for _ in 0..<200 {
            #expect((10...20).contains(Int.random(in: 10...20, using: &generator)))
        }
    }
}
