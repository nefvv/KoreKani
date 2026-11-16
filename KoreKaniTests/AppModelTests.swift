import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// T5.3 and design §10 "App": the composition root on an in-memory store with a fixed clock.
@MainActor
struct AppModelTests {
    private let date = Fixture.date

    /// A started model over fixture content. `setup` runs on the store before `start()`.
    private func makeModel(
        _ content: Content,
        clock: FixedClock? = nil,
        reminders: InMemoryReminderScheduler = InMemoryReminderScheduler(),
        defaults: UserDefaults = Fixture.defaults(),
        setup: (ProgressStore) -> Void = { _ in }
    ) -> AppModel {
        AppModel.preview(content: content, clock: clock ?? FixedClock(date), defaults: defaults, reminders: reminders) { store, _, _ in
            setup(store)
        }
    }

    // MARK: - First launch

    @Test func firstLaunchHasTwentyLessonReadyItems() {
        let model = AppModel.preview(defaults: Fixture.defaults())
        #expect(model.lessonReadyCount == 20)
        #expect(model.homeAction == .lessons(count: 20))
        #expect(model.currentLevel == 1)
        #expect(model.currentLevelProgress?.knownCount == 0)
        #expect(model.currentLevelProgress?.threshold == 18)
        #expect(model.dueCount == 0)
        #expect(model.pendingLevelUp == nil)
        #expect(model.lessonBatch().count == 5)
    }

    @Test func previewPresetsBuild() {
        #expect(AppModel.firstLaunch.homeAction == .lessons(count: 20))
        if case .reviews = AppModel.reviewsAndLessons.homeAction {} else { Issue.record("expected reviews") }
        #expect(AppModel.reviewsAndLessons.showsSecondaryLessons)
        if case .lessons = AppModel.onlyLessons.homeAction {} else { Issue.record("expected lessons") }
        if case .waiting = AppModel.nothingDue.homeAction {} else { Issue.record("expected waiting") }
        #expect(AppModel.everythingLearned.homeAction == .allLearned)
        let overload = AppModel.overload
        #expect(overload.showsOverloadHint == (overload.content.allItems.count > 50))
    }

    // MARK: - Home action (R2.1)

    @Test func homeActionReviewsWithSecondaryLessons() {
        let content = Fixture.content(itemsPerLevel: [5])
        let model = makeModel(content) { store in
            store.overwrite([ItemState(itemID: Fixture.itemID(level: 1, index: 0), stage: 2, nextReviewAt: Fixture.date)], at: Fixture.date)
        }
        #expect(model.homeAction == .reviews(count: 1))
        #expect(model.showsSecondaryLessons)
        #expect(model.lessonReadyCount == 4)
    }

    @Test func homeActionLessons() {
        let model = makeModel(Fixture.content(itemsPerLevel: [5]))
        #expect(model.homeAction == .lessons(count: 5))
        #expect(!model.showsSecondaryLessons)
    }

    @Test func homeActionWaitingShowsEarliestReview() {
        let content = Fixture.content(itemsPerLevel: [3])
        let model = makeModel(content) { store in
            var states = Fixture.states(content, level: 1, stage: 2, nextReview: Fixture.date.addingTimeInterval(5 * 3600))
            states[1].nextReviewAt = Fixture.date.addingTimeInterval(2 * 3600)
            store.overwrite(states, at: Fixture.date)
        }
        #expect(model.homeAction == .waiting(nextReview: date.addingTimeInterval(2 * 3600)))
        #expect(model.forecast.buckets.reduce(0) { $0 + $1.count } == 3)
    }

    @Test func homeActionAllLearned() {
        let content = Fixture.content(itemsPerLevel: [3])
        let model = makeModel(content) { store in
            store.overwrite(Fixture.states(content, level: 1, stage: 9, nextReview: nil), at: Fixture.date)
        }
        #expect(model.homeAction == .allLearned)
        #expect(model.stageGroupCounts[.harvested] == 3)
        #expect(model.pendingCompletion == 1)
        model.markCompletionShown(level: 1)
        #expect(model.pendingCompletion == nil)
    }

    @Test func overloadHintAboveFiftyEarlyItems() {
        let content = Fixture.content(itemsPerLevel: [20, 20, 20])
        let future = Fixture.date.addingTimeInterval(86_400)
        let fifty = makeModel(content) { store in
            store.unlock(level: 2, at: Fixture.date)
            store.unlock(level: 3, at: Fixture.date)
            var states = (1...3).flatMap { Fixture.states(content, level: $0, stage: 4, nextReview: future) }
            for index in 50..<states.count { states[index].stage = 0; states[index].nextReviewAt = nil }
            store.overwrite(states, at: Fixture.date)
        }
        #expect(!fifty.showsOverloadHint)

        let fiftyOne = makeModel(content) { store in
            store.unlock(level: 2, at: Fixture.date)
            store.unlock(level: 3, at: Fixture.date)
            var states = (1...3).flatMap { Fixture.states(content, level: $0, stage: 1, nextReview: future) }
            for index in 51..<states.count { states[index].stage = 0; states[index].nextReviewAt = nil }
            store.overwrite(states, at: Fixture.date)
        }
        #expect(fiftyOne.showsOverloadHint)
    }

    // MARK: - Lessons and reviews

    @Test func passedLessonIsDueFourHoursAfterTheFullHour() throws {
        let clock = FixedClock(date)
        let reminders = InMemoryReminderScheduler()
        let model = makeModel(Fixture.content(itemsPerLevel: [5]), clock: clock, reminders: reminders)
        let batch = model.lessonBatch()
        #expect(batch.map(\.id) == (0..<5).map { Fixture.itemID(level: 1, index: $0) })
        var quiz = model.makeLessonQuiz(items: batch)
        let question = try #require(quiz.current)
        let lessonSubmission = quiz.submit(.choice(itemID: question.itemID))
        let submission = try #require(lessonSubmission)
        let passed = try #require(submission.passedItemID)
        let rescheduled = reminders.rescheduleCount

        model.passLesson(itemID: passed)

        #expect(model.state(for: passed)?.stage == 1)
        #expect(model.state(for: passed)?.nextReviewAt == Fixture.fourHoursAfterFullHour)
        #expect(model.lessonReadyCount == 4)
        #expect(reminders.rescheduleCount == rescheduled + 1)
        clock.date = Fixture.fourHoursAfterFullHour.addingTimeInterval(-1)
        model.refresh()
        #expect(model.dueCount == 0)
        clock.date = Fixture.fourHoursAfterFullHour
        model.refresh()
        #expect(model.dueCount == 1)
    }

    @Test func savedReviewResultIsCounted() {
        let content = Fixture.content(itemsPerLevel: [5])
        let id = Fixture.itemID(level: 1, index: 0)
        let reminders = InMemoryReminderScheduler()
        let model = makeModel(content, reminders: reminders) { store in
            store.overwrite([ItemState(itemID: id, stage: 1, nextReviewAt: Fixture.date)], at: Fixture.date)
        }
        #expect(model.dueCount == 1)
        let rescheduled = reminders.rescheduleCount

        model.save(ItemResult(itemID: id, stageBefore: 1, incorrectAnswers: 0))

        #expect(model.state(for: id)?.stage == 2)
        #expect(model.state(for: id)?.correctResults == 1)
        #expect(model.dueCount == 0)
        #expect(reminders.rescheduleCount == rescheduled + 1)
    }

    @Test func levelUpFlagsAfterSavedResults() {
        let content = Fixture.content(itemsPerLevel: [10, 4])
        let model = makeModel(content) { store in
            store.overwrite(Fixture.states(content, level: 1, stage: 4, nextReview: Fixture.date), at: Fixture.date)
        }
        for index in 0..<8 {
            model.save(ItemResult(itemID: Fixture.itemID(level: 1, index: index), stageBefore: 4, incorrectAnswers: 0))
        }
        #expect(model.unlockedLevels == [1])
        #expect(model.currentLevelProgress?.knownCount == 8)

        model.save(ItemResult(itemID: Fixture.itemID(level: 1, index: 8), stageBefore: 4, incorrectAnswers: 0))

        #expect(model.unlockedLevels == [1, 2])
        #expect(model.currentLevel == 2)
        #expect(model.pendingLevelUp == 2)
        #expect(model.lessonReadyCount == 4)
        model.markLevelUpShown(level: 2)
        #expect(model.pendingLevelUp == nil)
        #expect(model.pendingCompletion == nil)
    }

    @Test func fullReviewSessionRunsToTheEnd() throws {
        let content = Fixture.content(itemsPerLevel: [12])
        let model = makeModel(content) { store in
            let states = content.levels[0].items.enumerated().map { index, item in
                ItemState(itemID: item.id, stage: 1 + index % 8, nextReviewAt: Fixture.date.addingTimeInterval(-60))
            }
            store.overwrite(states, at: Fixture.date)
        }
        #expect(model.dueCount == 12)
        let stagesBefore = Dictionary(uniqueKeysWithValues: model.states.map { ($0.itemID, $0.stage) })
        var session = model.makeReviewSession()
        #expect(session.totalItems == 12)

        var saved = 0
        var steps = 0
        while session.phase != .finished, steps < 1000 {
            steps += 1
            let question = try #require(session.current)
            let reviewSubmission = session.submit(Fixture.correctAnswer(to: question))
            let submission = try #require(reviewSubmission)
            #expect(submission.outcome.isCorrect)
            if let result = submission.completed {
                model.save(result)
                saved += 1
            }
            session.advance()
        }

        #expect(session.phase == .finished)
        #expect(saved == 12)
        #expect(model.dueCount == 0)
        for state in model.states {
            #expect(state.stage == (stagesBefore[state.itemID] ?? 0) + 1)
            #expect(state.correctResults == 1)
        }
    }

    @Test func reviewSessionUsesTilesWithoutKoreanKeyboard() throws {
        let content = Fixture.content(itemsPerLevel: [5])
        let model = AppModel.preview(
            content: content,
            clock: FixedClock(date),
            defaults: Fixture.defaults(),
            keyboard: FixedKeyboardDetector(isKoreanKeyboardActive: false)
        ) { store, content, now in
            store.overwrite(Fixture.states(content, level: 1, stage: 6, nextReview: now), at: now)
        }
        #expect(!model.koreanKeyboardAvailable)
        var session = model.makeReviewSession()
        var modes: Set<AnswerMode> = []
        while let question = session.current {
            modes.insert(question.mode)
            session.submit(Fixture.correctAnswer(to: question))
            session.advance()
        }
        #expect(modes == [.typingGerman, .syllableTiles])
    }

    // MARK: - Word browser (R7)

    @Test func wordBrowserListsUnlockedAndLockedLevels() {
        let model = makeModel(Fixture.content(itemsPerLevel: [3, 4]))
        let levels = model.wordBrowserLevels
        #expect(levels.map(\.level) == [1, 2])
        #expect(levels[0].isUnlocked && levels[0].items.count == 3)
        #expect(!levels[1].isUnlocked && levels[1].itemCount == 4 && levels[1].items.isEmpty)
        #expect(model.state(for: Fixture.itemID(level: 2, index: 0)) == nil)
        #expect(model.item(for: Fixture.itemID(level: 2, index: 0)) != nil)
    }

    @Test func relearnSynonymsAndNote() {
        let content = Fixture.content(itemsPerLevel: [3])
        let id = Fixture.itemID(level: 1, index: 0)
        let model = makeModel(content) { store in
            store.overwrite([ItemState(itemID: id, stage: 9, burnedAt: Fixture.date)], at: Fixture.date)
        }
        #expect(!model.relearn(itemID: Fixture.itemID(level: 1, index: 1)))
        #expect(model.relearn(itemID: id))
        #expect(model.state(for: id)?.stage == 1)
        #expect(model.state(for: id)?.nextReviewAt == Fixture.fourHoursAfterFullHour)

        model.updateSynonyms(itemID: id, ["Synonym"])
        model.updateNote(itemID: id, "Notiz")
        #expect(model.state(for: id)?.userSynonyms == ["Synonym"])
        #expect(model.state(for: id)?.userNote == "Notiz")
    }

    // MARK: - Settings and reminders

    @Test func resetKeepsSettingsAndReturnsToFirstLaunch() {
        let content = Fixture.content(itemsPerLevel: [3, 2])
        let defaults = Fixture.defaults()
        let model = makeModel(content, defaults: defaults) { store in
            store.unlock(level: 2, at: Fixture.date)
            store.overwrite(Fixture.states(content, level: 1, stage: 3, nextReview: Fixture.date), at: Fixture.date)
        }
        model.settings.onboardingDone = true
        model.settings.lessonBatchSize = 3

        model.resetProgress()

        #expect(model.unlockedLevels == [1])
        #expect(model.homeAction == .lessons(count: 3))
        #expect(model.settings.onboardingDone)
        #expect(model.settings.lessonBatchSize == 3)
    }

    @Test func remindersAreRescheduled() {
        let reminders = InMemoryReminderScheduler()
        let content = Fixture.content(itemsPerLevel: [3])
        let model = makeModel(content, reminders: reminders) { store in
            store.overwrite([ItemState(itemID: Fixture.itemID(level: 1, index: 0), stage: 2, nextReviewAt: Fixture.date)], at: Fixture.date)
        }
        #expect(reminders.rescheduleCount == 1)
        #expect(reminders.pending.isEmpty)

        model.settings.remindersEnabled = true
        model.remindersSettingsChanged()
        #expect(reminders.rescheduleCount == 2)
        #expect(!reminders.pending.isEmpty && reminders.pending.count <= 7)
        #expect(reminders.pending.allSatisfy { $0.dueCount == 1 })

        model.appDidEnterBackground()
        #expect(reminders.rescheduleCount == 3)
        model.resetProgress()
        #expect(reminders.rescheduleCount == 4)
        #expect(reminders.pending.isEmpty)
    }

    // MARK: - DEBUG tools (R12.1)

    @Test func timeTravelMakesPassedLessonDue() {
        let defaults = Fixture.defaults()
        let model = makeModel(Fixture.content(itemsPerLevel: [3]), defaults: defaults)
        let id = Fixture.itemID(level: 1, index: 0)
        model.passLesson(itemID: id)
        #expect(model.dueCount == 0)

        model.timeTravel(by: 4 * 3600)

        #expect(model.clockOffset == 4 * 3600)
        #expect(model.now == date.addingTimeInterval(4 * 3600))
        #expect(model.dueCount == 1)
        #expect(defaults.double(forKey: "debug.clockOffset") == 4 * 3600)

        let relaunched = AppModel.preview(content: Fixture.content(itemsPerLevel: [3]), clock: FixedClock(date), defaults: defaults)
        #expect(relaunched.now == date.addingTimeInterval(4 * 3600))

        model.resetClock()
        #expect(model.clockOffset == 0)
        #expect(model.now == date)
        #expect(model.dueCount == 0)
    }

    @Test func makeAllDueAndUnlockNextLevel() {
        let content = Fixture.content(itemsPerLevel: [3, 2])
        let model = makeModel(content) { store in
            store.overwrite(Fixture.states(content, level: 1, stage: 5, nextReview: Fixture.date.addingTimeInterval(86_400)), at: Fixture.date)
        }
        // 3 of 3 known: level 2 is already open through the launch reconciliation.
        #expect(model.unlockedLevels == [1, 2])
        #expect(model.dueCount == 0)
        model.makeAllDue()
        #expect(model.dueCount == 3)

        let fresh = makeModel(Fixture.content(itemsPerLevel: [3, 2]))
        fresh.unlockNextLevel()
        #expect(fresh.unlockedLevels == [1, 2])
        #expect(fresh.pendingLevelUp == 2)
    }
}
