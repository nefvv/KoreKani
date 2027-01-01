import SwiftUI
import KoreanCore

/// The topics of the settings overview (R32.1), in their order on screen.
enum SettingsTopic: String, CaseIterable, Identifiable {
    case learning, sound, appearance, pauses, lock, data, guide, about

    var id: String { rawValue }

    /// Accessibility identifier of the overview row.
    var identifier: String { "settings-\(rawValue)" }

    var symbol: String {
        switch self {
        case .learning: "book.fill"
        case .sound: "speaker.wave.2.fill"
        case .appearance: "paintpalette.fill"
        case .pauses: "bell.fill"
        case .lock: "lock.fill"
        case .data: "externaldrive.fill"
        case .guide: "lightbulb.fill"
        case .about: "info"
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .learning: LocalizedStringResource("settings.topic.learning", table: "Settings")
        case .sound: LocalizedStringResource("settings.topic.sound", table: "Settings")
        case .appearance: LocalizedStringResource("settings.appearance", table: "Settings")
        case .pauses: LocalizedStringResource("settings.topic.pauses", table: "Settings")
        case .lock: LocalizedStringResource("learninglock.settings.header", table: "LearningLock")
        case .data: LocalizedStringResource("settings.topic.data", table: "Settings")
        case .guide: LocalizedStringResource("settings.guide", table: "Settings")
        case .about: LocalizedStringResource("settings.topic.about", table: "Settings")
        }
    }

    func color(in theme: AppTheme) -> Color {
        switch self {
        case .learning: theme.accent
        case .sound: theme.facetColor(.meaning)
        case .appearance: theme.stageColor(.blossom)
        case .pauses: theme.stageColor(.plant)
        case .lock: theme.facetColor(.recall)
        case .data: theme.stageColor(.harvested)
        case .guide: theme.stageColor(.seedling)
        case .about: theme.stageColor(.tree)
        }
    }

    /// The second line of the row: the current value, or what is inside.
    @MainActor func summary(_ model: AppModel) -> String {
        let settings = model.settings
        switch self {
        case .learning:
            return String(localized: "settings.summary.batch \(settings.lessonBatchSize)", table: "Settings")
        case .sound:
            return switch (settings.sounds, settings.haptics) {
            case (true, true): String(localized: "settings.summary.sound.both", table: "Settings")
            case (true, false): String(localized: "settings.summary.sound.sounds", table: "Settings")
            case (false, true): String(localized: "settings.summary.sound.haptics", table: "Settings")
            case (false, false): String(localized: "settings.summary.sound.none", table: "Settings")
            }
        case .appearance:
            return String(localized: settings.theme.displayName)
        case .pauses:
            if model.isOnVacation { return String(localized: "settings.summary.vacation", table: "Settings") }
            if !settings.remindersEnabled { return String(localized: "settings.summary.noReminder", table: "Settings") }
            if model.showsReminderPermissionHint {
                return String(localized: "settings.summary.reminderDenied", table: "Settings")
            }
            let time = model.reminderTime.formatted(date: .omitted, time: .shortened)
            return String(localized: "settings.summary.reminder \(time)", table: "Settings")
        case .lock:
            guard settings.lockEnabled else { return String(localized: "settings.summary.lockOff", table: "Settings") }
            let time = model.lockStartTime.formatted(date: .omitted, time: .shortened)
            return String(localized: "settings.summary.lockOn \(time)", table: "Settings")
        case .data:
            return String(localized: "settings.summary.data", table: "Settings")
        case .guide:
            return String(localized: "settings.summary.guide", table: "Settings")
        case .about:
            return String(localized: "settings.summary.version \(model.appVersion)", table: "Settings")
        }
    }
}
