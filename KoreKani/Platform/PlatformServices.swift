import Foundation
import KoreanCore

/// Notification permission as the settings screen needs it (R9.4).
enum ReminderAuthorizationStatus: Sendable, Equatable {
    case notDetermined
    case denied
    case authorized
}

/// Schedules the daily review reminders (R9, design §9). The real implementation wraps
/// `UNUserNotificationCenter`; `AppModel` calls `reschedule` whenever progress, settings or the
/// scene phase change (R9.3).
@MainActor protocol ReminderScheduling: AnyObject {
    /// Removes the pending reminders and, when enabled, schedules the next seven
    /// (`ReminderPlanner.plan`). `reminderMinutes` is minutes after midnight.
    func reschedule(states: [ItemState], remindersEnabled: Bool, reminderMinutes: Int, now: Date)

    /// Asks for permission (R1.5). True when granted.
    func requestAuthorization() async -> Bool

    func authorizationStatus() async -> ReminderAuthorizationStatus

    /// One line per pending reminder, for the DEBUG readout (T6.11). Not localized.
    func pendingDescriptions() async -> [String]
}

/// Tells whether a Korean keyboard is active on the device (R10, design §9).
@MainActor protocol KeyboardDetecting: AnyObject {
    var isKoreanKeyboardActive: Bool { get }
}

#if DEBUG
/// Keeps the planned reminders in memory instead of scheduling them. For previews and tests.
/// Permission is whatever `status` says; a request while `.notDetermined` grants it when
/// `grantsRequest` is true and denies it otherwise.
@MainActor final class InMemoryReminderScheduler: ReminderScheduling {
    var status: ReminderAuthorizationStatus
    var grantsRequest: Bool
    private(set) var rescheduleCount = 0
    private(set) var requestCount = 0
    private(set) var pending: [ReminderEntry] = []

    init(status: ReminderAuthorizationStatus = .authorized, grantsRequest: Bool = true) {
        self.status = status
        self.grantsRequest = grantsRequest
    }

    func reschedule(states: [ItemState], remindersEnabled: Bool, reminderMinutes: Int, now: Date) {
        rescheduleCount += 1
        pending = remindersEnabled
            ? ReminderPlanner.plan(states: states, reminderMinutes: reminderMinutes, now: now, calendar: .current)
            : []
    }

    func requestAuthorization() async -> Bool {
        requestCount += 1
        if status == .notDetermined { status = grantsRequest ? .authorized : .denied }
        return status == .authorized
    }

    func authorizationStatus() async -> ReminderAuthorizationStatus {
        status
    }

    func pendingDescriptions() async -> [String] {
        pending.map { "reminder-\($0.index) \($0.fireDate.ISO8601Format()) \($0.dueCount)" }
    }
}

/// A keyboard detector with a fixed answer. For previews and tests.
@MainActor final class FixedKeyboardDetector: KeyboardDetecting {
    var isKoreanKeyboardActive: Bool

    init(isKoreanKeyboardActive: Bool) {
        self.isKoreanKeyboardActive = isKoreanKeyboardActive
    }
}
#endif
