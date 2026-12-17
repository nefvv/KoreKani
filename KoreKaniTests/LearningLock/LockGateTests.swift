import Foundation
import Testing
@testable import KoreKani

/// R21.2, R21.3, design §15: the pure rules, with a fixed UTC calendar and made-up counts.
struct LockGateTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// 2026-11-16 09:30 UTC.
    private let now = Fixture.date

    private func at(_ hour: Int, _ minute: Int = 0, day: Int = 16) -> Date {
        Self.calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour, minute: minute))!
    }

    private func gate(
        enabled: Bool = true,
        startMinutes: Int = 360,
        emergencyUntil: Date? = nil,
        goalMetDayStart: Date? = nil,
        now: Date? = nil,
        vacation: Bool = false,
        due: Int = 0,
        ready: Int = 0,
        batch: Int = 5,
        reviews: Int = 0,
        lessons: Int = 0
    ) -> LockGate {
        LockGate.evaluate(
            enabled: enabled,
            startMinutes: startMinutes,
            emergencyUntil: emergencyUntil,
            goalMetDayStart: goalMetDayStart,
            now: now ?? self.now,
            calendar: Self.calendar,
            isOnVacation: vacation,
            dueCount: due,
            lessonReadyCount: ready,
            lessonBatchSize: batch,
            counts: { _ in LearningDayCounts(reviews: reviews, lessons: lessons) }
        )
    }

    // MARK: Day boundary

    @Test func dayStartIsTodayAtTheStartTimeOnceItHasPassed() {
        #expect(LockGate.dayStart(now: at(9, 30), startMinutes: 360, calendar: Self.calendar) == at(6))
        #expect(LockGate.dayStart(now: at(6), startMinutes: 360, calendar: Self.calendar) == at(6))
    }

    @Test func beforeTheStartTimeYesterdaysDayStillCounts() {
        #expect(LockGate.dayStart(now: at(5, 59), startMinutes: 360, calendar: Self.calendar) == at(6, day: 15))
        #expect(LockGate.dayStart(now: at(0, 0), startMinutes: 360, calendar: Self.calendar) == at(6, day: 15))
    }

    @Test func dayStartFollowsACustomStartTime() {
        #expect(LockGate.dayStart(now: at(9, 30), startMinutes: 10 * 60, calendar: Self.calendar) == at(10, day: 15))
        #expect(LockGate.dayStart(now: at(9, 30), startMinutes: 0, calendar: Self.calendar) == at(0))
    }

    @Test func theGateUsesTheDayStartForTheCounts() {
        var asked: Date?
        _ = LockGate.evaluate(
            enabled: true, startMinutes: 360, emergencyUntil: nil, goalMetDayStart: nil, now: at(5, 0), calendar: Self.calendar,
            isOnVacation: false, dueCount: 1, lessonReadyCount: 0, lessonBatchSize: 5,
            counts: { asked = $0; return LearningDayCounts() }
        )
        #expect(asked == at(6, day: 15))
    }

    // MARK: Goal paths

    @Test func twentyReviewsMeetTheGoalEvenWithMoreDue() {
        let met = gate(due: 30, reviews: 20)
        #expect(met.goalMet)
        #expect(!met.isActive)
        let open = gate(due: 30, reviews: 19)
        #expect(open.isActive)
        #expect(open.remaining == .reviews(1))
    }

    @Test func aClearedQueueMeetsTheGoalAfterAtLeastOneReview() {
        #expect(gate(due: 0, ready: 5, reviews: 3).goalMet)
        #expect(gate(due: 0, ready: 0, reviews: 1).goalMet)
        let open = gate(due: 2, reviews: 3)
        #expect(open.isActive)
        #expect(open.remaining == .reviews(2))
    }

    @Test func remainingReviewsAreCappedByTheGoalAndByWhatIsDue() {
        #expect(gate(due: 50).remaining == .reviews(20))
        #expect(gate(due: 8).remaining == .reviews(8))
        #expect(gate(due: 50, reviews: 12).remaining == .reviews(8))
    }

    @Test func withoutDueReviewsALessonBatchMeetsTheGoal() {
        let open = gate(due: 0, ready: 10, batch: 5, lessons: 4)
        #expect(open.isActive)
        #expect(open.remaining == .lessons(1))
        #expect(gate(due: 0, ready: 5, batch: 5, lessons: 5).goalMet)
    }

    @Test func fewerLessonsThanTheBatchAreEnoughWhenAllWerePassed() {
        // 3 lessons were ready, all 3 passed, none left.
        #expect(gate(due: 0, ready: 0, batch: 5, lessons: 3).goalMet)
        // 3 ready, none passed: the remaining count is capped by what is there.
        #expect(gate(due: 0, ready: 3, batch: 5, lessons: 0).remaining == .lessons(3))
        #expect(gate(due: 0, ready: 10, batch: 5, lessons: 0).remaining == .lessons(5))
    }

    @Test func lessonsDoNotMeetTheGoalWhileReviewsAreDue() {
        let open = gate(due: 4, ready: 10, batch: 5, lessons: 5)
        #expect(open.isActive)
        #expect(open.remaining == .reviews(4))
    }

    @Test func nothingToLearnMeansNoLock() {
        let empty = gate(due: 0, ready: 0)
        #expect(empty.phase == .nothingToLearn)
        #expect(!empty.isActive)
        #expect(empty.remaining == nil)
    }

    // MARK: Off, vacation, emergency

    @Test func offAndVacationNeverLockAndNeverAskForCounts() {
        var asked = false
        let off = LockGate.evaluate(
            enabled: false, startMinutes: 360, emergencyUntil: nil, goalMetDayStart: nil, now: now, calendar: Self.calendar,
            isOnVacation: false, dueCount: 9, lessonReadyCount: 9, lessonBatchSize: 5,
            counts: { _ in asked = true; return LearningDayCounts() }
        )
        #expect(off.phase == .off)
        #expect(!off.isActive)
        #expect(!asked)
        let vacation = gate(vacation: true, due: 9, ready: 9)
        #expect(vacation.phase == .off)
        #expect(!vacation.isActive)
    }

    @Test func anEmergencyUnlockSwitchesTheActionOffUntilItExpires() {
        let until = now.addingTimeInterval(LockGate.emergencyDuration)
        let running = gate(emergencyUntil: until, due: 5)
        #expect(running.emergencyRunning)
        #expect(!running.isActive)
        #expect(running.phase == .open)
        #expect(gate(emergencyUntil: until, now: until.addingTimeInterval(-1), due: 5).isActive == false)
        let expired = gate(emergencyUntil: until, now: until, due: 5)
        #expect(!expired.emergencyRunning)
        #expect(expired.isActive)
    }

    // MARK: Daylight saving (Europe/Berlin: 2026-03-29 02:00 → 03:00, 2026-10-25 03:00 → 02:00)

    private static let berlin: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    private func berlin(_ month: Int, _ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        Self.berlin.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func theDayStartKeepsItsWallClockTimeAcrossDaylightSaving() {
        // Spring forward: the night is an hour shorter, the start stays at 06:00 local time.
        #expect(LockGate.dayStart(now: berlin(3, 29, 5, 30), startMinutes: 360, calendar: Self.berlin) == berlin(3, 28, 6))
        #expect(LockGate.dayStart(now: berlin(3, 29, 6), startMinutes: 360, calendar: Self.berlin) == berlin(3, 29, 6))
        #expect(berlin(3, 29, 6).timeIntervalSince(berlin(3, 28, 6)) == 23 * 3600)
        // Fall back: an hour longer.
        #expect(LockGate.dayStart(now: berlin(10, 25, 5, 59), startMinutes: 360, calendar: Self.berlin) == berlin(10, 24, 6))
        #expect(LockGate.dayStart(now: berlin(10, 25, 7), startMinutes: 360, calendar: Self.berlin) == berlin(10, 25, 6))
        #expect(berlin(10, 25, 6).timeIntervalSince(berlin(10, 24, 6)) == 25 * 3600)
    }

    @Test func aStartTimeInTheSkippedHourStartsTheDayWhenTheClockJumps() {
        // 02:30 does not exist on 2026-03-29; the day starts right after the jump (03:00–03:30 CEST).
        let start = LockGate.dayStart(now: berlin(3, 29, 9), startMinutes: 150, calendar: Self.berlin)
        #expect(start >= berlin(3, 29, 3) && start <= berlin(3, 29, 3, 30))
        // Before the jump, the day that began yesterday at 02:30 still counts.
        #expect(LockGate.dayStart(now: berlin(3, 29, 1, 30), startMinutes: 150, calendar: Self.berlin) == berlin(3, 28, 2, 30))
    }

    @Test func theDayStartIsNeverAfterNowAndAtMostADayBefore() {
        var now = berlin(3, 27, 0)
        while now < berlin(3, 31, 0) {
            for minutes in [0, 150, 360, 23 * 60 + 59] {
                let start = LockGate.dayStart(now: now, startMinutes: minutes, calendar: Self.berlin)
                #expect(start <= now)
                #expect(now.timeIntervalSince(start) < 25 * 3600)
            }
            now.addTimeInterval(1800)
        }
    }

    // MARK: Sticky goal (R21.3)

    @Test func aMetGoalStaysMetUntilTheNextStartTime() {
        // Met today at some point; now 30 reviews are due and none were answered since.
        let met = gate(goalMetDayStart: at(6), due: 30, ready: 5)
        #expect(met.goalMet)
        #expect(!met.isActive)
        // Still the same lock day at 05:59 the next morning.
        #expect(gate(goalMetDayStart: at(6), now: at(5, 59, day: 17), due: 30).goalMet)
        // From the next start time on, the goal is open again.
        let nextDay = gate(goalMetDayStart: at(6), now: at(6, day: 17), due: 30)
        #expect(nextDay.isActive)
        #expect(nextDay.remaining == .reviews(20))
    }

    @Test func aStickyGoalReadsNoCountsAndYieldsToOffAndVacation() {
        var asked = false
        let met = LockGate.evaluate(
            enabled: true, startMinutes: 360, emergencyUntil: nil, goalMetDayStart: at(6), now: now, calendar: Self.calendar,
            isOnVacation: false, dueCount: 9, lessonReadyCount: 9, lessonBatchSize: 5,
            counts: { _ in asked = true; return LearningDayCounts() }
        )
        #expect(met.goalMet)
        #expect(!asked)
        #expect(gate(enabled: false, goalMetDayStart: at(6), due: 9).phase == .off)
        #expect(gate(goalMetDayStart: at(6), vacation: true, due: 9).phase == .off)
        // A changed start time is a different day start: the stored one no longer applies.
        #expect(gate(startMinutes: 420, goalMetDayStart: at(6), due: 9).isActive)
    }
}
