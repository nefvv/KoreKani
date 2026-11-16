import Foundation

/// One local notification to schedule (R9.2, design §9).
public struct ReminderEntry: Sendable, Equatable, Identifiable {
    /// 0…6: position among the next seven reminder times. The notification id is `reminder-<index>`.
    public let index: Int
    public let fireDate: Date
    /// Reviews due by `fireDate` if none are done until then. Always > 0.
    public let dueCount: Int

    public var id: Int { index }

    public init(index: Int, fireDate: Date, dueCount: Int) {
        self.index = index
        self.fireDate = fireDate
        self.dueCount = dueCount
    }
}

/// Works out which daily reminders to schedule. The app's `NotificationScheduler` turns the
/// entries into notification requests; this part has no UI and is tested here.
public enum ReminderPlanner {
    /// The next `count` reminder times after `now`: one per day at `reminderMinutes` minutes after
    /// midnight in `calendar`'s time zone. Today's time is included only if it is still ahead.
    public static func nextReminderTimes(after now: Date, reminderMinutes: Int, count: Int = 7, calendar: Calendar) -> [Date] {
        let minutes = min(max(reminderMinutes, 0), 1439)
        let components = DateComponents(hour: minutes / 60, minute: minutes % 60, second: 0)
        var times: [Date] = []
        var cursor = now
        while times.count < count,
              let next = calendar.nextDate(after: cursor, matching: components, matchingPolicy: .nextTime) {
            times.append(next)
            cursor = next
        }
        return times
    }

    /// For each of the next seven reminder times: the number of items in stages 1–8 with
    /// `nextReviewAt ≤` that time. Times with a count of 0 are left out, so the result has
    /// between 0 and 7 entries; `index` keeps the position of the reminder time.
    public static func plan(states: [ItemState], reminderMinutes: Int, now: Date, calendar: Calendar) -> [ReminderEntry] {
        let times = nextReminderTimes(after: now, reminderMinutes: reminderMinutes, count: 7, calendar: calendar)
        let scheduled = states.filter(\.isInReview).compactMap(\.nextReviewAt)
        return times.enumerated().compactMap { index, fireDate in
            let due = scheduled.filter { $0 <= fireDate }.count
            return due > 0 ? ReminderEntry(index: index, fireDate: fireDate, dueCount: due) : nil
        }
    }
}
