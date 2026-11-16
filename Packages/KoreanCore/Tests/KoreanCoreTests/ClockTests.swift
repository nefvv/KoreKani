import Testing
import Foundation
@testable import KoreanCore

@Suite struct ClockTests {
    private let start = TestSupport.referenceDate

    @Test func fixedClockStandsStill() {
        let clock = FixedClock(start)
        #expect(clock.now() == start)
        #expect(clock.now() == start)
    }

    @Test func fixedClockAdvancesAndCanBeSet() {
        let clock = FixedClock(start)
        clock.advance(by: 90)
        #expect(clock.now() == start.addingTimeInterval(90))
        clock.advance(by: -30)
        #expect(clock.now() == start.addingTimeInterval(60))
        clock.date = start
        #expect(clock.now() == start)
    }

    @Test func offsetClockStartsAtBase() {
        let clock = OffsetClock(base: FixedClock(start))
        #expect(clock.offset == 0)
        #expect(clock.now() == start)
    }

    @Test func offsetClockAppliesInitialOffset() {
        let clock = OffsetClock(base: FixedClock(start), offset: 3600)
        #expect(clock.now() == start.addingTimeInterval(3600))
    }

    @Test func offsetClockAdvanceAccumulates() {
        let clock = OffsetClock(base: FixedClock(start))
        clock.advance(by: TestSupport.day)
        clock.advance(by: TestSupport.hour)
        #expect(clock.offset == TestSupport.day + TestSupport.hour)
        #expect(clock.now() == start.addingTimeInterval(TestSupport.day + TestSupport.hour))
    }

    @Test func offsetClockResetReturnsToBase() {
        let clock = OffsetClock(base: FixedClock(start), offset: 5000)
        clock.reset()
        #expect(clock.offset == 0)
        #expect(clock.now() == start)
    }

    @Test func offsetClockFollowsBase() {
        let base = FixedClock(start)
        let clock = OffsetClock(base: base, offset: 100)
        base.advance(by: 50)
        #expect(clock.now() == start.addingTimeInterval(150))
    }

    @Test func systemClockIsNotFixed() {
        let first = SystemClock().now()
        let second = SystemClock().now()
        #expect(second >= first)
        #expect(first.timeIntervalSince1970 > 1_700_000_000)
    }
}
