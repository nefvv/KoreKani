# App conventions (for feature work)

Spec: `specs/` (requirements > design > tasks). Swift 6 strict concurrency, iOS 26, iPhone portrait.
Logic lives in `Packages/KoreanCore` (read-only for features). Never edit `project.pbxproj`: new
files under `KoreKani/`, `KoreKaniTests/` are picked up automatically.

## What you own (feature agents)
You work on exactly one feature and change nothing outside these paths:

| Feature | Swift and strings | Tests |
|---|---|---|
| Home | `KoreKani/Features/Home/**` (`HomeView`, `LevelUpSheet`, `Home.xcstrings`) | `KoreKaniTests/Home/**` |
| Lessons | `KoreKani/Features/Lessons/**` (`LessonFlowView`, `Lessons.xcstrings`) | `KoreKaniTests/Lessons/**` |
| Reviews | `KoreKani/Features/Reviews/**` (`ReviewFlowView`, `ReviewSummaryView`, `Reviews.xcstrings`) | `KoreKaniTests/Reviews/**` |
| Quiz | `KoreKani/Features/Quiz/**` (`QuestionView`, `FeedbackView`, answer areas, `Quiz.xcstrings`) | `KoreKaniTests/Quiz/**` |
| Browse | `KoreKani/Features/Browse/**` (`WordListView`, `WordDetailView`, `Browse.xcstrings`) | `KoreKaniTests/Browse/**` |
| Settings | `KoreKani/Features/Settings/**` (`SettingsView`, `DebugMenuView`, `Settings.xcstrings`) | `KoreKaniTests/Settings/**` |
| Onboarding | `KoreKani/Features/Onboarding/**` (`OnboardingView`, `Onboarding.xcstrings`) | `KoreKaniTests/Onboarding/**` |
| Placement | `KoreKani/Features/Placement/**` (`PlacementFlowView`, `PlacementFlowModel`, `Placement.xcstrings`) | `KoreKaniTests/Placement/**` |
| Lern-Sperre | `KoreKani/Features/LearningLock/**` (`LockGate`, `LearningLockActiveIntent`, `LockPasswordSheet`, `LearningLockSettingsSection`, `LearningLockHomeCard`, `LearningLock.xcstrings`) | `KoreKaniTests/LearningLock/**` |
| Fortschritt | `KoreKani/Features/Stats/**` (`StatsView`, streak/activity/growth cards, `Stats.xcstrings`) | `KoreKaniTests/Stats/**` |
| Spiele | `KoreKani/Features/Games/**` (`GamesView`, the four games, `GameSummaryView`, `Games.xcstrings`, `Puzzles/Puzzles.xcstrings`) | `KoreKaniTests/Games/**` |
| KoreanCore component | `Packages/KoreanCore/Sources/KoreanCore/<Area>/<File>.swift` named in the brief | `Packages/KoreanCore/Tests/KoreanCoreTests/<File>Tests.swift` |
| Content level(s) | `scripts/content/drafts/level-NN.json` of the assigned levels only | – (`lint_draft.py`) |

Practice mode lives in Reviews (`ReviewFlowView(practice:)`), "Vorwissen" in Settings
(`KnownWordsView`), the "Üben" card in Home (`HomePracticeCard`). Coordinator-only (shared): `App/`,
`Persistence/`, `Platform/`, `DesignSystem/`, `Resources/`, `KoreKaniTests/*.swift` at the top
level, `KoreKaniTests/Scale/`, `KoreKaniUITests/`, `scripts/` (except content drafts),
`level-plan.json`, shipped content files, `specs/`.

- Keep the **name and initializer of every stub** as it is: other features and `RootView` call them
  (`HomeView()`, `LevelUpSheet(kind:onStartLessons:)`, `LessonFlowView()`, `ReviewFlowView()`,
  `QuestionView(question:outcome:canRetype:submit:onContinue:onRetype:onAddSynonym:)`, `FeedbackView(...)`,
  `WordListView()`, `WordDetailView(itemID:)`, `SettingsView()`, `DebugMenuView()`, `OnboardingView()`).
  Add as many new files and private subviews in your folder as you like.
- Lessons and Reviews use `QuestionView` while the Quiz agent builds it in parallel: code against the
  documented contract in `Features/Quiz/QuestionView.swift`, not against its current placeholder body.
- Everything else (`App/`, `Persistence/`, `Platform/`, `DesignSystem/`, `Resources/`, shared catalogs,
  other features, existing test files, `scripts/`) is read-only for you. If something shared is missing,
  build a private helper in your folder and say so in your final report.
- Type names must not collide across features: prefix private helpers with your feature
  (`HomeForecastChart`, `LessonCardPager`) or mark them `private`/`fileprivate`.

## Architecture
- `App/` composition root (`AppModel`, `AppSettings`, `RootView`), `Persistence/`, `Platform/`
  (notifications, keyboard, `AnswerTextField`), `DesignSystem/`, `Features/<Name>/`, `Resources/`.
- Views read `@Environment(AppModel.self) private var model`. No view model is needed unless a flow
  has local state (a feature `@Observable @MainActor` class wrapping a KoreanCore session, kept in `@State`).
- Never `Date()` / `.now` in app code: use `model.now` (refreshed by every mutation, on activation
  and once a minute). This includes hidden reads of the system clock: no relative date formats
  (`.relative(presentation:)`, `Text(date, style: .relative/.timer)`), no `TimelineView`; format
  absolute times (`date.formatted(date: .omitted, time: .shortened)`) and compare with `model.now`.
  Randomness comes only from the sessions the model builds (no `shuffled()`/`randomElement()` in views).

## AppModel surface (read-only state, call these)
- State: `states`, `now`, `unlockedLevels`, `currentLevel`, `currentLevelProgress`, `dueCount`,
  `lessonReadyCount`, `homeAction` (`.reviews/.lessons/.waiting/.allLearned`), `showsSecondaryLessons`,
  `showsOverloadHint`, `forecast`, `nextReviewDate`, `stageGroupCounts`, `wordBrowserLevels`,
  `pendingLevelUp`, `pendingCompletion`, `allowCorrection`, `koreanKeyboardAvailable`, `content`, `settings`.
- Lessons: `lessonBatch()`, `makeLessonQuiz(items:)`, `passLesson(itemID:)`.
- Reviews: `makeReviewSession()`, `save(_ result:)` (call for each `Submission.completed`).
- Browse: `item(for:)`, `state(for:)`, `relearn(itemID:)`, `updateSynonyms`, `updateNote`.
- Known words / placement (R13, R14): `markKnown(itemID:)`, `markLevelsKnown(through:)`,
  `harvestedCount(level:)`, `wordCount(throughLevel:)`, `makePlacementTest()`.
- Practice (R15): `showsPractice`, `practiceCount(_:)`, `makePracticeSession(_:)` (never save its results).
- Quiz: `showsKeyboardHint(for:)` + `markKeyboardHintShown()` (R10.2), `koreanKeyboardAvailable`,
  `allowCorrection`, `content.locale`.
- Difficult words (R26): `difficultWords` (most wrong answers first). Backup (R27): `makeBackup()`, `restore(_:)`,
  `recordBackupSaved()`. A new stored property or model must also go into `ProgressBackup` (as an optional field).
- Listening questions (R25): pass `canSpeak: pronouncer.isAvailable` to `makeReviewSession` / `makePracticeSession`.
- Streak / progress (R23, R24): `streak`, `finishedWordCount`, `harvestedWordCount`, `totalWordCount`, `progressHistory()` (reads all logs: only when "Fortschritt" opens), `recordPracticeFinished()`.
- Games (R31): `gameGate` (runs a count query, only read it where games are shown), `makeGameDeal()`, `recordGameFinished(blossoms:)` once per finished game; start with `startSession(.game(kind))`.
- Browse: `wordBrowserLevels` (`level`, `title`, `isUnlocked`, `itemCount`, `items`).
- Settings / Onboarding: `settings.*` (batch size, `koreanInput`, `allowCorrection`, `onboardingDone`),
  `await setRemindersEnabled(_:)` (asks permission when switched on, reschedules; never call
  `reminders.requestAuthorization()` yourself), `reminderTime` (Date binding for a `.hourAndMinute`
  `DatePicker`, reschedules), `reminderAuthorization`, `showsReminderPermissionHint` (R9.4) with
  `SystemSettings.notificationSettingsURL` opened via `@Environment(\.openURL)`, `resetProgress()`,
  `appVersion`, `contentVersion`. DEBUG: `timeTravel(by:)`, `resetClock()`, `makeAllDue()`,
  `unlockNextLevel()`, `clockOffset`, `await reminders.pendingDescriptions()`.
- Content helpers: `item.meaning(for: model.content.locale)` (`primary`, `accepted`, `note`,
  `recallHint`), `item.otherMeanings(for:)` ("Auch: …"), `item.shownExamples` (≤ 2),
  `GermanNormalizer.normalize` for search. Results: `ItemResult.isCorrect`, `.stageBefore`, `.stageAfter`.

## Presenting lessons, reviews and sheets
- `RootView` owns all presentation state. Start a session with
  `@Environment(\.startSession) private var startSession` then `startSession(.lessons)`, `(.reviews)`, `(.placement)`, `(.practiceRecent)`, `(.practiceDifficult)` or `(.practiceHarvested)`.
- `LessonFlowView` / `ReviewFlowView` are shown as `fullScreenCover`; they close with `@Environment(\.dismiss)`.
  Wrap their content in `SessionContainer(progress:onEnd:)` (X at top left, thin progress bar).
- Level-up sheet and "Alle Level freigeschaltet": `RootView` shows `LevelUpSheet(kind:onStartLessons:)` when
  Home is visible and sets the shown flag itself. Home must not do anything for it.
- Tabs wrap each root view in a `NavigationStack` already: do not add another one in `HomeView`,
  `WordListView`, `SettingsView`. Flows and sheets bring their own where needed.

## Shared question components (`Features/Quiz`)
`QuestionView(question:outcome:canRetype:submit:onContinue:onRetype:onAddSynonym:)` and `FeedbackView` are used by both
flows. The flows own the KoreanCore session and save results; the components only render and call back.
- `submit: (Answer) -> AnswerOutcome?`: the flow calls `session.submit`, saves `completed` / `passedItemID`
  right away and returns the outcome. Retries (`.wrongScript`, `.otherItem`) are never in
  `session.lastOutcome`; `QuestionView` handles them from this return value (shake + message).
- `outcome` is `session.lastOutcome`; `onContinue` → `advance()`. A correct answer waits for "Weiter"
  (R5.5); only speed mode continues by itself. Flows run no timer.
- Keep one `QuestionView` in the tree for the whole quiz, never `.id(question.id)`, so the answer field
  keeps the keyboard up between typing questions.
Typed answers use `AnswerTextField` (`Platform/`), never `TextField`: it sets all traits, picks the keyboard
by facet, keeps focus, submits on return, and reports `keyboardFits` for `KeyboardSwitchHint`.

## Design system (`DesignSystem/`, see `DesignGallery` previews)
- **Designs (R22, design §16):** read colours from `@Environment(\.theme)` (`AppTheme`: `background`,
  `surface`, `text`, `secondaryText`, `accent`/`onAccent` for fills, `tint` for tappable text,
  `success`/`error`/`warning`, `stageColor(_:)`, `facetColor(_:)`); never a fixed colour like `.indigo`
  outside previews. Screen roots get `.themedScreen()`; presented sheets/covers get
  `.appEnvironment(model)` (model + theme + Korean font + tint), never a bare `.environment(model)`.
  Korean text gets its font from `@Environment(\.koreanFont)` through `KoreanText`.
- `Stage` / `StageGroup`: `.displayName`, `.symbolName`; colour via `theme.stageColor(group)`.
  `StageChip(stage:)` icon + name; `StageGroupLabel(group:)` for the Home row. Never show a stage by
  color alone.
- `Facet`: `.label`, `.symbolName`; colour via `theme.facetColor(facet)`; `FacetBadge(facet:)`.
- `KoreanText(_:size:)` (`.hero` 64 pt semibold, `.title`, `.headline`, `.body`); `AttributedString.korean(_:)`
  when you need a `Text` inside other text. Every Korean string must be tagged `ko`.
- `WordClass.displayName`, `WordClassChip`. `Card { }` for grouped content; for lists and forms use `Form`/`List`.
- `WordCard(item:locale:examplesExpanded:)`: the lesson-card content (R4.3) for the lesson flow and the top
  of the word detail: Korean (hero), meaning, "Auch: …", word class, note, examples behind "Beispiel anzeigen".
- `.primaryButtonStyle()` (one per screen, bottom) and `.secondaryButtonStyle()` on a `Button`.
- `.retryShake(trigger:)` (highlight instead of motion with Reduce Motion), `SessionContainer`, `KeyboardSwitchHint`.
- Sound and vibration only through `@Environment(\.feedbackPlayer)`: `.play(.correct / .wrong / .retry / .tap / .finish / .levelUp)`, one cue per answer.
- `MascotView(mood:size:)` for Kani; it hides itself when the setting is off, so layouts must work without it.
- Use system components and semantic colors. No custom chrome.

## Strings
- No user-visible text in Swift. Shared strings: `Resources/Localizable.xcstrings` (`Text("common.next")`).
  Each feature has its own table in its folder: `Features/Home/Home.xcstrings`, used as
  `Text("home.title", tableName: "Home")`, `String(localized: "home.title", table: "Home")`.
  Buttons: `Button { } label: { Text("key", tableName: "Home") }`.
- Keys: lowercase, dot-separated, prefixed by the area (`home.`, `lessons.`, `quiz.`, `reviews.`, `browse.`,
  `settings.` incl. `settings.debug.`, `onboarding.`; shared: `tab. common. stage. wordclass. facet. reminder.
  failure. answerfield. word.`). A key goes to the table of its prefix; do not edit shared catalogs (missing shared
  text: put a key in your own table instead).
- Catalog format: `sourceLanguage` `de`, value for `de` with `"state": "translated"`. A count in text needs plural
  variations (`one` / `other`) and an interpolated key: `Text("home.due \(count)", tableName: "Home")` is stored
  as the key `home.due %lld`. Use the exact German strings of the spec.
- Dynamic keys (`"stage.\(n)"`) are not allowed; switch over literals. `Text(verbatim:)` only for non-UI text.
  Content (Korean words, meanings, notes, examples, level titles) is data: `Text(someString)` / `KoreanText`.
- APIs whose title is a bare key read **only `Localizable`**: `Toggle("…")`, `Picker("…")`, `Section("…")`,
  `Label("…", systemImage:)`, `Button("…")`, `.navigationTitle("…")`, `.alert("…")`, `.confirmationDialog("…")`.
  For feature keys use their label/`Text` forms: `Toggle(isOn:) { Text("settings.x", tableName: "Settings") }`,
  `.navigationTitle(Text("home.title", tableName: "Home"))`, `.alert(Text("…", tableName: "Settings"), isPresented:)`.
  A key stored in a variable or switch: `LocalizedStringResource("home.x", table: "Home")`.
- Add a key: edit your own `<Name>.xcstrings` (JSON) by hand, entry
  `"home.due %lld" : { "localizations" : { "de" : { "variations" : { "plural" : { "one" : { "stringUnit" : { "state" : "translated", "value" : "%lld Wort fällig" } }, "other" : { … } } } } } }`
  or `"home.title" : { "localizations" : { "de" : { "stringUnit" : { "state" : "translated", "value" : "Start" } } } }`.
  `%lld` for integers, `%@` for strings and formatted dates. Shared keys you may use: `common.*`
  (Weiter, Zurück, Prüfen, Fertig, Beenden, Abbrechen, Schließen), `facet.*`, `stage.*`, `wordclass.*`, `word.*`.
- Run `scripts/check-strings.py`: it fails on keys missing from the right table and on catalog keys used nowhere.
  Add `// check-strings:ignore` to a line to skip it.

## Accessibility checklist (R11.5)
- Dynamic Type up to accessibility sizes: text styles or `@ScaledMetric`; the main word may shrink (0.5) but not truncate.
- VoiceOver: labels for icon-only buttons, `.accessibilityElement(children: .combine)` for rows, Korean via `KoreanText`.
- Never color alone: icon + text for stage, facet, correct/wrong.
- Reduce Motion: `@Environment(\.accessibilityReduceMotion)`; no shake or confetti then.
- Light and dark: semantic colors (`.primary`, `.secondary`, `Color(.systemGroupedBackground)`), no fixed RGB.

## Previews
Every screen has a `#Preview` inside `#if DEBUG`, backed by `AppModel.preview(...)` or its ready-made states
(`AppModel.firstLaunch`, `.reviewsAndLessons`, `.onlyLessons`, `.nothingDue`, `.everythingLearned`, `.overload`):
`#Preview { HomeView().environment(AppModel.reviewsAndLessons) }` (wrap in `NavigationStack` for pushed screens).
Custom scenario: `AppModel.preview { store, content, now in store.overwrite(states, at: now) }`.
Question previews: `Question.previewMeaning`, `.previewRecall` (`Features/Quiz/Question+Preview.swift`).

## Build, test, check
- Only through the script, one build at a time (it queues):
  `scripts/build.sh build | release | test | uitest`. Release must build too (DEBUG-only code stays in `#if DEBUG`).
- Unit tests: Swift Testing in your own folder `KoreKaniTests/<Name>/` (picked up automatically), suite named
  `<Name>…Tests`, `@MainActor` for anything touching `AppModel`. Use `Fixture` (`TestFixtures.swift`: small
  content, states, `Fixture.defaults()`, `Fixture.correctAnswer(to:)`) and
  `AppModel.preview(content:clock:defaults:keyboard:reminders:seed:setup:)` with a `FixedClock` and
  `Fixture.defaults()` (never the shared preview defaults). Test logic you put in feature view models
  (`@Observable @MainActor` classes), e.g. the summary grouping, search filtering, onboarding defaults.
- `scripts/check-strings.py` must pass before you finish; `scripts/check.sh full` runs it together with
  all logic and app tests (and takes the build lock, so it is safe next to other agents).
- UI tests (`KoreKaniUITests/`, run with `scripts/build.sh uitest`; export screenshots with `scripts/screenshots.sh`) launch with `-uitest-reset`
  (`App/UITestLaunch.swift`, DEBUG only): in-memory progress store, settings in a separate
  `UserDefaults` suite wiped on launch (onboarding not done, clock offset 0). Under it, multiple-choice
  options carry the identifier `mc-option-correct` / `mc-option-other` (else `mc-option`); the question
  prompt is `question-prompt`. `FlowUITests` attaches a screenshot per step ("01-onboarding-1", …);
  export them with `xcrun xcresulttool export attachments --path <xcresult> --output-path <dir>`.
  Identifiers must not start with a string-key prefix (`quiz.`, `home.`, …) or check-strings flags them.
- Small files, doc comments where the why is not obvious, no `TODO`, no `print`.
