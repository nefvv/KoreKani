import Foundation
import UserNotifications
import KoreanCore

/// The real `ReminderScheduling` on `UNUserNotificationCenter` (design §9, R9).
///
/// `reschedule` removes the pending requests `reminder-0` … `reminder-6` and, when reminders
/// are on, adds one non-repeating calendar notification per `ReminderPlanner` entry. Calls are
/// chained, so a later `reschedule` never overtakes an earlier one.
@MainActor final class NotificationScheduler: ReminderScheduling {
    static let identifiers = (0..<7).map { "reminder-\($0)" }

    private let center: UNUserNotificationCenter
    private let calendar: Calendar
    private var lastTask: Task<Void, Never>?

    init(center: UNUserNotificationCenter = .current(), calendar: Calendar = .current) {
        self.center = center
        self.calendar = calendar
    }

    /// The request for one planned reminder: id `reminder-<index>`, text with the plural
    /// variant "1 Wort wartet auf dich." (R9.2), a non-repeating trigger at the fire date.
    static func request(for entry: ReminderEntry, calendar: Calendar) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.body = String(localized: "reminder.body \(entry.dueCount)")
        content.sound = .default
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: entry.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return UNNotificationRequest(identifier: "reminder-\(entry.index)", content: content, trigger: trigger)
    }

    func reschedule(states: [ItemState], remindersEnabled: Bool, reminderMinutes: Int, now: Date) {
        let entries = remindersEnabled
            ? ReminderPlanner.plan(states: states, reminderMinutes: reminderMinutes, now: now, calendar: calendar)
            : []
        let requests = entries.map { Self.request(for: $0, calendar: calendar) }
        let center = center
        let previous = lastTask
        lastTask = Task {
            await previous?.value
            center.removePendingNotificationRequests(withIdentifiers: Self.identifiers)
            for request in requests {
                try? await center.add(request)
            }
        }
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func authorizationStatus() async -> ReminderAuthorizationStatus {
        switch await center.notificationSettings().authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: .authorized
        }
    }

    func pendingDescriptions() async -> [String] {
        await lastTask?.value
        let pending = await center.pendingNotificationRequests()
        return pending
            .filter { Self.identifiers.contains($0.identifier) }
            .sorted { $0.identifier < $1.identifier }
            .map { request in
                let date = (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
                return "\(request.identifier) \(date?.ISO8601Format() ?? "-") \(request.content.body)"
            }
    }
}
