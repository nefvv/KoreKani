import Foundation
import Testing
@testable import KoreanCore

@Suite("ProgressHistoryTests")
struct ProgressHistoryTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return calendar
    }()

    private func june(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 6, day: day, hour: 12))!
    }

    private func log(_ day: Int, _ from: Int, _ to: Int, review: Bool? = true) -> ProgressHistory.LogEntry {
        ProgressHistory.LogEntry(date: june(day), fromStage: from, toStage: to, isReview: review)
    }

    private func history(
        _ logs: [ProgressHistory.LogEntry], lessons: [Int] = [], finished: Int, harvested: Int, today: Int = 10
    ) -> ProgressHistory {
        ProgressHistory.build(
            logs: logs, lessonDates: lessons.map(june), finishedNow: finished, harvestedNow: harvested,
            today: june(today), calendar: calendar, minimumDays: 1
        )
    }

    @Test func upAndDown() {
        let result = history([log(7, 4, 5), log(8, 8, 9), log(10, 5, 4)], finished: 1, harvested: 1)
        #expect(result.days.map(\.finished) == [2, 2, 2, 1])
        #expect(result.days.map(\.harvested) == [0, 1, 1, 1])
        #expect(result.days.map(\.reviews) == [1, 1, 0, 1])
    }

    @Test func skipAndRelearn() {
        let result = history([log(8, 0, 9, review: nil), log(10, 9, 1, review: nil)], finished: 0, harvested: 0)
        #expect(result.days.map(\.finished) == [1, 1, 0])
        #expect(result.days.map(\.harvested) == [1, 1, 0])
        #expect(result.days.map(\.reviews) == [0, 0, 0])
    }

    @Test func oldLogsWithoutFlag() {
        #expect(log(1, 1, 2, review: nil).countsAsReview)
        #expect(log(1, 8, 7, review: nil).countsAsReview)
        #expect(!log(1, 0, 9, review: nil).countsAsReview)
        #expect(!log(1, 9, 1, review: nil).countsAsReview)
    }

    @Test func lessonsAndZeroDays() {
        let result = history([], lessons: [8, 8, 10], finished: 0, harvested: 0)
        #expect(result.days.map(\.lessons) == [2, 0, 1])
    }

    @Test func anchoredAtTheCurrentCountsAndNeverNegative() {
        let result = history([log(9, 4, 5), log(10, 4, 5)], finished: 1, harvested: 0)
        #expect(result.days.map(\.finished) == [0, 1])
        #expect(history([], finished: 7, harvested: 3).days.map(\.finished) == [7])
    }

    @Test func coversTheMinimumAndIgnoresTheFuture() {
        let result = ProgressHistory.build(
            logs: [log(20, 4, 5)], lessonDates: [june(21)], finishedNow: 2, harvestedNow: 0,
            today: june(10), calendar: calendar
        )
        #expect(result.days.count == 30)
        #expect(result.days.last?.finished == 2)
        #expect(result.days.allSatisfy { $0.reviews == 0 && $0.lessons == 0 })
    }
}
