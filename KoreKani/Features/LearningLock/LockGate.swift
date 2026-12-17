import Foundation

/// The Lern-Sperre rules (R21.2, R21.3, design §15) as one pure value: what the Shortcuts action
/// answers and what the Home card shows come from the same evaluation, so they always agree.
///
/// Nothing here reads the system clock: the day start is derived from the injected `now` and
/// `Calendar`. The day's counts come from a closure, which `AppModel` fills with two count
/// queries (`ProgressStoring.learningDayCounts(since:)`); it is not called while the lock is off.
struct LockGate: Equatable, Sendable {
    /// Reviews that meet the goal (R21.3).
    static let reviewGoal = 20
    /// How long an emergency unlock lasts (R21.4).
    static let emergencyDuration: TimeInterval = 3600

    /// What is left of the goal.
    enum Remaining: Equatable, Sendable {
        /// This many more reviews.
        case reviews(Int)
        /// This many more lessons ("eine Lektion" on Home, whatever the number).
        case lessons(Int)
    }

    enum Phase: Equatable, Sendable {
        /// Lern-Sperre off, or vacation mode on.
        case off
        /// On, but nothing to review or learn and no review answered today.
        case nothingToLearn
        case goalMet
        case open
    }

    /// The most recent start time (R21.3). Only meaningful while the lock is on.
    let dayStart: Date
    let phase: Phase
    /// Set while the goal is open.
    let remaining: Remaining?
    /// An emergency unlock is running (R21.4).
    let emergencyRunning: Bool

    /// R21.2: true exactly when the Shortcuts action returns true.
    var isActive: Bool { phase == .open && !emergencyRunning }
    var goalMet: Bool { phase == .goalMet }

    /// The start of the day that `now` belongs to: today at `startMinutes`, or yesterday's when
    /// that time has not come yet. Wall-clock time of `calendar`, so daylight saving cannot shift it.
    static func dayStart(now: Date, startMinutes: Int, calendar: Calendar) -> Date {
        let minutes = min(max(startMinutes, 0), 24 * 60 - 1)
        func start(of day: Date) -> Date {
            calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day) ?? day
        }
        let today = start(of: now)
        if today <= now { return today }
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now
        return start(of: yesterday)
    }

    /// Whether a stored day start (`goalMetDayStart`) is the day start `dayStart`. Both come
    /// from `dayStart(now:startMinutes:calendar:)`; the tolerance only guards the stored copy.
    static func isSameDayStart(_ stored: Date, _ dayStart: Date) -> Bool {
        abs(stored.timeIntervalSince(dayStart)) < 1
    }

    /// - Parameters:
    ///   - goalMetDayStart: the day start of the day whose goal was last seen met (sticky goal,
    ///     R21.3): while it is the current day start, the goal stays met and no counts are read.
    ///   - dueCount: reviews due now (0 on vacation).
    ///   - lessonReadyCount: lessons still to learn (stage 0).
    ///   - counts: what was done since the day start; read only when the lock is on.
    static func evaluate(
        enabled: Bool,
        startMinutes: Int,
        emergencyUntil: Date?,
        goalMetDayStart: Date?,
        now: Date,
        calendar: Calendar,
        isOnVacation: Bool,
        dueCount: Int,
        lessonReadyCount: Int,
        lessonBatchSize: Int,
        counts: (Date) -> LearningDayCounts
    ) -> LockGate {
        let dayStart = dayStart(now: now, startMinutes: startMinutes, calendar: calendar)
        let emergency = emergencyUntil.map { $0 > now } ?? false
        guard enabled, !isOnVacation else {
            return LockGate(dayStart: dayStart, phase: .off, remaining: nil, emergencyRunning: emergency)
        }
        // Once met, met until the next start time, even when new reviews fall due (R21.3).
        if let goalMetDayStart, isSameDayStart(goalMetDayStart, dayStart) {
            return LockGate(dayStart: dayStart, phase: .goalMet, remaining: nil, emergencyRunning: emergency)
        }
        let done = counts(dayStart)
        let reviewsMet = done.reviews >= reviewGoal || (done.reviews >= 1 && dueCount == 0)
        // Without due reviews the goal is one lesson batch, or all lessons that were ready.
        let lessonsMet = dueCount == 0 && done.lessons >= 1 && (done.lessons >= lessonBatchSize || lessonReadyCount == 0)
        if reviewsMet || lessonsMet {
            return LockGate(dayStart: dayStart, phase: .goalMet, remaining: nil, emergencyRunning: emergency)
        }
        if dueCount == 0 && lessonReadyCount == 0 {
            return LockGate(dayStart: dayStart, phase: .nothingToLearn, remaining: nil, emergencyRunning: emergency)
        }
        let remaining: Remaining
        if dueCount > 0 {
            remaining = .reviews(max(1, min(reviewGoal - done.reviews, dueCount)))
        } else {
            let needed = min(lessonBatchSize, lessonReadyCount + done.lessons) - done.lessons
            remaining = .lessons(max(1, needed))
        }
        return LockGate(dayStart: dayStart, phase: .open, remaining: remaining, emergencyRunning: emergency)
    }

    /// The gate of a lock that is off.
    static let off = LockGate(dayStart: .distantPast, phase: .off, remaining: nil, emergencyRunning: false)
}
