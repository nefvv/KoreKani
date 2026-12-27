import Foundation
import KoreanCore
import Testing
@testable import KoreKani

/// The AppModel API the feature screens use besides progress: reminders and permission (R1.5,
/// R9.4), the reminder time, the R10.2 keyboard hint, versions (R8.1), and lesson-card data.
@MainActor
struct AppModelServicesTests {
    private func model(
        reminders: InMemoryReminderScheduler = InMemoryReminderScheduler(),
        keyboard: Bool = true,
        stage: Int? = nil
    ) -> AppModel {
        let content = Fixture.content(itemsPerLevel: [3, 2])
        return AppModel.preview(
            content: content,
            clock: FixedClock(Fixture.date),
            defaults: Fixture.defaults(),
            keyboard: FixedKeyboardDetector(isKoreanKeyboardActive: keyboard),
            reminders: reminders
        ) { store, content, now in
            if let stage {
                store.overwrite(Fixture.states(content, level: 1, stage: stage, nextReview: now), at: now)
            }
        }
    }

    // MARK: - Reminders

    @Test func switchingRemindersOnAsksOnceAndSchedules() async {
        let reminders = InMemoryReminderScheduler(status: .notDetermined)
        let model = model(reminders: reminders, stage: 2)

        await model.setRemindersEnabled(true)

        #expect(reminders.requestCount == 1)
        #expect(model.settings.remindersEnabled)
        #expect(model.reminderAuthorization == .authorized)
        #expect(!model.showsReminderPermissionHint)
        #expect(!reminders.pending.isEmpty)

        await model.setRemindersEnabled(false)
        #expect(reminders.requestCount == 1)
        #expect(!model.settings.remindersEnabled)
        #expect(reminders.pending.isEmpty)
    }

    @Test func decliningTheRequestTurnsTheToggleBackOff() async {
        let reminders = InMemoryReminderScheduler(status: .notDetermined, grantsRequest: false)
        let model = model(reminders: reminders, stage: 2)

        await model.setRemindersEnabled(true)

        #expect(!model.settings.remindersEnabled)
        #expect(model.reminderAuthorization == .denied)
        #expect(!model.showsReminderPermissionHint)
        #expect(reminders.pending.isEmpty)
    }

    @Test func deniedEarlierKeepsTheChoiceAndShowsTheHint() async {
        let reminders = InMemoryReminderScheduler(status: .denied)
        let model = model(reminders: reminders)

        await model.setRemindersEnabled(true)

        #expect(reminders.requestCount == 0)
        #expect(model.settings.remindersEnabled)
        #expect(model.showsReminderPermissionHint)

        reminders.status = .authorized
        await model.refreshReminderAuthorization()
        #expect(!model.showsReminderPermissionHint)
    }

    @Test func reminderTimeRoundTripsAndReschedules() {
        let reminders = InMemoryReminderScheduler()
        let model = model(reminders: reminders)
        let count = reminders.rescheduleCount

        let parts = model.calendar.dateComponents([.hour, .minute], from: model.reminderTime)
        #expect(parts.hour == 18 && parts.minute == 0)

        let seven = model.calendar.date(bySettingHour: 7, minute: 30, second: 0, of: model.now)!
        model.reminderTime = seven

        #expect(model.settings.reminderMinutes == 7 * 60 + 30)
        #expect(reminders.rescheduleCount == count + 1)
        let after = model.calendar.dateComponents([.hour, .minute], from: model.reminderTime)
        #expect(after.hour == 7 && after.minute == 30)
    }

    // MARK: - Keyboard hint (R10.2)

    @Test func keyboardHintOnlyWhenTilesReplaceTyping() throws {
        let noKeyboard = model(keyboard: false, stage: 6)
        var session = noKeyboard.makeReviewSession()
        var recall: Question?
        var meaning: Question?
        while let question = session.current, recall == nil || meaning == nil {
            if question.facet == .recall { recall = question } else { meaning = question }
            session.submit(Fixture.correctAnswer(to: question))
            session.advance()
        }
        let tilesQuestion = try #require(recall)
        #expect(tilesQuestion.mode == .syllableTiles)
        #expect(noKeyboard.showsKeyboardHint(for: tilesQuestion))
        #expect(!noKeyboard.showsKeyboardHint(for: try #require(meaning)))

        noKeyboard.markKeyboardHintShown()
        #expect(!noKeyboard.showsKeyboardHint(for: tilesQuestion))

        // Tiles chosen in the settings: no hint.
        let preferTiles = model(keyboard: false, stage: 6)
        preferTiles.settings.koreanInput = .tiles
        #expect(!preferTiles.showsKeyboardHint(for: tilesQuestion))

        // Stage 3 and 4 always use tiles for Recall: no hint.
        let stageThree = model(keyboard: false, stage: 3)
        #expect(!stageThree.showsKeyboardHint(for: tilesQuestion))
    }

    /// "Immer Tastatur" would type Recall from stage 3 on, so the hint appears there too.
    @Test(arguments: [3, 4, 6])
    func keyboardHintWithAlwaysKeyboard(stage: Int) throws {
        let model = model(keyboard: false, stage: stage)
        model.settings.koreanInput = .keyboard
        var session = model.makeReviewSession()
        while let question = session.current, question.facet != .recall {
            session.submit(Fixture.correctAnswer(to: question))
            session.advance()
        }
        let recall = try #require(session.current)
        #expect(recall.mode == .syllableTiles)
        #expect(model.showsKeyboardHint(for: recall))
        model.markKeyboardHintShown()
        #expect(!model.showsKeyboardHint(for: recall))
    }

    // MARK: - About, browser, lesson card

    @Test func versionStrings() {
        #expect(AppModel.version(fromInfo: ["CFBundleShortVersionString": "0.1.0", "CFBundleVersion": "7"]) == "0.1.0 (7)")
        #expect(AppModel.version(fromInfo: ["CFBundleShortVersionString": "0.1.0"]) == "0.1.0")
        #expect(model().contentVersion == "0.0.1")
    }

    @Test func wordBrowserLevelsCarryTheTitle() {
        #expect(model().wordBrowserLevels.map(\.title) == ["Level 1", "Level 2"])
    }

    @Test func otherMeaningsLeaveOutThePrimaryAndDuplicates() {
        let item = ContentItem(
            id: "x",
            korean: "안녕하세요",
            wordClass: .expression,
            meanings: ["de": LocalizedMeaning(primary: "Hallo", accepted: ["Hallo", "Guten Tag", "Guten Tag", "Guten Abend"])],
            examples: [
                Example(ko: "a", translation: ["de": "a"]),
                Example(ko: "b", translation: ["de": "b"]),
                Example(ko: "c", translation: ["de": "c"]),
            ]
        )
        #expect(item.otherMeanings(for: "de") == ["Guten Tag", "Guten Abend"])
        #expect(item.shownExamples.map(\.ko) == ["a", "b"])
    }

    /// "Immer schreiben" (R10.6): reviews type from stage 1; an explicit choice of tiles still wins.
    @Test(arguments: [1, 3, 4, 6])
    func alwaysWriteTypesReviews(stage: Int) {
        let writing = model(keyboard: true, stage: stage)
        #expect(!writing.settings.alwaysWrite)
        writing.settings.alwaysWrite = true
        #expect(modes(of: writing).allSatisfy { $0.isTyping })

        writing.settings.koreanInput = .tiles
        #expect(!writing.prefersTypingKorean)
        #expect(modes(of: writing).isDisjoint(with: [.multipleChoice, .typingKorean]))
    }

    private func modes(of model: AppModel) -> Set<AnswerMode> {
        var session = model.makeReviewSession()
        var modes: Set<AnswerMode> = []
        while let question = session.current {
            modes.insert(question.mode)
            session.submit(Fixture.correctAnswer(to: question))
            session.advance()
        }
        return modes
    }
}
