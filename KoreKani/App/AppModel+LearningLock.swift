import Foundation

/// What a password prompt of the Lern-Sperre can end with.
enum LockPasswordResult: Equatable, Sendable {
    case ok
    case wrongPassword
    /// A new password shorter than `AppModel.minimumLockPasswordLength`.
    case tooShort
    /// The password could not be stored (Keychain error).
    case failed
}

/// The Lern-Sperre light (R21, design §15): the password flows, the emergency unlock and the
/// answer of the Shortcuts action. The rules themselves are `LockGate`.
extension AppModel {
    /// R21.1: at least 4 characters.
    static let minimumLockPasswordLength = 4

    /// What the Shortcuts action "Lern-Sperre aktiv?" answers (R21.2). Re-reads the snapshot first:
    /// the app may have been launched in the background just for the action, or have been
    /// sitting in memory since the last answer.
    func isLockActive() -> Bool {
        refresh()
        return lockGate.isActive
    }

    /// Turns the Lern-Sperre on with a new password (R21.1; the caller asks twice).
    func enableLock(password: String) -> LockPasswordResult {
        guard password.count >= Self.minimumLockPasswordLength else { return .tooShort }
        guard lockPasswords.setPassword(password) else { return .failed }
        settings.lockEnabled = true
        settings.lockEmergencyUntil = nil
        refresh()
        return .ok
    }

    /// Turns it off (R21.4: needs the password) and forgets the password. Without a stored
    /// password (a backup restored onto a new iPhone keeps the settings but not the device-only
    /// Keychain item) nobody could ever turn it off, so then any input does.
    func disableLock(password: String) -> LockPasswordResult {
        guard !lockPasswords.hasPassword || lockPasswords.verify(password) else { return .wrongPassword }
        settings.lockEnabled = false
        settings.lockEmergencyUntil = nil
        lockPasswords.deletePassword()
        refresh()
        return .ok
    }

    /// Changes the daily start (R21.4: needs the password).
    func setLockStart(minutes: Int, password: String) -> LockPasswordResult {
        guard lockPasswords.verify(password) else { return .wrongPassword }
        settings.lockStartMinutes = minutes
        refresh()
        return .ok
    }

    /// Replaces the password (R21.4: needs the current one).
    func changeLockPassword(current: String, new: String) -> LockPasswordResult {
        guard lockPasswords.verify(current) else { return .wrongPassword }
        guard new.count >= Self.minimumLockPasswordLength else { return .tooShort }
        return lockPasswords.setPassword(new) ? .ok : .failed
    }

    /// "Notfall-Entsperren" (R21.4): with the right password the action answers false for one hour.
    func emergencyUnlock(password: String) -> LockPasswordResult {
        guard lockPasswords.verify(password) else { return .wrongPassword }
        refresh()
        let cutoff = now.addingTimeInterval(-Self.lockEmergencyLogKeep)
        settings.lockEmergencyLog = settings.lockEmergencyLog.filter { $0 > cutoff } + [now]
        settings.lockEmergencyUntil = now.addingTimeInterval(LockGate.emergencyDuration)
        refresh()
        return .ok
    }

    /// Emergency unlocks in the current calendar week (R21.1).
    var lockEmergencyCountThisWeek: Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return 0 }
        return settings.lockEmergencyLog.filter { week.contains($0) }.count
    }

    /// The log only needs the current week; keep a few weeks.
    private static let lockEmergencyLogKeep: TimeInterval = 28 * 86_400

    /// The start time as a date on the current day, for a `DatePicker` with `.hourAndMinute`.
    var lockStartTime: Date {
        calendar.date(bySettingHour: settings.lockStartMinutes / 60, minute: settings.lockStartMinutes % 60, second: 0, of: now) ?? now
    }

    /// Minutes after midnight of a picked time, in the learner's calendar.
    func lockMinutes(of time: Date) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: time)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }
}
