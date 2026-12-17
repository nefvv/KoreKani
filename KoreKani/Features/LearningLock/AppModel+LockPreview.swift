#if DEBUG
import Foundation
import KoreanCore

/// Ready-made Lern-Sperre states for previews and tests. The emergency password is "1234".
extension AppModel {
    static let lockPreviewPassword = "1234"

    /// Lern-Sperre on, 8 reviews due, none answered today: "noch 8 Wiederholungen".
    static var lockOn: AppModel {
        lockModel { store, content, now in
            store.overwrite(reviewStates(content, count: 8, now: now), at: now)
        }
    }

    /// Lern-Sperre on, nothing due, lessons ready: "eine Lektion bis zum Tagesziel".
    static var lockOnLessons: AppModel {
        lockModel { _, _, _ in }
    }

    /// Lern-Sperre on and a lesson batch passed today: "Tagesziel erreicht".
    static var lockGoalMet: AppModel {
        lockModel { store, content, now in
            for item in (content.levels.first?.items ?? []).prefix(5) {
                store.passLesson(itemID: item.id, at: now)
            }
        }
    }

    /// Lern-Sperre on, reviews due, and an emergency unlock running.
    static var lockEmergency: AppModel {
        let model = lockOn
        _ = model.emergencyUnlock(password: lockPreviewPassword)
        return model
    }

    private static func lockModel(_ setup: @escaping (ProgressStore, Content, Date) -> Void) -> AppModel {
        let model = preview(defaults: LockPreviewDefaults.fresh(), setup: setup)
        _ = model.enableLock(password: lockPreviewPassword)
        return model
    }

    private static func reviewStates(_ content: Content, count: Int, now: Date) -> [ItemState] {
        (content.levels.first?.items ?? []).prefix(count).map {
            ItemState(itemID: $0.id, stage: 1, unlockedAt: now, startedAt: now, nextReviewAt: now.addingTimeInterval(-3600))
        }
    }
}

private enum LockPreviewDefaults {
    /// Previews share one defaults suite name; wipe it so lock state never leaks between previews.
    static func fresh() -> UserDefaults {
        let name = "KoreKani.preview.lock"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
    }
}
#endif
