import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// The DEBUG test profiles: every profile builds, starts and shows what its summary promises.
@MainActor
@Suite("TestProfileTests")
struct TestProfileTests {
    private func model(_ profile: TestProfile, now: Date = AppModel.previewDate) throws -> AppModel {
        let model = try TestProfileLaunch.makeModel(
            profile,
            clock: FixedClock(now),
            defaults: Fixture.defaults(),
            keyboard: FixedKeyboardDetector(isKoreanKeyboardActive: true),
            randomSource: SeededGenerator(seed: 1)
        )
        model.start()
        return model
    }

    private func stage9(_ model: AppModel) -> Int { model.states.filter { $0.stage == 9 }.count }

    private func lessons(_ model: AppModel) -> Int { model.lessonReadyCount }

    @Test func newProfileIsAFreshInstall() throws {
        let model = try model(.new)
        #expect(!model.settings.onboardingDone)
        #expect(model.currentLevel == 1)
        #expect(model.dueCount == 0)
        #expect(model.pendingLevelUp == nil)
    }

    @Test func firstWeek() throws {
        let model = try model(.firstWeek)
        #expect(model.currentLevel == 1)
        #expect(model.dueCount >= 1)
        #expect(lessons(model) >= 1)
        #expect(model.showsSecondaryLessons)
        #expect(model.pendingLevelUp == nil)
        #expect(!model.settings.keyboardHintShown)
    }

    @Test func levelUpAnsweringTwoUnlocksLevelFour() throws {
        let model = try model(.levelUp)
        #expect(model.currentLevel == 3)
        #expect(model.dueCount == 5)
        #expect(model.pendingLevelUp == nil)
        let due = model.states.filter { $0.isDue(at: model.now) }
        for state in due.prefix(2) {
            model.save(ItemResult(itemID: state.itemID, stageBefore: state.stage, incorrectAnswers: 0))
        }
        #expect(model.currentLevel == 4)
        #expect(model.pendingLevelUp == 4)
    }

    @Test func waiting() throws {
        let model = try model(.waiting)
        #expect(model.dueCount == 0)
        #expect(lessons(model) == 0)
        #expect(model.showsPractice)
        #expect(model.pendingLevelUp == nil)
        guard case .waiting = model.homeAction else {
            Issue.record("homeAction is \(model.homeAction)")
            return
        }
    }

    @Test func steady() throws {
        let model = try model(.steady)
        #expect(model.currentLevel == 12)
        #expect((10...150).contains(model.dueCount))
        #expect(lessons(model) > 0)
        #expect(model.settings.remindersEnabled)
        #expect(model.pendingLevelUp == nil)
    }

    @Test func overloaded() throws {
        let model = try model(.overloaded)
        #expect(model.showsOverloadHint)
        #expect(model.dueCount > 20)
        #expect(model.currentLevel == 6)
        #expect(model.pendingLevelUp == nil)
    }

    @Test func comeback() throws {
        let model = try model(.comeback)
        #expect(model.currentLevel == 18)
        #expect(model.dueCount > 300)
        #expect(model.pendingLevelUp == nil)
    }

    @Test func level50() throws {
        let model = try model(.level50)
        #expect(model.currentLevel == 50)
        #expect(stage9(model) > 500)
        #expect((20...300).contains(model.dueCount))
        #expect(model.pendingLevelUp == nil)
    }

    @Test func skipped() throws {
        let model = try model(.skipped)
        #expect(model.currentLevel == 17)
        let early = model.states.filter { (model.content.levelNumber(ofItem: $0.itemID) ?? 99) <= 15 }
        let relearning = early.filter { (1...4).contains($0.stage) }
        #expect(relearning.count >= 3)
        #expect(early.filter { $0.stage != 9 }.count == relearning.count)
        #expect(model.pendingLevelUp == nil)
    }

    @Test func finished() throws {
        let model = try model(.finished)
        let last = try #require(model.content.lastLevelNumber)
        #expect(model.currentLevel == last)
        #expect(model.pendingCompletion == last)
        #expect(model.pendingLevelUp == nil)
        #expect(model.dueCount == 0)
        #expect(model.showsPractice)
    }

    @Test func sameNowGivesIdenticalStates() throws {
        let content = try ContentLoader.loadBundled()
        for profile in [TestProfile.steady, .skipped, .finished] {
            let first = TestProfileSeeder.states(for: profile, content: content, now: AppModel.previewDate)
            let second = TestProfileSeeder.states(for: profile, content: content, now: AppModel.previewDate)
            #expect(first.states == second.states)
        }
    }

    /// The real launch time is any time of day: the ranges must hold for other `now` values too.
    @Test func expectationsHoldAtOtherTimesOfDay() throws {
        for hours in [5.0, 11, 17, 23.5, 52] {
            let now = AppModel.previewDate.addingTimeInterval(hours * 3600)
            let first = try model(.firstWeek, now: now)
            #expect(first.dueCount >= 1 && lessons(first) >= 1, "firstWeek +\(hours) h")
            let levelUp = try model(.levelUp, now: now)
            #expect(levelUp.dueCount == 5 && levelUp.pendingLevelUp == nil, "levelUp +\(hours) h")
            let waiting = try model(.waiting, now: now)
            #expect(waiting.dueCount == 0 && lessons(waiting) == 0 && waiting.showsPractice && waiting.pendingLevelUp == nil, "waiting +\(hours) h")
            let steady = try model(.steady, now: now)
            #expect((10...150).contains(steady.dueCount) && lessons(steady) > 0, "steady +\(hours) h")
            let overloaded = try model(.overloaded, now: now)
            #expect(overloaded.showsOverloadHint && overloaded.dueCount > 20 && overloaded.pendingLevelUp == nil, "overloaded +\(hours) h")
            let comeback = try model(.comeback, now: now)
            #expect(comeback.dueCount > 300 && comeback.pendingLevelUp == nil, "comeback +\(hours) h")
            let level50 = try model(.level50, now: now)
            #expect((20...300).contains(level50.dueCount) && stage9(level50) > 500 && level50.pendingLevelUp == nil, "level50 +\(hours) h")
            let skipped = try model(.skipped, now: now)
            #expect(skipped.currentLevel == 17 && skipped.pendingLevelUp == nil, "skipped +\(hours) h")
        }
    }

    @Test func profileArgumentParsing() {
        let stored = TestProfile.steady.rawValue
        #expect(TestProfileLaunch.profile(arguments: ["app"], stored: nil, uiTestActive: false) == nil)
        #expect(TestProfileLaunch.profile(arguments: ["app"], stored: stored, uiTestActive: false) == .steady)
        #expect(TestProfileLaunch.profile(arguments: ["app", "-profile", "level50"], stored: stored, uiTestActive: false) == .level50)
        #expect(TestProfileLaunch.profile(arguments: ["app", "-uitest-reset"], stored: stored, uiTestActive: true) == nil)
        #expect(TestProfileLaunch.profile(arguments: ["app", "-uitest-reset", "-profile", "new"], stored: stored, uiTestActive: true) == .new)
        #expect(TestProfileLaunch.profile(arguments: ["app", "-profile"], stored: nil, uiTestActive: false) == nil)
    }

    /// The launch reconciliation must not grow with the unlocked levels: when it re-read every item
    /// row per level, `start()` took 6.9 s at level 100 (0.5 s after the fix). Bound with headroom
    /// for a busy machine.
    @Test func launchAtLevel100StaysFast() throws {
        let model = try TestProfileLaunch.makeModel(
            .finished, clock: FixedClock(AppModel.previewDate), defaults: Fixture.defaults(),
            keyboard: FixedKeyboardDetector(isKoreanKeyboardActive: true), randomSource: SeededGenerator(seed: 1)
        )
        let started = Date()
        model.start()
        #expect(Date().timeIntervalSince(started) < 2.5)
        #expect(model.currentLevel == 100)
    }

    /// One line per profile for the report: level, due, lessons, stage groups, seconds to seed and
    /// for `start()` (the launch reconciliation every real launch runs too).
    @Test func summary() throws {
        for profile in TestProfile.allCases {
            let started = Date()
            let model = try TestProfileLaunch.makeModel(
                profile, clock: FixedClock(AppModel.previewDate), defaults: Fixture.defaults(),
                keyboard: FixedKeyboardDetector(isKoreanKeyboardActive: true), randomSource: SeededGenerator(seed: 1)
            )
            let seeded = Date()
            model.start()
            let seed = seeded.timeIntervalSince(started)
            let start = Date().timeIntervalSince(seeded)
            let groups = StageGroup.allCases.map { "\($0):\(model.stageGroupCounts[$0] ?? 0)" }.joined(separator: " ")
            print("PROFILE \(profile.rawValue) level=\(model.currentLevel ?? 0) due=\(model.dueCount) lessons=\(lessons(model)) \(groups) seed=\(String(format: "%.2f", seed))s start=\(String(format: "%.2f", start))s")
        }
    }
}
