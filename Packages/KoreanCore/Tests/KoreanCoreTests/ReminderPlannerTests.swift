import Testing
import Foundation
@testable import KoreanCore

@Suite struct ReminderPlannerTests {
    private func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private var utc: Calendar { calendar("UTC") }
    private var berlin: Calendar { calendar("Europe/Berlin") }

    private func date(_ calendar: Calendar, _ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0, _ s: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min, second: s))!
    }

    // MARK: nextReminderTimes

    @Test func todayIncludedWhenStillAhead() {
        let times = ReminderPlanner.nextReminderTimes(
            after: date(utc, 2026, 1, 5, 7, 59), reminderMinutes: 8 * 60, count: 3, calendar: utc)
        #expect(times == [date(utc, 2026, 1, 5, 8), date(utc, 2026, 1, 6, 8), date(utc, 2026, 1, 7, 8)])
    }

    @Test func todayExcludedWhenExactlyNow() {
        let times = ReminderPlanner.nextReminderTimes(
            after: date(utc, 2026, 1, 5, 8), reminderMinutes: 8 * 60, count: 2, calendar: utc)
        #expect(times == [date(utc, 2026, 1, 6, 8), date(utc, 2026, 1, 7, 8)])
    }

    @Test func todayExcludedWhenPassed() {
        let times = ReminderPlanner.nextReminderTimes(
            after: date(utc, 2026, 1, 5, 20), reminderMinutes: 8 * 60, count: 1, calendar: utc)
        #expect(times == [date(utc, 2026, 1, 6, 8)])
    }

    @Test func defaultCountIsSeven() {
        let times = ReminderPlanner.nextReminderTimes(after: date(utc, 2026, 1, 5), reminderMinutes: 600, calendar: utc)
        #expect(times.count == 7)
        #expect(times.first == date(utc, 2026, 1, 5, 10))
        #expect(times.last == date(utc, 2026, 1, 11, 10))
    }

    @Test func countZeroGivesNothing() {
        #expect(ReminderPlanner.nextReminderTimes(after: date(utc, 2026, 1, 5), reminderMinutes: 600, count: 0, calendar: utc).isEmpty)
    }

    @Test func minutesWithinTheHour() {
        let times = ReminderPlanner.nextReminderTimes(
            after: date(utc, 2026, 1, 5), reminderMinutes: 19 * 60 + 45, count: 1, calendar: utc)
        #expect(times == [date(utc, 2026, 1, 5, 19, 45)])
    }

    @Test(arguments: [(-50, 0), (0, 0), (1439, 1439), (1440, 1439), (99_999, 1439)])
    func minutesAreClamped(given: Int, effective: Int) {
        let now = date(utc, 2026, 1, 5, 0, 0, 0).addingTimeInterval(-1)
        let times = ReminderPlanner.nextReminderTimes(after: now, reminderMinutes: given, count: 1, calendar: utc)
        #expect(times == [date(utc, 2026, 1, 5).addingTimeInterval(Double(effective) * 60)])
    }

    @Test func respectsTheCalendarsTimeZone() {
        // 23:30 UTC on Jan 5 is already Jan 6, 00:30 in Berlin: the 08:00 Berlin time of Jan 6 is next.
        let times = ReminderPlanner.nextReminderTimes(
            after: date(utc, 2026, 1, 5, 23, 30), reminderMinutes: 480, count: 1, calendar: berlin)
        #expect(times == [date(berlin, 2026, 1, 6, 8)])
        #expect(times[0] == date(utc, 2026, 1, 6, 7))
    }

    @Test func staysAtLocalTimeAcrossSpringForward() {
        // Berlin switches to summer time on 2026-03-29.
        let times = ReminderPlanner.nextReminderTimes(
            after: date(berlin, 2026, 3, 26, 12), reminderMinutes: 480, count: 7, calendar: berlin)
        let expected = (27...31).map { date(berlin, 2026, 3, $0, 8) } + [date(berlin, 2026, 4, 1, 8), date(berlin, 2026, 4, 2, 8)]
        #expect(times == expected)
        #expect(times[0] == date(utc, 2026, 3, 27, 7))
        #expect(times[3] == date(utc, 2026, 3, 30, 6))
        #expect(times[2].timeIntervalSince(times[1]) == 23 * 3600)
    }

    @Test func staysAtLocalTimeAcrossFallBack() {
        // Berlin switches back to winter time on 2026-10-25.
        let times = ReminderPlanner.nextReminderTimes(
            after: date(berlin, 2026, 10, 23, 12), reminderMinutes: 480, count: 4, calendar: berlin)
        #expect(times == (24...27).map { date(berlin, 2026, 10, $0, 8) })
        #expect(times[1].timeIntervalSince(times[0]) == 25 * 3600)
    }

    @Test func nonExistentLocalTimeStillGivesOneEntryPerDay() {
        // 02:30 does not exist on 2026-03-29 in Berlin.
        let times = ReminderPlanner.nextReminderTimes(
            after: date(berlin, 2026, 3, 27, 12), reminderMinutes: 150, count: 4, calendar: berlin)
        #expect(times.count == 4)
        #expect(Set(times).count == 4)
        #expect(times == times.sorted())
        let days = times.map { berlin.dateComponents([.month, .day], from: $0).day }
        #expect(days == [28, 29, 30, 31])
    }

    // MARK: plan

    private func review(_ id: String, stage: Int = 3, at date: Date?) -> ItemState {
        var state = TestSupport.state(id, stage: stage)
        state.nextReviewAt = date
        return state
    }

    private var now: Date { date(utc, 2026, 1, 5, 12) }

    @Test func planCountsAreCumulative() {
        let states = [
            review("a", at: date(utc, 2026, 1, 5, 11)),
            review("b", at: date(utc, 2026, 1, 6, 7)),
            review("c", at: date(utc, 2026, 1, 8, 9)),
        ]
        let plan = ReminderPlanner.plan(states: states, reminderMinutes: 480, now: now, calendar: utc)
        // Reminder times: Jan 6, 7, 8, 9, 10, 11, 12 at 08:00.
        #expect(plan.map(\.index) == [0, 1, 2, 3, 4, 5, 6])
        #expect(plan.map(\.dueCount) == [2, 2, 2, 3, 3, 3, 3])
        #expect(plan[0].fireDate == date(utc, 2026, 1, 6, 8))
    }

    @Test func planLeavesOutZeroCountsAndKeepsIndex() {
        let states = [review("a", at: date(utc, 2026, 1, 8, 9))]
        let plan = ReminderPlanner.plan(states: states, reminderMinutes: 480, now: now, calendar: utc)
        // Jan 6, 7, 8 at 08:00 are before 09:00 on Jan 8; first count is at Jan 9 = index 3.
        #expect(plan.map(\.index) == [3, 4, 5, 6])
        #expect(plan.allSatisfy { $0.dueCount == 1 })
        #expect(plan.first?.fireDate == date(utc, 2026, 1, 9, 8))
    }

    @Test func planIncludesItemExactlyAtFireTime() {
        let states = [review("a", at: date(utc, 2026, 1, 6, 8))]
        let plan = ReminderPlanner.plan(states: states, reminderMinutes: 480, now: now, calendar: utc)
        #expect(plan.first == ReminderEntry(index: 0, fireDate: date(utc, 2026, 1, 6, 8), dueCount: 1))
    }

    @Test func planOnlyCountsStages1To8() {
        let early = date(utc, 2026, 1, 5, 6)
        let states = [
            review("a", stage: 0, at: early),
            review("b", stage: 9, at: early),
            review("c", stage: 1, at: early),
            review("d", stage: 8, at: early),
            review("e", stage: 4, at: nil),
        ]
        let plan = ReminderPlanner.plan(states: states, reminderMinutes: 480, now: now, calendar: utc)
        #expect(plan.map(\.dueCount) == Array(repeating: 2, count: 7))
    }

    @Test func planIsEmptyWithoutReviews() {
        #expect(ReminderPlanner.plan(states: [], reminderMinutes: 480, now: now, calendar: utc).isEmpty)
    }

    @Test func planIsEmptyWhenEverythingIsFarAway() {
        let states = [review("a", at: date(utc, 2026, 3, 1))]
        #expect(ReminderPlanner.plan(states: states, reminderMinutes: 480, now: now, calendar: utc).isEmpty)
    }

    @Test func planAtMostSevenEntriesWithIds() {
        let states = [review("a", at: date(utc, 2026, 1, 1))]
        let plan = ReminderPlanner.plan(states: states, reminderMinutes: 480, now: now, calendar: utc)
        #expect(plan.count == 7)
        #expect(plan.map(\.id) == Array(0...6))
    }
}
