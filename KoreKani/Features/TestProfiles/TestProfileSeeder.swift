#if DEBUG
import Foundation
import KoreanCore
import SwiftData

/// The learner simulation behind the test profiles. `states(for:content:now:)` is a pure function
/// (same `now` → same result); `seed(...)` writes its result into a store and the settings.
///
/// One simulator, parameterised per profile (`Plan`): level k starts `daysPerLevel` after level
/// k−1, its lessons come in batches of 5 over the first days of the level, and every lessoned
/// item is then reviewed as the learner would have: late by a few hours, sometimes wrong, until
/// the simulated learner stopped (or until now). Randomness is a `SeededGenerator` with a
/// constant seed per profile.
enum TestProfileSeeder {
    /// The settings a profile starts with.
    struct SettingsPlan: Equatable, Sendable {
        var onboardingDone = true
        var keyboardHintShown = true
        var remindersEnabled = false
    }

    /// What `seed` writes: the item states and the level bookkeeping.
    struct Seed: Sendable {
        var states: [ItemState] = []
        /// Levels 1…`unlockedThrough` are unlocked and their sheets count as shown.
        var unlockedThrough = 1
        var unlockDates: [Int: Date] = [:]
        var settings = SettingsPlan()
        /// The simulated reviews, for the streak and "Fortschritt".
        var logs: [Log] = []
    }

    struct Log: Sendable {
        var itemID: String
        var entry: ProgressHistory.LogEntry
        var incorrectAnswers: Int
    }

    /// Only the newest reviews are stored, so that seeding the big profiles stays quick.
    static let logLimit = 6000

    /// The parameters of the generic simulation.
    struct Plan: Sendable {
        var startDaysAgo: Double
        var stopDaysAgo: Double = 0
        var daysPerLevel: Double
        var targetLevel: Int
        /// The first simulated level; the ones below are skipped as known.
        var firstLevel = 1
        var lessonFraction = 1.0
        /// Probability that a review has no mistake.
        var accuracy = 0.9
        var latenessHours: ClosedRange<Double> = 0...6
        /// From this level on, all lessons happen in the last 72 hours.
        var crammedFromLevel: Int?
        var settings = SettingsPlan()
    }

    static let day: TimeInterval = 86_400
    static let hour: TimeInterval = 3600

    // MARK: - Writing

    /// Fills `store` and `settings` for `profile`. The store must be empty (only reconciled).
    ///
    /// Level rows go straight into the context and every item row comes from one `overwrite`:
    /// the store's `unlock(level:)` re-reads all item rows per level, which made `finished`
    /// (5,000 words) take 8 s to seed.
    @MainActor static func seed(_ profile: TestProfile, store: ProgressStore, settings: AppSettings, content: Content, now: Date) {
        let seed = states(for: profile, content: content, now: now)
        let existing = Set(((try? store.context.fetch(FetchDescriptor<LevelProgress>())) ?? []).map(\.level))
        for level in 1...max(seed.unlockedThrough, 1) where content.level(number: level) != nil && !existing.contains(level) {
            let row = LevelProgress()
            row.level = level
            row.unlockedAt = seed.unlockDates[level] ?? now
            row.levelUpShown = true
            store.context.insert(row)
        }
        for log in seed.logs.sorted(by: { $0.entry.date > $1.entry.date }).prefix(logLimit) {
            let row = ReviewLog()
            row.itemID = log.itemID
            row.reviewedAt = log.entry.date
            row.fromStage = log.entry.fromStage
            row.toStage = log.entry.toStage
            row.incorrectAnswers = log.incorrectAnswers
            row.isReview = log.entry.isReview
            store.context.insert(row)
        }
        store.overwrite(seed.states, at: now)
        settings.onboardingDone = seed.settings.onboardingDone
        settings.keyboardHintShown = seed.settings.keyboardHintShown
        settings.remindersEnabled = seed.settings.remindersEnabled
    }

    // MARK: - Computing (pure)

    static func states(for profile: TestProfile, content: Content, now: Date) -> Seed {
        var learner = Learner(seed: profile.seed)
        switch profile {
        case .new:
            return Seed(settings: SettingsPlan(onboardingDone: false, keyboardHintShown: false))
        case .firstWeek:
            return simulate(Plan(
                startDaysAgo: 5, daysPerLevel: 8, targetLevel: 1, lessonFraction: 0.6, accuracy: 0.8,
                latenessHours: 4...20,
                settings: SettingsPlan(keyboardHintShown: false)
            ), content: content, now: now, learner: &learner)
        case .levelUp:
            return levelUp(content: content, now: now)
        case .waiting:
            var seed = simulate(Plan(startDaysAgo: 22, daysPerLevel: 6, targetLevel: 4), content: content, now: now, learner: &learner)
            quiet(&seed.states, now: now)
            return seed
        case .steady:
            return simulate(Plan(
                startDaysAgo: 92, daysPerLevel: 8, targetLevel: 12, lessonFraction: 0.5, accuracy: 0.88,
                latenessHours: 0...14, settings: SettingsPlan(remindersEnabled: true)
            ), content: content, now: now, learner: &learner)
        case .overloaded:
            return simulate(Plan(startDaysAgo: 27, daysPerLevel: 6, targetLevel: 6, latenessHours: 10...30, crammedFromLevel: 5), content: content, now: now, learner: &learner)
        case .comeback:
            return simulate(Plan(
                startDaysAgo: 278, stopDaysAgo: 122, daysPerLevel: 9, targetLevel: 18, lessonFraction: 0.6
            ), content: content, now: now, learner: &learner)
        case .level50:
            return simulate(Plan(startDaysAgo: 494, daysPerLevel: 10, targetLevel: 50, lessonFraction: 0.4, latenessHours: 0...36), content: content, now: now, learner: &learner)
        case .skipped:
            return skipped(content: content, now: now, learner: &learner)
        case .finished:
            return finished(content: content, now: now, learner: &learner)
        }
    }

    /// The generic simulation of `Plan`.
    static func simulate(_ plan: Plan, content: Content, now: Date, learner: inout Learner) -> Seed {
        learner.accuracy = plan.accuracy
        learner.latenessHours = plan.latenessHours
        let target = min(plan.targetLevel, content.lastLevelNumber ?? plan.targetLevel)
        let start = now.addingTimeInterval(-plan.startDaysAgo * day)
        let stop = min(now, now.addingTimeInterval(-plan.stopDaysAgo * day))
        var seed = Seed(unlockedThrough: target)
        seed.settings = plan.settings
        for level in plan.firstLevel...max(target, plan.firstLevel) {
            guard let items = content.level(number: level)?.items else { continue }
            let crammed = plan.crammedFromLevel.map { level >= $0 } ?? false
            let levelStart = crammed
                ? now.addingTimeInterval(-72 * hour)
                : start.addingTimeInterval(Double(level - plan.firstLevel) * plan.daysPerLevel * day)
            let spread = crammed ? 71 * hour : min(3, plan.daysPerLevel / 2) * day
            let lessoned = level == target ? Int((Double(items.count) * plan.lessonFraction).rounded()) : items.count
            let batches = max(1, (lessoned + 4) / 5)
            seed.unlockDates[level] = levelStart
            for (index, item) in items.enumerated() {
                var state = ItemState(itemID: item.id, stage: 0, unlockedAt: levelStart)
                if index < lessoned {
                    let lessonAt = min(levelStart.addingTimeInterval(spread * Double(index / 5) / Double(batches)), stop)
                    state = learner.advance(SRSEngine.passLesson(state, at: lessonAt), until: stop)
                }
                seed.states.append(state)
            }
        }
        seed.logs = learner.logs
        return seed
    }

    /// One correct review at `now − 20 min` for everything due within the next 30 minutes, so
    /// that nothing is due and the next review is hours away.
    static func quiet(_ states: inout [ItemState], now: Date) {
        for index in states.indices where states[index].isInReview {
            if let next = states[index].nextReviewAt, next <= now.addingTimeInterval(30 * 60) {
                states[index] = SRSEngine.applyReview(to: states[index], incorrectAnswers: 0, at: now.addingTimeInterval(-20 * 60))
            }
        }
    }

    /// Level 3 handcrafted so that two correct answers unlock level 4.
    private static func levelUp(content: Content, now: Date) -> Seed {
        var seed = Seed(unlockedThrough: 3)
        seed.settings = SettingsPlan()
        let started = now.addingTimeInterval(-20 * day)
        func state(_ id: String, stage: Int, nextReview: Date) -> ItemState {
            ItemState(
                itemID: id, stage: stage, unlockedAt: started, startedAt: started, nextReviewAt: nextReview,
                correctResults: stage, incorrectResults: 0
            )
        }
        for level in 1...3 {
            seed.unlockDates[level] = now.addingTimeInterval(-Double(24 - level * 4) * day)
            let items = content.level(number: level)?.items ?? []
            if level < 3 {
                for (index, item) in items.enumerated() {
                    seed.states.append(state(item.id, stage: 6 + index % 3, nextReview: now.addingTimeInterval(Double(10 + index % 20) * day)))
                }
                continue
            }
            let threshold = LevelUnlocker.threshold(itemCount: items.count)
            let knownCount = max(0, threshold - 2)
            let dueCount = min(5, max(0, items.count - knownCount))
            for (index, item) in items.enumerated() {
                if index < knownCount {
                    seed.states.append(state(item.id, stage: 5 + index % 2, nextReview: now.addingTimeInterval(Double(3 + index % 5) * day)))
                } else if index < knownCount + dueCount {
                    seed.states.append(state(item.id, stage: 4, nextReview: now.addingTimeInterval(-hour)))
                } else {
                    seed.states.append(state(item.id, stage: 3, nextReview: now.addingTimeInterval(Double(6 + index % 12) * hour)))
                }
            }
        }
        return seed
    }

    /// Levels 1–15 skipped, 16–17 simulated, three words of level 3 learned again.
    private static func skipped(content: Content, now: Date, learner: inout Learner) -> Seed {
        let knownAt = now.addingTimeInterval(-14 * day)
        var seed = simulate(Plan(
            startDaysAgo: 14, daysPerLevel: 9, targetLevel: 17, firstLevel: 16, lessonFraction: 0.5
        ), content: content, now: now, learner: &learner)
        seed.unlockedThrough = 17
        var known: [ItemState] = []
        let relearnAt = now.addingTimeInterval(-10 * day)
        var relearned = 0
        for level in 1...15 {
            seed.unlockDates[level] = knownAt
            for (index, item) in (content.level(number: level)?.items ?? []).enumerated() {
                var state = ItemState(itemID: item.id, stage: 9, unlockedAt: knownAt, burnedAt: knownAt)
                if level == 3, index % 7 == 0, relearned < 3, let again = SRSEngine.relearn(state, at: relearnAt) {
                    learner.accuracy = 0.2
                    learner.latenessHours = 6...30
                    state = learner.advance(again, until: now)
                    relearned += 1
                }
                known.append(state)
            }
        }
        seed.states = known + seed.states
        seed.logs = learner.logs
        return seed
    }

    /// All 100 levels: 1–99 harvested over the past year, level 100 on the way.
    private static func finished(content: Content, now: Date, learner: inout Learner) -> Seed {
        let last = content.lastLevelNumber ?? 1
        var seed = Seed(unlockedThrough: last)
        let unlocked = now.addingTimeInterval(-400 * day)
        for level in 1...last {
            seed.unlockDates[level] = unlocked
            let items = content.level(number: level)?.items ?? []
            if level < last {
                for item in items {
                    let burned = now.addingTimeInterval(-Double.random(in: 1...365, using: &learner.rng) * day)
                    seed.states.append(ItemState(
                        itemID: item.id, stage: 9, unlockedAt: unlocked,
                        startedAt: burned.addingTimeInterval(-200 * day), burnedAt: burned, correctResults: 9
                    ))
                }
                continue
            }
            let threshold = LevelUnlocker.threshold(itemCount: items.count)
            for (index, item) in items.enumerated() {
                let known = index < threshold
                seed.states.append(ItemState(
                    itemID: item.id, stage: known ? 5 + index % 4 : 3 + index % 2, unlockedAt: unlocked,
                    startedAt: now.addingTimeInterval(-30 * day),
                    nextReviewAt: now.addingTimeInterval(Double(2 + index % 20) * day),
                    correctResults: 6
                ))
            }
        }
        return seed
    }

    // MARK: - The simulated learner

    /// Reviews an item as the learner did: late, sometimes wrong, until `limit`.
    struct Learner: Sendable {
        var rng: SeededGenerator
        var accuracy = 0.9
        var latenessHours: ClosedRange<Double> = 0...6
        private(set) var logs: [Log] = []

        init(seed: UInt64) {
            rng = SeededGenerator(seed: seed)
        }

        mutating func advance(_ start: ItemState, until limit: Date) -> ItemState {
            var state = start
            while state.isInReview, let due = state.nextReviewAt {
                let answeredAt = due.addingTimeInterval(Double.random(in: latenessHours, using: &rng) * TestProfileSeeder.hour)
                guard answeredAt <= limit else { break }
                var incorrect = 0
                if Double.random(in: 0..<1, using: &rng) >= accuracy {
                    incorrect = Double.random(in: 0..<1, using: &rng) < 0.3 ? 2 : 1
                }
                let before = state.stage
                state = SRSEngine.applyReview(to: state, incorrectAnswers: incorrect, at: answeredAt)
                logs.append(Log(
                    itemID: state.itemID,
                    entry: ProgressHistory.LogEntry(date: answeredAt, fromStage: before, toStage: state.stage, isReview: true),
                    incorrectAnswers: incorrect
                ))
            }
            return state
        }
    }
}

extension TestProfile {
    /// The constant seed of the profile's simulation.
    var seed: UInt64 {
        switch self {
        case .new: 100
        case .firstWeek: 101
        case .levelUp: 102
        case .waiting: 103
        case .steady: 104
        case .overloaded: 105
        case .comeback: 106
        case .level50: 107
        case .skipped: 108
        case .finished: 109
        }
    }
}
#endif
