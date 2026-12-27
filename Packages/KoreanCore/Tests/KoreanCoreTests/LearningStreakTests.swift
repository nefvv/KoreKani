import Foundation
import Testing
@testable import KoreanCore

@Suite("LearningStreakTests")
struct LearningStreakTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    /// Day `n` of June 2026 (beyond 30 it rolls over).
    private func june(_ n: Int) -> Date { date(2026, 6, n) }

    private func streak(_ active: [Int], today: Int, paused: [DateInterval] = []) -> LearningStreak {
        LearningStreak.evaluate(activeDays: Set(active.map(june)), pausedDays: paused, today: june(today), calendar: calendar)
    }

    @Test func nothingYet() {
        let result = streak([], today: 10)
        #expect(result.days == 0)
        #expect(result.freezes == 3)
        #expect(result.nextRefill == nil)
        #expect(result.week.map(\.status) == [.missed, .missed, .missed, .missed, .missed, .missed, .open])
    }

    @Test func firstAndConsecutiveDays() {
        #expect(streak([1], today: 1).days == 1)
        let result = streak([1, 2, 3], today: 3)
        #expect(result.days == 3)
        #expect(result.isActiveToday)
    }

    @Test func openTodayNeitherBreaksNorCosts() {
        let result = streak([1, 2], today: 3)
        #expect(result.days == 2)
        #expect(result.freezes == 3)
        #expect(!result.isActiveToday)
        #expect(result.week.last?.status == .open)
    }

    @Test func oneMissedDayUsesAFreezeWithoutGrowing() {
        let result = streak([1, 2, 4], today: 4)
        #expect(result.days == 3)
        #expect(result.freezes == 2)
        #expect(result.week.suffix(2).map(\.status) == [.frozen, .active])
    }

    @Test func threeMissedDaysKeepTheStreakTheFourthEndsIt() {
        let kept = streak([1], today: 5)
        #expect(kept.days == 1)
        #expect(kept.freezes == 0)
        let ended = streak([1], today: 6)
        #expect(ended.days == 0)
        #expect(ended.week.suffix(2).map(\.status) == [.missed, .open])
    }

    @Test func freezesComeBackEverySevenDaysUpToThree() {
        // First freeze used on the 2nd, so refills on the 9th, 16th and 23rd.
        #expect(streak([1], today: 8).freezes == 0)
        #expect(streak([1], today: 9).freezes == 1)
        #expect(streak([1], today: 16).freezes == 2)
        #expect(streak([1], today: 23).freezes == 3)
        #expect(streak([1], today: 40).freezes == 3)
        #expect(streak([1], today: 40).nextRefill == nil)
        let waiting = streak([1], today: 10)
        #expect(waiting.nextRefill == calendar.startOfDay(for: june(16)))
        #expect(waiting.daysUntilRefill == 6)
    }

    @Test func refillComesBeforeAMissedDay() {
        // Freezes used on the 2nd to 4th; active 5th to 8th; the 9th is missed and refilled.
        let result = streak([1, 5, 6, 7, 8, 10], today: 10)
        #expect(result.days == 6)
        #expect(result.freezes == 0)
    }

    @Test func restartsAfterABreak() {
        let result = streak([1, 2, 10, 11], today: 11)
        #expect(result.days == 2)
    }

    @Test func vacationNeitherCountsNorCosts() {
        let vacation = DateInterval(start: june(3), end: june(12))
        let result = streak([1, 2, 13], today: 13, paused: [vacation])
        #expect(result.days == 3)
        #expect(result.freezes == 3)
        #expect(result.week.first?.status == .paused)
    }

    @Test func reviewOnAPausedDayCounts() {
        let result = streak([1, 3], today: 3, paused: [DateInterval(start: june(2), end: june(4))])
        #expect(result.days == 2)
    }

    @Test(arguments: [(3, 27), (10, 23)])
    func daylightSavingChanges(month: Int, firstDay: Int) {
        let active = Set((0..<5).map { date(2026, month, firstDay + $0, hour: 0) })
        let result = LearningStreak.evaluate(
            activeDays: active, pausedDays: [], today: date(2026, month, firstDay + 4, hour: 23), calendar: calendar
        )
        #expect(result.days == 5)
        #expect(result.freezes == 3)
        #expect(result.week.count == 7)
    }

    @Test func acrossMonthAndYear() {
        let active: Set<Date> = [date(2026, 12, 30), date(2026, 12, 31), date(2027, 1, 1), date(2027, 1, 2)]
        let result = LearningStreak.evaluate(activeDays: active, pausedDays: [], today: date(2027, 1, 2), calendar: calendar)
        #expect(result.days == 4)
    }

    @Test func futureDaysAreIgnored() {
        let result = streak([1, 2, 20], today: 2)
        #expect(result.days == 2)
        #expect(streak([20], today: 2).days == 0)
    }
}
