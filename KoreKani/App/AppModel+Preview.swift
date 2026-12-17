#if DEBUG
import Foundation
import KoreanCore

/// Models for SwiftUI previews and tests: in-memory store, fixed clock, seeded randomness.
extension AppModel {
    /// 2026-11-16 09:30 UTC. Not on a full hour, so the hour rounding of design §3 is visible.
    static let previewDate = Date(timeIntervalSince1970: 1_794_821_400)

    /// A started model on an in-memory store.
    ///
    /// - Parameters:
    ///   - content: defaults to the bundled content.
    ///   - clock: keep a reference to move time in tests.
    ///   - defaults: defaults to a cleared suite for previews; tests pass their own suite.
    ///   - setup: runs after a first reconciliation and before `start()`, which reconciles again
    ///     (so the level unlock sees the scenario). Use `ProgressStore.overwrite` to set states.
    static func preview(
        content: Content? = nil,
        clock: FixedClock = FixedClock(previewDate),
        defaults: UserDefaults? = nil,
        keyboard: any KeyboardDetecting = FixedKeyboardDetector(isKoreanKeyboardActive: true),
        reminders: any ReminderScheduling = InMemoryReminderScheduler(),
        seed: UInt64 = 1,
        calendar: Calendar = .current,
        lockPasswords: any LockPasswordStore = InMemoryLockPasswordStore(),
        setup: (ProgressStore, Content, Date) -> Void = { _, _, _ in }
    ) -> AppModel {
        do {
            let content = try content ?? ContentLoader.loadBundled(preferredLanguages: ["de"])
            let store = ProgressStore(container: try ProgressStore.makeContainer(inMemory: true), content: content)
            store.reconcile(at: clock.now())
            setup(store, content, clock.now())
            let model = AppModel(
                content: content,
                store: store,
                clock: clock,
                settings: AppSettings(defaults: defaults ?? previewDefaults()),
                reminders: reminders,
                keyboard: keyboard,
                randomSource: SeededGenerator(seed: seed),
                calendar: calendar,
                lockPasswords: lockPasswords
            )
            model.start()
            return model
        } catch {
            preconditionFailure("Preview model failed: \(error)")
        }
    }

    // MARK: - Home states of T6.2

    /// Level 1 unlocked, every item lesson-ready.
    static var firstLaunch: AppModel { preview() }

    /// 8 items due, the rest of level 1 lesson-ready.
    static var reviewsAndLessons: AppModel {
        preview { store, content, now in
            store.overwrite(started(Array(levelItems(content).prefix(8)), stage: 1, nextReview: now.addingTimeInterval(-3600), now: now), at: now)
        }
    }

    /// 5 items in review but none due, the rest of level 1 lesson-ready.
    static var onlyLessons: AppModel {
        preview { store, content, now in
            store.overwrite(started(Array(levelItems(content).prefix(5)), stage: 1, nextReview: now.addingTimeInterval(3 * 3600), now: now), at: now)
        }
    }

    /// Every item of level 1 in review, the next one in a few hours.
    static var nothingDue: AppModel {
        preview { store, content, now in
            let items = levelItems(content)
            let states = items.enumerated().map { index, item in
                started([item], stage: 1 + index % 4, nextReview: now.addingTimeInterval(Double(3 + index) * 3600), now: now)[0]
            }
            store.overwrite(states, at: now)
        }
    }

    /// Every level unlocked and every item harvested; all sheets already shown.
    static var everythingLearned: AppModel {
        preview { store, content, now in
            unlockAllLevels(store, content, now)
            let states = content.allItems.map { item in
                ItemState(itemID: item.id, stage: 9, unlockedAt: now, startedAt: now, burnedAt: now, correctResults: 8)
            }
            store.overwrite(states, at: now)
            if let last = content.lastLevelNumber {
                store.markCompletionShown(level: last)
            }
        }
    }

    /// Every level unlocked, every item in stages 1–4, half of them due: shows the hint of R2.6
    /// when the content has more than 50 items.
    static var overload: AppModel {
        preview { store, content, now in
            unlockAllLevels(store, content, now)
            let states = content.allItems.enumerated().map { index, item in
                let next = now.addingTimeInterval(index.isMultiple(of: 2) ? -3600 : 5 * 3600)
                return started([item], stage: 1 + index % 4, nextReview: next, now: now)[0]
            }
            store.overwrite(states, at: now)
        }
    }

    /// Every level unlocked, all items overdue: the big pile hint (R2.7) and the due-now-only
    /// forecast text (R2.8).
    static var backlog: AppModel {
        preview { store, content, now in
            unlockAllLevels(store, content, now)
            let states = content.allItems.map {
                started([$0], stage: 2, nextReview: now.addingTimeInterval(-3600), now: now)[0]
            }
            store.overwrite(states, at: now)
        }
    }

    /// Vacation mode on since two days, with reviews that would be due: the Home vacation card.
    static var onVacation: AppModel {
        let model = preview { store, content, now in
            store.overwrite(started(Array(levelItems(content).prefix(8)), stage: 2, nextReview: now.addingTimeInterval(-3600), now: now), at: now)
        }
        model.settings.vacationStart = previewDate.addingTimeInterval(-2 * 86_400)
        model.refresh()
        return model
    }

    // MARK: - Helpers

    private static func previewDefaults() -> UserDefaults {
        let name = "KoreKani.preview"
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private static func levelItems(_ content: Content) -> [ContentItem] {
        content.levels.first?.items ?? []
    }

    private static func started(_ items: [ContentItem], stage: Int, nextReview: Date, now: Date) -> [ItemState] {
        items.map {
            ItemState(itemID: $0.id, stage: stage, unlockedAt: now, startedAt: now, nextReviewAt: nextReview)
        }
    }

    /// Every level unlocked with its sheet shown, in one batch (5000 words). The callers then
    /// overwrite the stages they want.
    private static func unlockAllLevels(_ store: ProgressStore, _ content: Content, _ now: Date) {
        guard let last = content.lastLevelNumber else { return }
        store.markLevelsKnown(through: last, at: now)
    }
}
#endif
