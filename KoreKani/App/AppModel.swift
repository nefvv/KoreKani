import Foundation
import KoreanCore
import Observation

/// The composition root (design §1). Owns the content, the progress store, the clock, the
/// settings and the platform services, and exposes what the screens need.
///
/// Views read an observed snapshot (`states`, `now`, the level flags). `refresh()` re-reads it;
/// every mutation here calls it, and the root view calls it on scene activation and once a
/// minute. All time comes from the injected clock (R12.2), all randomness from the injected
/// generator, which seeds each lesson quiz and review session.
@Observable @MainActor final class AppModel {
    let content: Content
    let settings: AppSettings
    @ObservationIgnored let reminders: any ReminderScheduling
    @ObservationIgnored let keyboard: any KeyboardDetecting
    /// The emergency password of the Lern-Sperre (R21, design §15).
    @ObservationIgnored let lockPasswords: any LockPasswordStore
    @ObservationIgnored private let store: any ProgressStoring
    /// The injected clock plus the DEBUG time-travel offset (always 0 in release builds).
    @ObservationIgnored private let clock: OffsetClock
    @ObservationIgnored private var randomSource: any RandomNumberGenerator
    /// For the reminder time (minutes after midnight in the learner's time zone).
    @ObservationIgnored let calendar: Calendar

    /// One state per item of an unlocked level, in content order (`ProgressStoring.allStates`).
    private(set) var states: [ItemState] = []
    /// The clock's time at the last `refresh()`.
    private(set) var now: Date
    /// Unlocked levels that exist in the content, ascending.
    private(set) var unlockedLevels: [Int] = []
    /// The level whose level-up sheet is waiting to be shown on Home (design §3 "Sheets").
    private(set) var pendingLevelUp: Int?
    /// The last level, when "Alle Level freigeschaltet" is waiting to be shown (R3.5).
    private(set) var pendingCompletion: Int?
    /// Notification permission as last read (R9.4). Refreshed on every scene activation and
    /// after `setRemindersEnabled(_:)`.
    private(set) var reminderAuthorization = ReminderAuthorizationStatus.notDetermined
    /// The start of every day with a review, a lesson or a finished practice (R23.1). Read by
    /// `start()` and after a reset, then only extended: `refresh()` runs far too often to re-read it.
    private(set) var activeDays: Set<Date> = []
    /// The Lern-Sperre as last evaluated (R21); `refresh()` keeps it current, also for the Shortcuts action.
    private(set) var lockGate = LockGate.off

    init(
        content: Content,
        store: any ProgressStoring,
        clock baseClock: any Clock,
        settings: AppSettings,
        reminders: any ReminderScheduling,
        keyboard: any KeyboardDetecting,
        randomSource: any RandomNumberGenerator,
        calendar: Calendar = .current,
        lockPasswords: any LockPasswordStore = InMemoryLockPasswordStore()
    ) {
        self.content = content
        self.store = store
        self.settings = settings
        self.reminders = reminders
        self.keyboard = keyboard
        self.randomSource = randomSource
        self.calendar = calendar
        self.lockPasswords = lockPasswords
        #if DEBUG
        clock = OffsetClock(base: baseClock, offset: settings.debugClockOffset)
        #else
        clock = OffsetClock(base: baseClock, offset: 0)
        #endif
        now = clock.now()
    }

    /// The app as it runs: bundled content, the persistent store, the system clock.
    /// DEBUG: `-uitest-reset` swaps in an empty in-memory store and wiped settings (`UITestLaunch`).
    static func live() throws -> AppModel {
        let content = try ContentLoader.loadBundled()
        #if DEBUG
        let inMemory = UITestLaunch.isActive
        let defaults = inMemory ? UITestLaunch.freshDefaults() : .standard
        let lockPasswordStore: any LockPasswordStore = inMemory ? InMemoryLockPasswordStore() : KeychainLockPasswordStore()
        #else
        let inMemory = false
        let defaults = UserDefaults.standard
        let lockPasswordStore: any LockPasswordStore = KeychainLockPasswordStore()
        #endif
        let store = ProgressStore(container: try ProgressStore.makeContainer(inMemory: inMemory), content: content)
        let settings = AppSettings(defaults: defaults)
        SystemPronouncer.shared.preference = { settings.voice }
        return AppModel(
            content: content,
            store: store,
            clock: SystemClock(),
            settings: settings,
            reminders: NotificationScheduler(),
            keyboard: KeyboardDetector(),
            randomSource: SystemRandomNumberGenerator(),
            // UI tests must not touch the Keychain.
            lockPasswords: lockPasswordStore
        )
    }

    /// Call once before the first screen: launch reconciliation (R3.2, R3.7), snapshot, reminders.
    func start() {
        store.reconcile(at: clock.now())
        loadActiveDays()
        progressChanged()
    }

    /// Re-reads the states, the level flags and the time.
    func refresh() {
        now = clock.now()
        states = store.allStates()
        unlockedLevels = store.unlockedLevels()
        pendingLevelUp = store.pendingLevelUp()
        pendingCompletion = store.pendingCompletion()
        lockGate = evaluateLock()
    }

    /// R21.2, R21.3: the day's counts are two count queries, and only while the lock is on and
    /// the goal is not met yet. A met goal is remembered for its day (sticky goal, design §15).
    private func evaluateLock() -> LockGate {
        let gate = LockGate.evaluate(
            enabled: settings.lockEnabled,
            startMinutes: settings.lockStartMinutes,
            emergencyUntil: settings.lockEmergencyUntil,
            goalMetDayStart: settings.lockGoalMetDayStart,
            now: now,
            calendar: calendar,
            isOnVacation: isOnVacation,
            dueCount: dueCount,
            lessonReadyCount: lessonReadyCount,
            lessonBatchSize: settings.lessonBatchSize,
            counts: { store.learningDayCounts(since: $0) }
        )
        if gate.goalMet, !(settings.lockGoalMetDayStart.map { LockGate.isSameDayStart($0, gate.dayStart) } ?? false) {
            settings.lockGoalMetDayStart = gate.dayStart
        }
        return gate
    }

    // MARK: - Home (R2)

    /// Items due now (R5.1).
    var dueCount: Int { isOnVacation ? 0 : states.filter { $0.isDue(at: now) }.count }

    /// Items at stage 0.
    var lessonReadyCount: Int { states.filter(\.isLessonReady).count }

    /// R2.1, in order: reviews, lessons, waiting for the next review, all learned.
    var homeAction: HomeAction {
        if let start = settings.vacationStart { return .vacation(since: start) }
        if dueCount > 0 { return .reviews(count: dueCount) }
        if lessonReadyCount > 0 { return .lessons(count: lessonReadyCount) }
        if let next = nextReviewDate { return .waiting(nextReview: next) }
        return .allLearned
    }

    /// R2.2: lessons as a secondary button next to "Wiederholen".
    var showsSecondaryLessons: Bool { !isOnVacation && dueCount > 0 && lessonReadyCount > 0 }

    /// The highest unlocked level (design §3).
    var currentLevel: Int? { unlockedLevels.last }

    /// "X von Y Wörtern gefestigt" for the current level (R2.3), Y being the unlock threshold.
    var currentLevelProgress: LevelProgressInfo? {
        currentLevel.flatMap { LevelUnlocker.progress(level: $0, states: states, content: content) }
    }

    /// The next 24 hours by hour (R2.4).
    var forecast: ReviewForecast { ReviewForecast.next24h(items: isOnVacation ? [] : states, now: now) }

    /// The earliest scheduled review, also beyond 24 h. `nil` when nothing is scheduled.
    var nextReviewDate: Date? { ReviewForecast.nextReviewDate(items: states) }

    /// Items per stage group (R2.5); every group is present.
    var stageGroupCounts: [StageGroup: Int] { StageGroup.counts(in: states) }

    /// R2.6: more than 50 items in stages 1–4. Not on vacation: the hint asks for reviews,
    /// which are paused (R17.2).
    var showsOverloadHint: Bool { !isOnVacation && states.filter { (1...4).contains($0.stage) }.count > 50 }

    /// R2.7: from this many due reviews on, the big-pile hint replaces the R2.6 hint.
    static let backlogThreshold = 100

    /// R2.7: 100 or more reviews are due. `dueCount` is 0 on vacation, so the hint hides then too.
    var showsBacklogHint: Bool { dueCount >= Self.backlogThreshold }

    /// The one gentle hint Home shows (R2.6, R2.7): the pile hint wins, never both.
    var homeHint: HomeHint? {
        if showsBacklogHint { return .backlog(dueCount) }
        if showsOverloadHint { return .overload }
        return nil
    }

    // MARK: - Levels (R3)

    /// R7.8: the Wörter list scrolls to the current level only the first time it shows after launch.
    /// Lives here, not in view state, so switching tabs never repeats it.
    @ObservationIgnored var didOpenWordList = false

    func markLevelUpShown(level: Int) {
        store.markLevelUpShown(level: level)
        refresh()
    }

    func markCompletionShown(level: Int) {
        store.markCompletionShown(level: level)
        refresh()
    }

    // MARK: - Lessons and reviews (R4, R5)

    /// The next lesson batch (R4.2): up to `lessonBatchSize` stage-0 items in content order.
    func lessonBatch() -> [ContentItem] {
        guard !isOnVacation else { return [] }
        return SessionBuilder.lessonBatch(states: states, content: content, batchSize: settings.lessonBatchSize)
    }

    /// The next new word that is not in `excluded`: it takes the place of a word the learner already knows (R4.9).
    func nextLessonItem(excluding excluded: Set<String>) -> ContentItem? {
        guard !isOnVacation else { return nil }
        return SessionBuilder.lessonBatch(states: states, content: content, batchSize: excluded.count + 1)
            .first { !excluded.contains($0.id) }
    }

    /// The quiz at the end of a lesson (R4.5).
    func makeLessonQuiz(items: [ContentItem]) -> LessonQuiz {
        LessonQuiz(
            items: items,
            context: SessionBuilder.context(states: states, content: content),
            rng: nextGenerator(),
            typed: settings.alwaysWrite,
            userSynonyms: Dictionary(uniqueKeysWithValues: items.map { ($0.id, state(for: $0.id)?.userSynonyms ?? []) })
        )
    }

    /// Saves a passed lesson quiz item right away (R4.6, R4.7).
    func passLesson(itemID: String) {
        if state(for: itemID)?.isLessonReady == true { markActiveToday() }
        store.passLesson(itemID: itemID, at: clock.now())
        progressChanged()
    }

    /// A session over every item due now (R5.2), with answer modes for the current keyboard and
    /// the Korean input setting (R10.1).
    /// `canSpeak`: the device has a Korean voice, so listening questions are possible (R25.2).
    func makeReviewSession(canSpeak: Bool = false) -> ReviewSession {
        refresh()
        let entries = SessionBuilder.reviewEntries(
            states: isOnVacation ? [] : states,
            content: content,
            now: now,
            koreanKeyboardAvailable: koreanKeyboardAvailable,
            preferTiles: settings.koreanInput == .tiles,
            preferTyping: prefersTypingKorean,
            typeMeaning: settings.alwaysWrite
        )
        return ReviewSession(
            entries: entries,
            context: SessionBuilder.context(states: states, content: content),
            rng: nextGenerator(),
            listening: settings.listening && canSpeak,
            cloze: settings.gapSentences
        )
    }

    /// Saves one determined result right away (R5.9, R11.4); may unlock a level.
    func save(_ result: ItemResult) {
        if state(for: result.itemID)?.isInReview == true { markActiveToday() }
        store.save(result: result, at: clock.now())
        progressChanged()
    }

    /// Korean is typed at every stage that asks it: "Immer Tastatur" (R10.5), or "Immer schreiben"
    /// (R10.6) unless the learner explicitly chose syllable tiles.
    var prefersTypingKorean: Bool {
        settings.koreanInput == .keyboard || (settings.alwaysWrite && settings.koreanInput != .tiles)
    }

    /// Checked when a session is built (design §9).
    var koreanKeyboardAvailable: Bool { keyboard.isKoreanKeyboardActive }

    /// R10.2: true when `question` is a Recall question shown as syllable tiles only because no
    /// Korean keyboard is active (it would be typed otherwise), and the one-time hint was not
    /// shown yet. Read it once when the question appears, keep the answer in `@State`, and call
    /// `markKeyboardHintShown()`: afterwards this returns false.
    func showsKeyboardHint(for question: Question) -> Bool {
        guard !settings.keyboardHintShown,
              settings.koreanInput != .tiles,
              question.facet == .recall,
              question.mode == .syllableTiles,
              !koreanKeyboardAvailable,
              // The item is not saved before all its facets are answered, so this is still the
              // stage the session was planned with.
              let stage = state(for: question.itemID)?.stage
        else { return false }
        let typed = PlannedQuestion(facet: .recall, mode: .typingKorean)
        return FacetPlanner.plan(
            stage: stage,
            koreanKeyboardAvailable: true,
            preferTiles: false,
            preferTyping: prefersTypingKorean
        ).contains(typed)
    }

    func markKeyboardHintShown() {
        settings.keyboardHintShown = true
    }

    /// Whether "Nochmal tippen" may be offered (R5.11); the session decides when.
    var allowCorrection: Bool { settings.allowCorrection }

    // MARK: - Word browser (R7)

    func item(for itemID: String) -> ContentItem? {
        content.item(id: itemID)
    }

    /// The item's progress, including the result counts of R7.3. `nil` for a locked item.
    func state(for itemID: String) -> ItemState? {
        states.first { $0.itemID == itemID }
    }

    /// "Wieder lernen" (R7.5). False when the item is not at stage 9.
    @discardableResult
    func relearn(itemID: String) -> Bool {
        let done = store.relearn(itemID: itemID, at: clock.now())
        if done { progressChanged() }
        return done
    }

    func updateSynonyms(itemID: String, _ synonyms: [String]) {
        store.updateSynonyms(itemID: itemID, synonyms, at: clock.now())
        refresh()
    }

    /// Adds an own synonym right after an answer (R7.9).
    /// - Returns: the synonym as stored, or nil when `text` adds nothing or the word has no progress.
    func addSynonym(itemID: String, _ text: String) -> String? {
        guard let state = state(for: itemID), let updated = BrowseSynonyms.adding(text, to: state.userSynonyms) else { return nil }
        updateSynonyms(itemID: itemID, updated)
        return updated.last
    }

    func updateNote(itemID: String, _ note: String) {
        store.updateNote(itemID: itemID, note, at: clock.now())
        refresh()
    }

    /// Every level of the content: unlocked ones with their items, locked ones with their count.
    var wordBrowserLevels: [WordBrowserLevel] {
        let unlocked = Set(unlockedLevels)
        return content.levels.map { level in
            let isUnlocked = unlocked.contains(level.level)
            return WordBrowserLevel(
                level: level.level,
                title: level.title(for: content.locale),
                isUnlocked: isUnlocked,
                itemCount: level.items.count,
                items: isUnlocked ? level.items : []
            )
        }
    }

    // MARK: - Known words and placement (R13, R14)

    /// "Kenne ich" (R13.4): the word goes to stage 9. Ignored for locked or harvested words.
    func markKnown(itemID: String) {
        store.markKnown(itemIDs: [itemID], at: clock.now())
        progressChanged()
    }

    /// "Kenne ich etwas" on a lesson card (R4.9): the new word starts at "Pflanze I".
    func markFamiliar(itemID: String) {
        store.markFamiliar(itemID: itemID, at: clock.now())
        progressChanged()
    }

    /// "Level 1–n überspringen" (R13.3) and an accepted placement result (R14.5).
    func markLevelsKnown(through level: Int) {
        store.markLevelsKnown(through: level, at: clock.now())
        progressChanged()
    }

    /// Harvested words of a level and its size, for the "Vorwissen" list (R13.3). Words of a
    /// locked level have no state and count as not harvested.
    func harvestedCount(level: Int) -> Int {
        guard let levelModel = content.level(number: level) else { return 0 }
        let harvested = Set(states.filter(\.isHarvested).map(\.itemID))
        return levelModel.items.filter { harvested.contains($0.id) }.count
    }

    /// A placement test over every level of the content (R14.2).
    func makePlacementTest() -> PlacementTest {
        PlacementTest(levels: content.levels, locale: content.locale, rng: nextGenerator(), typed: settings.alwaysWrite)
    }

    /// Words of levels 1…`level`, for the confirmation texts of R13.3 and R14.4.
    func wordCount(throughLevel level: Int) -> Int {
        content.levels.filter { $0.level <= level }.reduce(0) { $0 + $1.items.count }
    }

    // MARK: - Practice (R15)

    /// R15.1: the "Üben" card shows only when no reviews are due.
    var showsPractice: Bool {
        !isOnVacation && dueCount == 0 && PracticeKind.allCases.contains { practiceCount($0) > 0 }
    }

    /// Words available for a practice session of `kind` (before the cap of R15.2).
    func practiceCount(_ kind: PracticeKind) -> Int {
        SessionBuilder.practiceCandidates(kind: kind, states: states, now: now).count
    }

    /// A review session over up to 20 practice words (R15.2). Its results must not be saved.
    func makePracticeSession(_ kind: PracticeKind, canSpeak: Bool = false) -> ReviewSession {
        refresh()
        var rng = nextGenerator()
        let entries = SessionBuilder.practiceEntries(
            kind: kind,
            states: states,
            content: content,
            now: now,
            koreanKeyboardAvailable: koreanKeyboardAvailable,
            preferTiles: settings.koreanInput == .tiles,
            preferTyping: prefersTypingKorean,
            typeMeaning: settings.alwaysWrite,
            using: &rng
        )
        return ReviewSession(
            entries: entries,
            context: SessionBuilder.context(states: states, content: content),
            rng: rng,
            listening: settings.listening && canSpeak,
            cloze: settings.gapSentences
        )
    }

    // MARK: - Streak and progress (R23, R24)

    /// R23, replayed from the active days; the running vacation counts as paused too.
    var streak: LearningStreak {
        var paused = settings.vacationPeriods
        if let start = settings.vacationStart {
            paused.append(DateInterval(start: start, end: max(start, now)))
        }
        return LearningStreak.evaluate(activeDays: activeDays, pausedDays: paused, today: now, calendar: calendar)
    }

    /// Call when a practice session reaches its summary. It counts for the streak only; stages
    /// and statistics stay as they are (R15.3).
    func recordPracticeFinished() {
        let date = clock.now()
        if !settings.practiceDays.contains(where: { calendar.isDate($0, inSameDayAs: date) }) {
            settings.practiceDays.append(date)
        }
        markActiveToday()
        refresh()
    }

    // MARK: - Games (R31)

    /// Whether the games may be played now. Runs a count query, so read it only where games are shown.
    var gameGate: GameGate {
        GameGate.evaluate(
            learnedWords: learnedWordCount,
            reviewsToday: store.learningDayCounts(since: calendar.startOfDay(for: now)).reviews,
            dueCount: dueCount
        )
    }

    /// Words and randomness for one game.
    func makeGameDeal() -> GameDeal {
        refresh()
        return GameDeal.make(states: states, content: content, now: now, rng: nextGenerator())
    }

    /// Call when a game is finished. It counts for the streak and collects "Blüten"; stages and
    /// statistics stay as they are (R31.4, R31.5).
    func recordGameFinished(blossoms: Int) {
        settings.blossoms += max(0, blossoms)
        recordPracticeFinished()
    }

    /// Words at stage 5 or higher ("gefestigt", R24.1).
    var finishedWordCount: Int { states.filter(\.isKnown).count }

    /// Words at stage 9.
    var harvestedWordCount: Int { states.filter(\.isHarvested).count }

    /// Words whose lesson was passed or skipped.
    var learnedWordCount: Int { states.filter { $0.stage > 0 }.count }

    /// R26: words that are often answered wrong, the most wrong answers first.
    var difficultWords: [ItemState] { SessionBuilder.difficultStates(states) }

    /// Every word of the content.
    var totalWordCount: Int { content.levels.reduce(0) { $0 + $1.items.count } }

    /// Reads the whole history; only "Fortschritt" needs it.
    func progressHistory() -> ProgressHistory {
        ProgressHistory.build(
            logs: store.historyLogs(),
            lessonDates: store.lessonDates(),
            finishedNow: finishedWordCount,
            harvestedNow: harvestedWordCount,
            today: clock.now(),
            calendar: calendar
        )
    }

    private func loadActiveDays() {
        activeDays = Set((store.activeDates() + settings.practiceDays).map { calendar.startOfDay(for: $0) })
    }

    private func markActiveToday() {
        activeDays.insert(calendar.startOfDay(for: clock.now()))
    }

    // MARK: - Settings and lifecycle (R8, R9)

    /// "Fortschritt zurücksetzen" (R8.2): back to the first-launch state. Settings and the
    /// `state.` flags stay, so onboarding is not shown again.
    func resetProgress() {
        settings.vacationStart = nil
        // R21 design §15: a reset turns the Lern-Sperre off and forgets its password.
        settings.lockEnabled = false
        settings.lockEmergencyUntil = nil
        settings.lockGoalMetDayStart = nil
        lockPasswords.deletePassword()
        settings.practiceDays = []
        settings.playedStories = []
        settings.vacationPeriods = []
        settings.blossoms = 0
        store.resetAll(at: clock.now())
        loadActiveDays()
        progressChanged()
    }

    // MARK: - Backup (R27, design §20)

    /// The whole progress as it is now. Throws when the store cannot be read completely.
    func makeBackup() throws -> ProgressBackup {
        ProgressBackup(
            createdAt: clock.now(),
            appVersion: appVersion,
            contentVersion: contentVersion,
            rows: try store.backupRows(),
            practiceDays: settings.practiceDays,
            vacationPeriods: settings.vacationPeriods,
            vacationStart: settings.vacationStart,
            blossoms: settings.blossoms
        )
    }

    func recordBackupSaved() {
        settings.lastBackupAt = clock.now()
    }

    /// Replaces the whole progress; settings stay. When it throws, nothing has changed.
    func restore(_ backup: ProgressBackup) throws {
        try store.replaceAll(with: backup.rows)
        settings.practiceDays = backup.practiceDays
        settings.vacationPeriods = backup.vacationPeriods
        settings.vacationStart = backup.vacationStart
        settings.blossoms = max(0, backup.blossoms ?? 0)
        // The day's goal of the Lern-Sperre is counted again from the loaded logs.
        settings.lockGoalMetDayStart = nil
        store.reconcile(at: clock.now())
        loadActiveDays()
        progressChanged()
    }

    /// Call after a reminder setting was changed directly on `settings`.
    /// `setRemindersEnabled(_:)` and `reminderTime` already do it.
    func remindersSettingsChanged() {
        rescheduleReminders()
    }

    /// The reminder toggle of onboarding (R1.5) and settings (R8.1, R9).
    ///
    /// Switching on asks for notification permission at that moment, only if it was never asked.
    /// When the learner declines that request, the toggle goes back off. When permission was
    /// denied earlier (no request possible), the choice stays on and `showsReminderPermissionHint`
    /// becomes true; the reminders work as soon as permission is granted in iOS Settings.
    /// Always reschedules.
    func setRemindersEnabled(_ enabled: Bool) async {
        settings.remindersEnabled = enabled
        if enabled, await reminders.authorizationStatus() == .notDetermined {
            let granted = await reminders.requestAuthorization()
            if !granted { settings.remindersEnabled = false }
        }
        await refreshReminderAuthorization()
        rescheduleReminders()
    }

    /// Re-reads the notification permission. `RootView` calls it on every scene activation, so
    /// the hint disappears after the learner changed it in iOS Settings.
    func refreshReminderAuthorization() async {
        reminderAuthorization = await reminders.authorizationStatus()
    }

    /// R9.4: reminders are on but notifications are not allowed. Show a short hint with a button
    /// that opens `SystemSettings.notificationSettingsURL`.
    var showsReminderPermissionHint: Bool {
        settings.remindersEnabled && reminderAuthorization == .denied
    }

    /// The reminder time as a date on the current day, for a `DatePicker` with
    /// `.hourAndMinute`. Setting it stores the minutes after midnight and reschedules.
    var reminderTime: Date {
        get {
            // Wall-clock hour and minute, so a daylight-saving change on this day can't shift it.
            calendar.date(
                bySettingHour: settings.reminderMinutes / 60,
                minute: settings.reminderMinutes % 60,
                second: 0,
                of: now
            ) ?? now
        }
        set {
            let parts = calendar.dateComponents([.hour, .minute], from: newValue)
            settings.reminderMinutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            rescheduleReminders()
        }
    }

    // MARK: - Vacation mode (R17, design §12)

    /// On while `settings.vacationStart` is set; that is the only state, so it survives a relaunch.
    var isOnVacation: Bool { settings.vacationStart != nil }

    /// Turns vacation mode on (R17.2): nothing is due, no lessons, no reminders from now on.
    /// Ignored while it is already on.
    func startVacation() {
        guard !isOnVacation else { return }
        settings.vacationStart = clock.now()
        progressChanged()
    }

    /// Turns vacation mode off (R17.3): every scheduled review moves forward by the vacation
    /// length, then the reminders are recalculated. A clock that moved back (DEBUG time travel)
    /// shifts by 0, never backwards.
    func endVacation() {
        guard let start = settings.vacationStart else { return }
        let end = clock.now()
        store.shiftReviews(by: max(0, end.timeIntervalSince(start)), at: end)
        // A clock that moved back (DEBUG time travel) leaves no period to remember.
        if end >= start { settings.vacationPeriods.append(DateInterval(start: start, end: end)) }
        settings.vacationStart = nil
        progressChanged()
    }

    // MARK: - About (R8.1)

    /// "0.1.0 (1)": marketing version and build number of the app.
    var appVersion: String { Self.version(fromInfo: Bundle.main.infoDictionary ?? [:]) }

    /// The bundled content's version, e.g. "0.1.0".
    var contentVersion: String { content.manifest.contentVersion }

    static func version(fromInfo info: [String: Any]) -> String {
        let marketing = info["CFBundleShortVersionString"] as? String ?? "?"
        guard let build = info["CFBundleVersion"] as? String, !build.isEmpty else { return marketing }
        return "\(marketing) (\(build))"
    }

    func appDidEnterBackground() {
        rescheduleReminders()
    }

    // MARK: - DEBUG (R12)

    #if DEBUG
    /// The current time-travel offset in seconds, kept across launches.
    var clockOffset: TimeInterval { settings.debugClockOffset }

    func timeTravel(by interval: TimeInterval) {
        setClockOffset(clock.offset + interval)
    }

    func resetClock() {
        setClockOffset(0)
    }

    func makeAllDue() {
        store.makeAllDue(at: clock.now())
        progressChanged()
    }

    func unlockNextLevel() {
        store.unlockNextLevel(at: clock.now())
        progressChanged()
    }

    private func setClockOffset(_ offset: TimeInterval) {
        clock.offset = offset
        settings.debugClockOffset = offset
        progressChanged()
    }
    #endif

    // MARK: - Helpers

    /// After every change of progress: new snapshot, reminders recalculated (R9.3).
    private func progressChanged() {
        refresh()
        rescheduleReminders()
    }

    /// Uses the snapshot `states`; every progress change refreshes it first.
    private func rescheduleReminders() {
        reminders.reschedule(
            states: states,
            remindersEnabled: settings.remindersEnabled && !isOnVacation,
            reminderMinutes: settings.reminderMinutes,
            now: clock.now()
        )
    }

    /// A fresh generator per quiz, seeded from the injected source, so sessions are random in
    /// the app and reproducible in tests.
    private func nextGenerator() -> SeededGenerator {
        SeededGenerator(seed: randomSource.next())
    }
}
