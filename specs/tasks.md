# Tasks

Work top to bottom. One task = one change or commit. Tick `[x]` when **Done when** is met. Refs point to `requirements.md` (R) and `design.md` (D§).
Logic tasks in KoreanCore: **write tests first**, then implement.

---

## Phase 0 – Project setup

- [x] **T0.1 Xcode project**: iOS app "KoreKani", SwiftUI, Swift 6 language mode, strict concurrency, minimum iOS 26, iPhone only, portrait only. Empty `TabView` with the 3 tabs (Start, Wörter, Einstellungen). *Refs: R11.8.* **Done when:** it builds and runs in the iOS Simulator.
- [x] **T0.2 KoreanCore package**: local Swift package at `Packages/KoreanCore`, Foundation only, Swift Testing test target, added as a dependency of the app. *Refs: README Engineering rules.* **Done when:** `swift test` passes from the terminal inside the package (with a placeholder test).
- [x] **T0.3 Resources**: String Catalog `Localizable.xcstrings` (development language `de`) in the app target. **Move** (don't copy) `specs/content/` to `Packages/KoreanCore/Sources/KoreanCore/Resources/content/` and declare it in `Package.swift` as `resources: [.copy("Resources/content")]`. Delete the duplicate `specs/level-01.json`. From here on the package folder is the only copy of the content. *Refs: R11.6, D§2, content.md.* **Done when:** a KoreanCore test finds `manifest.json` and `levels/level-01.json` through `Bundle.module`, and the app target contains no content files.
- [ ] **T0.4 CI (optional, recommended)**: GitHub Actions. Job A on `ubuntu-latest` with the Swift toolchain: `swift test` for KoreanCore. Job B on `macos-latest`: `xcodebuild test` for the app on a Simulator destination. **Done when:** both jobs are green on push. *(Built 2026-12-18: `.github/workflows/ci.yml`; Job A runs on every push to main, Job B only by hand – see Decisions.)*
- [x] **T0.5 Clock**: `Clock` protocol, `SystemClock`, `OffsetClock`, `FixedClock` (tests). *Refs: D§1, R12.2.* **Done when:** unit tests for `OffsetClock` pass.

## Phase 1 – Content (KoreanCore)

- [x] **T1.1 Content models**: `ContentManifest`, `LevelRef`, `Level`, `ContentItem`, `LocalizedMeaning`, `Example`, `ItemKind`, `WordClass`, all `Codable` and `Sendable`. *Refs: D§2, content.md §2.* **Done when:** decoding `level-01.json` in a test yields 20 items.
- [x] **T1.2 ContentLoader**: `load(baseURL:) throws -> Content` (manifest + all level files), with locale resolution and a lookup by ID, plus `bundledBaseURL` (`Bundle.module`). *Refs: D§2.* **Done when:** tests cover a missing file, a bad JSON error, the happy path with a fixture folder, and loading from `bundledBaseURL`.
- [x] **T1.3 GermanNormalizer** (needed by the validator): expansion + normalization exactly as in D§7.1, and `meaningKeys(item, locale)`. **Done when:** table tests pass: umlauts, ß, articles, the single word "ein", parentheses ("ich (höflich)" → "ich", "ich hoeflich"), whitespace, punctuation; and the meaning keys of 나 and 저 from level 1 overlap on "ich" while 물 and 우유 do not overlap.
- [x] **T1.4 ContentValidator**: rules V1–V11, with V7 and V8 based on meaning keys. *Refs: content.md §3, D§7.1.* **Done when:** one test per rule with a broken fixture (for V7: two items "ich (a)" / "ich (b)" without `recallHint` must fail), and one test validating the **real bundled content** from `ContentLoader.bundledBaseURL` passes.

## Phase 2 – SRS & unlocking (KoreanCore)

- [x] **T2.1 Stages & SRSEngine**: `Stage`, `StageGroup`, intervals, `floorToHour`, `apply(stage:incorrectAnswers:answeredAt:) -> (newStage, nextReviewAt)`. *Refs: D§3, R5.8, R4.6.* **Done when:** the table from D§3 plus interval tests for every stage pass.
- [x] **T2.2 ItemState & due logic**: `ItemState` (id, stage, nextReviewAt, …), `isDue(now)`, `isKnown`. *Refs: R5.1.* **Done when:** tests pass.
- [x] **T2.3 LevelUnlocker**: `evaluate(unlockedLevels, states, content) -> (levelsToUnlock: [Int], lastLevelComplete: Bool)`, looping. *Refs: D§3, R3.3–R3.5, R3.7.* **Done when:** tests cover 20 items (threshold 18), 15 items (threshold 14), an item dropping below 5 after unlock (level stays unlocked), the last level (complete, nothing to unlock), a multi-level jump, and content that gained a level after the last one was complete (the new level unlocks).
- [x] **T2.4 ReviewForecast**: due-now count + 24 hourly buckets. *Refs: R2.4.* **Done when:** tests with `FixedClock` pass, including the hour boundary.

## Phase 3 – Answer checking (KoreanCore)

- [x] **T3.1 Hangul utilities**: `isHangulSyllable`, `decompose`, `syllables`, `containsLatin`. *Refs: D§7.3.* **Done when:** tests pass (가 → ㄱ ㅏ –, 한 → ㅎ ㅏ ㄴ, 읽 → ㅇ ㅣ ㄺ).
- [x] **T3.2 Levenshtein** (characters, after normalization). **Done when:** tests pass.
- [x] **T3.3 GermanAnswerChecker**: `.correct`, `.correctWithTypo(matched:)`, `.wrong`, `.wrongScript`, user synonyms, rejected. *Refs: D§7.1, R6.1–R6.3, R6.5.* **Done when:** table tests pass, including "Milc" → typo-correct for 우유 (distance 1), "mich" → wrong (rejected), "ich" for 저 → correct, "Wassr" → typo-correct, "Was" → wrong.
- [x] **T3.4 KoreanAnswerChecker**: `.correct`, `.wrong(diff:)`, `.wrongScript`, `.otherItem(hint:)`. *Refs: D§7.2, R6.4–R6.7.* **Done when:** tests pass, including 아뇨 for 아니요 → correct, 나 for 저 → otherItem, "mul" → wrongScript, a 1-syllable diff.

## Phase 4 – Quiz generation (KoreanCore)

- [x] **T4.1 FacetPlanner**. *Refs: D§5, R5.3, R10.1.* **Done when:** tests for stages 1–8 × keyboard on/off × preferTiles on/off pass, including stage 3 = multiple choice + tiles and stage 4 = German typing + tiles.
- [x] **T4.2 DistractorPicker**. *Refs: D§5, R3.6.* **Done when:** seeded tests prove: 3 distinct distractors, never locked items, never overlapping meanings (나/저), fallback when the same word class is too small.
- [x] **T4.3 TileGenerator**. *Refs: D§5.* **Done when:** tests prove the tile count rule, that the target syllables are included with their multiplicity (a fixture like 바나나 yields two 나 tiles with different ids), that spaces are dropped, that distractors aren't in the target and are distinct, and that it's deterministic with a seed.
- [x] **T4.4 ReviewSession**. *Refs: D§6, R5.2, R5.7–R5.9, R5.11, R6.5, R6.6.* **Done when:** tests cover an all-correct session, a requeue after wrong, retry without penalty for wrongScript/otherItem, "Als richtig werten" (accepted after a typed answer, refused after multiple choice or tiles), an early end (partial items not emitted), and each result emitted exactly once.
- [x] **T4.5 LessonQuiz**. *Refs: R4.5–R4.8.* **Done when:** tests cover the requeue and early exit.

## Phase 5 – Persistence & app core

- [x] **T5.1 SwiftData models** `ItemProgress`, `LevelProgress`, `ReviewLog`, following the CloudKit rules, inside `SchemaV1` with `KoreKaniMigrationPlan`. *Refs: D§4, R11.4.* **Done when:** the app launches with a persistent container created from the versioned schema and migration plan, and a unit test with an in-memory container round-trips an object.
- [x] **T5.2 ProgressStore**: fetch-or-create, `reconcile(content:at:)`, `passLesson`, `save(result:)` (SRSEngine + ReviewLog + LevelUnlocker), `unlock(level:)`, `relearn`, synonyms, note, sheet flags, `resetAll`. *Refs: D§4, R3.2, R3.7, R7.5, R8.2.* **Done when:** in-memory tests pass, including dedupe, a level unlock triggered by `save`, `relearn` (9 → 1, refused at other stages), and reconciliation: first launch unlocks level 1; an item added to an unlocked level gets a stage-0 row; an orphaned row stays in the store but is not in `allStates()`; a level added after the last one was complete unlocks; running it twice changes nothing.
- [x] **T5.3 AppSettings + AppModel**: `AppSettings` over an injected `UserDefaults` with the keys from D§4 (no `@AppStorage` in `@Observable` classes). `AppModel` as composition root (Content, ProgressStore, Clock, AppSettings); it calls `reconcile` at launch. Derived: due count, lesson-ready count, current level + progress, forecast, stage-group counts. *Refs: D§1, D§4, R3.2, R3.7.* **Done when:** a preview and a unit test show 20 lesson-ready items on first launch, and an `AppSettings` test with `UserDefaults(suiteName:)` shows defaults, persistence, and an observation callback on change.
- [ ] **T5.4 DEBUG developer menu**: time travel via `OffsetClock`, "Alle fälligen jetzt", "Nächstes Level freischalten", reset without confirmation. Compiled only in DEBUG. *Refs: R12.* **Done when:** in the Simulator, +4 h after a lesson makes the items due. A Release build doesn't contain the menu.

## Phase 6 – UI

- [ ] **T6.1 Design system**: stage-group colors/icons/names (D§3), facet colors (D§5), `KoreanText` with the `ko` language tag, primary button style, card style. Light/dark mode. *Refs: R11.5, R11.7.* **Done when:** a preview gallery shows all components in both modes and at a large Dynamic Type size.
- [x] **T6.2 Home**. *Refs: R2.1–R2.6.* **Done when:** previews exist for these states: first launch, reviews due + lessons, only lessons, nothing due, everything learned, overload hint.
- [x] **T6.3 Lesson flow**: cards, swipe/back, collapsed examples, "Quiz starten", LessonQuiz with multiple choice, passing → stage 1. *Refs: R4.* **Done when:** in the Simulator 5 words can be learned, and after leaving mid-quiz only passed items are at stage 1.
- [ ] **T6.4 Question components**: MultipleChoiceView, TypingView (German, Korean) built on `AnswerTextField` (D§9), SyllableTilesView, FeedbackView (correct/typo/wrong with syllable diff, "Als richtig werten" after typed answers only), shake for retry (highlight with Reduce Motion). *Refs: R5.4–R5.6, R5.11, R6.2, R6.5–R6.7, R10.3, R10.4, R11.5.* **Done when:** previews exist for every mode and feedback state; and in the Simulator with a German and a Korean keyboard installed, alternating Meaning and Recall typing questions switch the keyboard without touching the globe key, and no autocorrection or suggestion bar appears (or the fallback from D§9 is in place and logged).
- [ ] **T6.5 Review flow + summary**. *Refs: R5.* **Done when:** a full review session works in the Simulator, results are saved one by one (verified by ending early), and the summary lists the stage changes.
- [ ] **T6.6 Level-up sheet** (shown once, confetti off with Reduce Motion) and the "Alle Level freigeschaltet" message, driven by `levelUpShown` / `completionShown`. *Refs: R3.3, R3.5, D§3.* **Done when:** the sheet appears once after the DEBUG unlock and not again after a relaunch, and the completion message appears once when the last level's threshold is met.
- [ ] **T6.7 Wörter tab + detail**: sections, greyed locked levels, search, detail with stats, synonyms and note, "Wieder lernen" at stage 9. *Refs: R7.* **Done when:** a user synonym added in the detail is accepted in the next Meaning typing question, and "Wieder lernen" on a harvested word puts it back to stage 1 with a review in 4 hours.
- [ ] **T6.8 Settings**. *Refs: R8.* **Done when:** all settings persist across relaunch, and reset works with double confirmation (the first one names synonyms and notes), keeps the settings, and does not show onboarding again.
- [ ] **T6.9 Onboarding**: 3 pages, skippable, batch size, reminder toggle, illustrations built from SF Symbols. *Refs: R1.* **Done when:** first launch → onboarding → Home with "Neue Wörter lernen". The second launch skips onboarding.
- [ ] **T6.10 KeyboardDetector + hint**. *Refs: R10.* **Done when:** with no Korean keyboard in the Simulator, Recall questions at stage 5+ use tiles and the hint appears once.
- [ ] **T6.11 NotificationScheduler**. *Refs: R9, D§9.* **Done when:** with reminders on, the debug readout of `pendingNotificationRequests` shows one request for each of the next 7 reminder times at which reviews will be due (with that time's count), never more than 7, and none when nothing will be due or reminders are off.

## Phase 7 – Quality & release prep

- [ ] **T7.1 Accessibility pass**: VoiceOver labels on all controls, Korean read in Korean, Dynamic Type at the largest sizes without truncation of the main word, color-independent indicators. *Refs: R11.5.* **Done when:** a manual check with the Accessibility Inspector is noted in the Decisions log. *(2026-12-18: automated part done – `AccessibilityAuditTests` audits the main screens in all five designs, dark mode and the largest text size; open: VoiceOver and Korean pronunciation by a person on a device, Accessibility Inspector check of the audit's element-less findings.)*
- [x] **T7.2 UI tests**: onboarding → lesson → quiz → time travel → review → summary. **Done when:** green in the Simulator.
- [ ] **T7.3 Privacy manifest** (no data collected, no tracking), placeholder app icon, launch screen. *Refs: R11.1, R11.2.* **Done when:** an archive build validates locally.
- [ ] **T7.4 Performance check**: content load time and time to an interactive Home screen. *Refs: R11.3.* **Done when:** measured with `os_signpost` / Instruments and noted.

## Phase 8 – Content

- [ ] **T8.1 Levels 2–10** following the plan and workflow in content.md §5–6. **Done when:** the validator is green for all levels, the owner has checked them, and the review status table is updated.

## Phase 9 – Owner requests (findings 2)

- [x] **T9.1 Mark known** (core + store): `SRSEngine.markKnown`, `ProgressStore.markKnown(itemIDs:)`, `markLevelsKnown(through:)`. *Refs: R13.5, D§11.* **Done when:** tests show stage 9 from any stage with statistics kept, skipped levels unlocked without sheets, and the next level unlocking with a sheet.
- [x] **T9.2 PlacementTest** (core). *Refs: R14.2–R14.4, D§11.* **Done when:** seeded tests cover pass with 4/5, fail on the 2nd wrong answer, the switch to typing after 3 right in a row, wrong-script retry, early end, a level with fewer than 5 items, and passing every level.
- [x] **T9.3 Practice entries** (core) and the practice flow (app). *Refs: R15, D§11.* **Done when:** tests show the 7-day window, harvested words with the stage 8 plan, the cap of 20, and that a practice session saves nothing.
- [ ] **T9.4 UI**: "Vorwissen" screen in Settings, placement flow + result, onboarding action, Home "Üben" card. *Refs: R13, R14, R15.* **Done when:** the UI walkthrough covers the placement test from onboarding and a practice session, and the owner has tried it.

## Phase 10 – Content v2: about 5000 words (findings 2 #4)

- [x] **T10.1 Plan**: word list (국립국어원 2003, KOGL 1), `scripts/content/plan_levels.py` → frozen `level-plan.json` (100 levels, 30 → 52 words, ids). *Refs: content.md §5.* **Done when:** 5,035 planned words with unique ids; the 200 v1 words keep their ids and fill levels 1–6.
- [x] **T10.2 Scale**: V7 with a key index, meaning keys cached per quiz, states cached in `ProgressStore`, batch skipping, `determiner` word class, V2 = 20–60. **Done when:** `ScaleTests` and `ScaleAppTests` pass with 5,200 words.
- [x] **T10.3 Placement search** (jump, then narrow). *Refs: R14.2, D§11.* **Done when:** tests show at most ~60 questions for any level of 100 and a placement within 1 level.
- [x] **T10.4 Pipeline + pilot**: `build_levels.py`, drafts for levels 1–7 (curated words + 41 new), content 0.3.0. **Done when:** validator green.
- [ ] **T10.5 Draft levels 8–100** (about 4,800 words) per `scripts/content/README.md`. **Done when:** validator green for all 100 levels and the owner has spot-checked them. *Drafted and AI-reviewed, content 1.0.0 (5016 words), validator green; owner spot-check open.*

---

## Phase 11 – Pronunciation and vacation mode (Later L2, L6)

- [ ] **T11.1 Pronunciation**: `Pronouncer`, `SpeakButton`, buttons on `WordCard` and in the feedback, auto-play setting. *Refs: R16, D§12.* **Done when:** tests show auto-play speaks the item's Korean word only with the setting on, no button without a Korean voice; previews exist; the owner has heard it on a device.
- [ ] **T11.2 Vacation mode**: settings toggle, Home card, `shiftReviews`. *Refs: R17, D§12.* **Done when:** tests show nothing due, no lessons and no reminders while on, every review moved by the vacation length after ending, and a reset clearing the mode.

## Phase 12 – Owner requests (findings 3)

- [x] **T12.1 Practice crash** after the first lessons (findings 3 #2). **Done when:** the owner's path (fresh install → first lessons → "Letzte Lektionen üben") is a UI test and passes; root cause noted in the Decisions log.
- [ ] **T12.2 Speak shown words** (findings 3 #1). *Refs: R16.3, D§12.* **Done when:** tests show the Meaning prompt and the Recall feedback are spoken with the setting on (default), nothing before a Recall answer, nothing with the setting off.
- [ ] **T12.3 Speed mode** (findings 3 #3). *Refs: R18, D§13.* **Done when:** tests show a correct answer continues at once with the right notice (up / down / plain), wrong and typo answers unchanged; previews of the notice; the owner has tried it.

## Phase 13 – Test-profile observations and voices

- [x] **T13.1 Big review pile hint** (R2.7) – `AppModel` derives it from `dueCount`; Home shows it instead of the R2.6 hint. **Done when:** tests show the hint from 100 due on and not below, never together with R2.6, not during vacation; `comeback` profile screenshot checked.
- [x] **T13.2 Forecast text under a pile** (R2.8). **Done when:** tests/previews cover due-now-only, nothing at all, and upcoming reviews; `comeback` screenshot checked.
- [x] **T13.3 Wörter list opens at the current level** (R7.8). **Done when:** `level50` opens at level 50, search still works, the position is kept when switching tabs.
- [ ] **T13.4 Male and female voice** (R19). Voices: `AVSpeechSynthesisVoice.speechVoices()` filtered to ko-KR, `.gender`; prefer enhanced/premium quality; the random choice per word comes from an injected generator (no `random()` in the pronouncer). Needs a device check: which Korean voices iOS offers and whether a male one exists. **Done when:** unit tests cover the picker (built, `VoicePickerTests`); the owner hears both voices on a device (open – the Simulator has only Yuna, female).

## Phase 16 – Designs and Korean font (R22)

- [x] **T16.1 Theme core**: `ThemeID`, `AppTheme` with the five palettes (light/dark), `KoreanFont`, bundled fonts + licences, `FontRegistry`, environment + `.appEnvironment(model)`, settings keys, themed `DesignSystem/` components. *Refs: R22.2–R22.6, D§16.* **Done when:** unit tests check the defaults (Garten, Standard), fallback of unknown stored values, every bundled font registers, and every theme's text tokens pass R22.3 contrast in light and dark.
- [x] **T16.2 Screens**: Home, sessions (lessons, reviews, practice, placement, feedback), Wörter, Settings, onboarding, Lern-Sperre and sheets use the theme; right-answer banner per design. *Refs: R22.1, R22.2.* **Done when:** no hard-coded colour is left in feature views (grep), previews show two designs, UI-test screenshots exist for all five designs.
- [ ] **T16.3 Settings**: "Darstellung" with design cards and Korean-font list. *Refs: R22.1, R22.4.* **Done when:** a UI test switches design and font and the change shows at once; the owner has looked at all five on a device. *(Built: `AppearanceUITests`; the owner check is open.)*

## Phase 15 – Lern-Sperre light via Kurzbefehle (R21, before Phase 14)

- [ ] **T15.1 Logic**: `LockGate`, day counts, emergency hour, password store. *Refs: R21.2–R21.4, D§15.* **Done when:** unit tests cover the day boundary at the start time, each goal path (20 reviews / queue cleared / lessons / nothing to learn), skips and practice not counting, vacation, emergency expiry and weekly count, wrong password.
- [ ] **T15.2 Shortcuts action** "Lern-Sperre aktiv?". *Refs: R21.2, D§15.* **Done when:** a test calls the intent's perform path against a model and gets the gate's answer; the action appears in the Kurzbefehle app (owner check on a device).
- [ ] **T15.3 UI**: Settings section with guide and password flows, Home card with "Notfall-Entsperren". *Refs: R21.1, R21.4, R21.5.* **Done when:** previews and unit tests exist; the learner has used the automation for a week.

## Phase 14 – Lern-Sperre (R20, planned)

- [ ] **T14.0 Prerequisites and spike**: paid Apple Developer Program; Family Controls capability on the App ID; a throwaway build on the learner's iPhone proves `.all(except:)` with picked apps, KoreKani usable while locked, the daily re-lock by the monitor extension, and the shield button notification. **Done when:** all four work on the device (notes in the Decisions log).
- [ ] **T14.1 Lock logic**: `DailyGoal`, `LockState`, password hash in the Keychain, emergency hour, no lock on vacation or with nothing to learn. *Refs: R20.3, R20.4, D§14.* **Done when:** unit tests cover goal met by 20 reviews / all due / one lesson, no-lock days, emergency expiry, weekly count.
- [ ] **T14.2 Extensions + App Group**: monitor, shield configuration, shield action targets in the project. *Refs: R20.2, D§14.* **Done when:** a Debug build on the device locks at the set time and unlocks after the goal.
- [ ] **T14.3 UI**: Settings section (permission, app picker, time, password, honesty notes), Home "Notfall-Entsperren", lock-screen texts. *Refs: R20.1, R20.4, R20.5.* **Done when:** previews and unit tests exist; the learner has used it for a week.

---

## Phase 17 – Owner requests (findings 4)

- [ ] **T17.1** Quiz: no auto-continue without speed mode (R5.5), "Letzte 10" (R5.12), "Immer Tastatur" (R10.5), male voice (R19.3). Built; done when the male voice is heard on a device.
- [x] **T17.2** Wörter tab as a grid of levels (R7.1, R7.8)
- [x] **T17.3** Streak with freezes, "Fortschritt" with charts (R23, R24)
- [x] **T17.4** Mascot (owner: "later")

## Phase 18 – Owner requests (findings 5)

- [x] **T18.1** Example sentence with the word in bold after a right answer (R5.13)
- [x] **T18.2** "Immer schreiben" (R10.6)
- [x] **T18.3** "Als richtig werten" in the placement test (R14.3) and the typed lesson quiz

## Phase 19 – Listening, difficult words, backup (owner request, 2026-12-27)

- [ ] **T19.1** Listening questions (R25). Built; done when the owner has tried them with the voices of a device.
- [x] **T19.2** Difficult words on "Fortschritt" and in "Üben" (R26)
- [ ] **T19.3** Backup (R27). Built, tested through the Simulator's file picker; done when a file went to iCloud Drive and back on a device.
- [x] **T19.4** iPhone checklist for all open checks: `docs/IPHONE_CHECKLIST.md`

## Phase 20 – Pastel designs, Kani, sounds, sentences, games (findings 6, 2026-12-30)

- [x] **T20.1** Four pastel designs with drawn backgrounds, Kirschblüte as default (R22.1, R22.7)
- [x] **T20.2** Mascot Kani on the progress bar and around the app (R30)
- [ ] **T20.3** Sounds and vibration (R29). Done when the owner has heard them on a device.
- [x] **T20.4** Gap sentences in reviews (R28)
- [x] **T20.5** Tab "Spiele" with four games (R31)
- [x] **T20.6** Settings by topic (R32)

## Phase 21 – First test on a real iPhone (2026-12-31)

- [x] **T21.1** "Nochmal tippen" instead of "Als richtig werten" (R5.11), "Synonym" after every answer (R7.9)
- [ ] **T21.2** Sounds on a muted iPhone (R29.4). Done when the owner has heard them with the switch on silent.
- [ ] **T21.3** "Natürliche Stimmen" and no robot voice in "Abwechselnd" (R19.1, R19.4). Done when Minsu speaks on the owner's iPhone.
- [x] **T21.4** Four more pastel designs (R22.1, R22.7) and seven more fonts (R22.4)
- [ ] **T21.5** Example sentences as small scenes (content.md §4). Levels 1–30 done, 31–100 open; the main user has not judged the style yet.

## Phase 22 – Findings 7 (2027-01-01)

- [x] **T22.1** 24 little stories and their builder (`scripts/content/stories.txt`, `build_stories.py`)
- [x] **T22.2** `StoryRound` and the story screen with a word bank (R31.9); single sentences stay for beginners (R31.8)
- [x] **T22.3** Three ways to go on from a new word: "Weiter", "Kenne ich etwas", "Kenne ich gut" (R4.9)
- [x] **T22.4** Settings page "So funktioniert KoreKani" (R33)
- [x] **T22.5** Digits count as number words: "6" for "sechs" (R6.8)
- [x] **T22.6** Synonyms right after an answer: already built as T21.1 ("+ Synonym", R7.9), nothing to change

## Later (not v1, keep the architecture open for these)

- **L1 iCloud sync**: enable the CloudKit container for the SwiftData store (models are already compatible), move settings to `NSUbiquitousKeyValueStore`. Needs a paid Developer account and testing on real devices.
- **L2 Audio**: system voice built in Phase 11; pre-generated recordings later.
- **L3 Grammar items** (`kind: grammar`): particles and endings as their own items, unlocked per level, with cloze-style multiple choice in example sentences.
- **L4 Phrases** (`kind: phrase`, `requires` component items at stage ≥ 5).
- **L5 More languages**: English UI and content (`meanings.en`, String Catalog translation).
- **L6** iPad layout, Home Screen widget with the due count (vacation mode built in Phase 11).

---

## Decisions log

Agent: add a line whenever something wasn't specified and you chose an option.

| Date | Task | Decision | Reason |
|---|---|---|---|
| 2026-11-16 | Spec review | German typing starts at stage 4, not 5 (D§5, R5.3) | Otherwise the first typed answer comes after a 1-week gap, a miss falls back to tap modes, and levels unlock without typing |
| 2026-11-16 | Spec review | Content ships as a KoreanCore package resource, not in the app target (D§2, T0.3) | One copy only; `swift test` validates the files that ship, also on Linux |
| 2026-11-16 | Spec review | Launch reconciliation; orphaned progress rows are ignored, never deleted (D§4, R3.7) | App updates change the content; an ID may return or still be used by a newer version on another device |
| 2026-11-16 | Spec review | "Meanings overlap" = intersecting meaning keys, expansion included (D§7.1) | Plain normalization misses 나 / 저, which the tests for V7, distractors and `.otherItem` rely on |
| 2026-11-16 | Spec review | `AppSettings` over `UserDefaults` instead of `@AppStorage` in `AppModel` (D§4) | `@AppStorage` does not compile inside `@Observable` classes |
| 2026-11-16 | Spec review | Up to 7 daily reminders scheduled ahead instead of 1 (R9.2, D§9) | With 1, a single ignored reminder ends all reminders until the next launch |
| 2026-11-16 | Spec review | `AnswerTextField` switches the keyboard per facet and disables autocorrect (R10.3, R10.4) | Alternating German/Korean typing would need a manual keyboard switch per question |
| 2026-11-16 | Spec review | "Als richtig werten" only after typed answers (R5.11) | It exists for typos and unlisted synonyms; on multiple choice it would only be a skip button |
| 2026-11-16 | Spec review | "Wieder lernen" for harvested words (R7.5) | Without it a forgotten word could only come back through a full reset |
| 2026-11-16 | Spec review | Geerntet color is brown, not amber (D§3) | Amber is not a system color and sits too close to the orange of the Recall facet |
| 2026-11-16 | T0.1 | Hand-written `project.pbxproj` with file-system synchronized folders (`KoreKani/`, `KoreKaniTests/`, `KoreKaniUITests/`) instead of XcodeGen | XcodeGen has no Homebrew bottle for macOS 27; synchronized folders pick up new files without editing the project |
| 2026-11-16 | T5.2/T5.3 | `ProgressStore` gets the `Content` at init and reconciles with `reconcile(at:)` instead of `reconcile(content:at:)` | The store needs the content for every read (`allStates()` filters orphans, sorts by content order); passing it once avoids a second source of truth |
| 2026-11-16 | T6.2/T6.3/T6.5 | `RootView` owns all session presentation; screens start a session with `@Environment(\.startSession)` (`startSession(.lessons)` / `(.reviews)`) | One owner for the full-screen cover and the level-up sheet, so the sheet only shows when Home is really visible and never on top of a session |
| 2026-11-16 | Phase 6 | One String Catalog per feature (`Features/<Name>/<Name>.xcstrings`, keys prefixed by feature) plus shared `Localizable`; `scripts/check-strings.py` fails on missing or unused keys | Features were built in parallel without merge conflicts in one catalog; bare-key APIs read only `Localizable`, which the script catches |
| 2026-11-16 | T6.4 | A typo-correct answer (`correctWithTypo`) waits for "Weiter"; only a plain correct answer continues by itself after 0.6 s | The learner must be able to read the corrected spelling (R6.2) |
| 2026-11-16 | T6.4 | One-syllable words in tile mode still need "Prüfen" (4 tiles to pick from) | Same interaction for every tile question; a tap that submits at once would make a mis-tap a wrong answer |
| 2026-11-16 | T6.3 | The lesson closes straight after the last quiz answer (no lesson summary); Home shows the next step | The quiz is the check; a summary of "5 / 5 passed" adds a tap without information |
| 2026-11-16 | T7.2 | DEBUG launch argument `-uitest-reset` (`App/UITestLaunch.swift`): in-memory store, wiped `UserDefaults` suite, clock offset 0; multiple-choice options identified as right/other only under it | The walkthrough must start from a fresh install every run without touching the owner's simulator data, and must answer correctly without reading content |
| 2026-11-16 | T7.2 | `StageChip` is an `HStack`, not a `Label` | Inside a `List` a `Label` takes the list icon column and moves the row separator to the chip, seen in the walkthrough screenshots |
| 2026-11-16 | T6.4 | Correct answers that complete an item show the stage change (↑/↓ + stage); auto-continue 1.2 s when shown | Owner request; deviates from R5.5's ≤ 0.6 s. Down/unchanged moves use a gentle gray arrow (P5); a correct answer that leaves a facet open still says "Richtig!" |
| 2026-11-16 | T6.2 | Home stage groups expand to per-stage counts (Keimling I–IV, Pflanze I–II) on tap; the one-stage groups do not expand | Owner request |
| 2026-11-19 | T9 | Known/skipped words go to stage 9 "Geerntet" (no reviews); placement: 5 words per level, 4 right passes; "recent lessons" = lesson passed in the last 7 days | Owner choices for findings 2 |
| 2026-11-19 | T9.2 | Placement switches to typing after 3 right in a row and stays there; no requeue, no "Als richtig werten" | Simplest rule matching "after being right a few times"; a test that let you correct yourself would not measure |
| 2026-11-19 | T9.3 | Practice sessions are capped at 20 random words | Harvested words can be 200+; a practice round should stay short |
| 2026-11-19 | T9.1 | Skipped levels get no level-up sheet; only the level after them does | A sheet per skipped level would stack up to 10 sheets |
| 2026-11-19 | T10.1 | Word selection and order from the 국립국어원 learning vocabulary list (2003): A, then B, then C by frequency rank; one item per lexeme; source named in Settings → Über | A graded, frequency-ranked list of ~6000 words fits "about 5000, ordinary first"; KOGL Type 1 allows use with attribution |
| 2026-11-19 | T10.1 | The 200 curated v1 words keep ids and order and fill levels 1–6; v1 themes merged into new titles | Level 1 must have 30 words; ids never change |
| 2026-11-19 | T10.1 | New ids are generated by script (letter-by-letter romanization) and frozen in `level-plan.json` | Not learner-visible; a script is consistent, an AI drafter is not |
| 2026-11-19 | T10.3 | Placement search: jump 1, 2, 4, 8, …, last, then bisect to within 2 levels; jumped-over levels count as known | Level-by-level would need up to 500 questions to reach level 90 |
| 2026-11-19 | T10.2 | New word class `determiner` ("Begleiter") | 관형사 like 모든, 새 and counting forms 한, 두 fit no existing class |
| 2026-11-24 | T10.5 | One example per word; drafts by Sonnet, review by Opus per 10 levels; variant forms (재밌다, 이뤄지다, 머물다, 글쎄요, 애, 갖다, 땜, 인제, 무어) are `acceptedKorean` of their main word, not own items | Owner choice (one example); variants would only duplicate a word |
| 2026-11-24 | T10.5 | Korean dish names keep their German loanword spelling as meaning (Bibimbap, Tteokbokki) | They are the German words; other romanization stays out of learner-visible fields |
| 2026-12-16 | T11.1 | Pronunciation uses the system ko-KR voice (no recordings), passed via the environment, auto-play off by default, audio category `.playback` + duck others | No assets or licences needed; auto-play off avoids surprise sound in public; a tapped button should work in silent mode |
| 2026-12-16 | T11.2 | Vacation mode shifts all review times by the vacation length when it ends (no frozen clock); lessons are paused too | Simplest model that avoids a pile of reviews after a break; matches what learners know from WaniKani |
| 2026-12-16 | T11.2 | A word relearned ("Wieder lernen") during vacation is moved by the whole vacation length when it ends | Rare; tracking per-item vacation time would need a new field, `updatedAt` is also stamped by note edits |
| 2026-12-16 | T11.1 | Placement test also shows the speaker button and auto-plays after answers | Same `FeedbackView` everywhere; it is only after the answer, so it gives nothing away |
| 2026-12-16 | T12.2 | Auto-play default switched to on; Meaning prompts are spoken when shown, Recall answers only in the feedback | Owner wants shown words spoken (findings 3 #1); speaking a Recall answer early would give it away |
| 2026-12-16 | T12.3 | Speed mode toggle in the session top bar and in Settings; applies to every quiz incl. placement; typos still show feedback | Owner asked for a lightning icon in the flow; one rule everywhere; a typo answer should show the right spelling |
| 2026-12-16 | T12.3 | In speed mode a correctly answered Recall word is not spoken (no feedback is shown); the ⚡ choice applies from the next answer on | Follows R16.3 + R18.2; owner may want the word spoken anyway – ask after the device check |
| 2026-12-16 | T12.2 | No change for the reported keyboard lag: measured in the Simulator, auto-play makes no difference (0.77–0.98 s vs 0.77–0.93 s to keyboard); the first keyboard per launch is ~0.4 s slower, a Simulator effect | Owner report from Simulator testing; re-check on a device |
| 2026-12-17 | T13.1 | Big-pile hint from 100 due reviews; it replaces the R2.6 hint | One gentle hint at a time; 100 is about three sessions of 30 |
| 2026-12-17 | T13.3 | The jump to the current level is done once per launch (flag in `AppModel`) and places the level header in view, not at the very top | `.top` hid the header under the iOS 26 navigation bar |
| 2026-12-17 | R20 | Lern-Sperre specified as planned: Screen Time API (FamilyControls individual), goal = 20 reviews / all due / one lesson, emergency password unlocks for 1 hour | Feasible only with a paid developer account; a self-commitment iOS always lets the user end; a small daily goal keeps it from feeling like a punishment |
| 2026-12-17 | R21 | Free Lern-Sperre light first: a Shortcuts action plus a personal automation that redirects chosen apps to KoreKani; same goal and emergency rules as R20 | Testable with free signing; answers whether a lock helps before paying for the Screen Time API |
| 2026-12-17 | T15.1 | `ReviewLog.isReview` (optional, set only by real review saves) in a new `SchemaV2` with a lightweight V1→V2 migration | Skip and review logs were identical; an optional field with no default keeps CloudKit compatibility; logs from before the update never count |
| 2026-12-17 | T15.1 | A met goal stays met until the next start time | Otherwise reviews falling due in the evening would bring the lock back after the learner did her part |
| 2026-12-17 | T15.2 | The Shortcuts action answers false when no model is available yet (fail open) | A broken lock must never trap the learner outside her apps |
| 2026-12-17 | T15.1 | Without a stored password the Lern-Sperre turns off with any input; the Keychain item is updated in place, never deleted before the new one is written | A backup restored onto a new iPhone brings the settings back but not the device-only Keychain item; nobody could turn the lock off otherwise |
| 2026-12-17 | T12.1 | Root cause of the practice crash: "No Observable object of type AppModel found" while SwiftUI built a `fullScreenCover`'s hosting controller (seen in an Xcode log on "My Mac"). Every presented sheet/cover now gets `.environment(model)` explicitly | The inherited environment can arrive after the first read; passing it is harmless where not needed |
| 2026-12-17 | – | App version 0.2.0 (build 1), raised from 0.1.0 | First install on the learner's phone; makes it possible to tell later which build she has |
| 2026-12-17 | T16.1 | Default design Garten; all five mockup designs selectable; a separate "Koreanische Schrift" setting, default the iPhone's own Korean font | Owner choice: Garten as the look, but its rounded Korean mockup font (Jua) is not clear enough as a default |
| 2026-12-17 | T16.1 | Serif Korean font is Nanum Myeongjo, not Gowun Batang (mockup) | Gowun Batang adds 16.6 MB for two weights, Nanum Myeongjo 6.1 MB; all bundled fonts together ~10 MB |
| 2026-12-17 | T16.1 | The font setting changes Korean text only; Latin text follows the design (system rounded/serif/default) | The complaint was about the Korean font; system Latin fonts need no bundling |
| 2026-12-17 | T16.1 | Seoul bei Nacht is always dark | It is the night design; a light variant would be another design |
| 2026-12-17 | T16.1 | Separate `tint` token for tappable text; `accent` only for fills | Pop's coral fails 4.5:1 as text (back buttons, Form buttons); review finding |
| 2026-12-17 | T16.1 | Window `overrideUserInterfaceStyle`/`tintColor` instead of `.preferredColorScheme` | Leaving Seoul bei Nacht could keep the window dark; SwiftUI `.tint` does not reach alerts |
| 2026-12-17 | T16.2 | Hanji and Taegeuk use ink as accent (Home due card black/ink) | With jade and blue they looked like Garten and stock iOS in the screenshots |
| 2026-12-17 | T16.3 | "Design & Schrift" is a ScrollView with themed cards, not a Form; Korean text sets `.fontDesign(nil)` (`hangulFont`) | A Form jumped to the top on every font change; a design's `.fontDesign` (even `.default`) made SwiftUI draw every bundled font as the system font (`KoreanFontRenderingTests` guards it) |
| 2026-12-18 | T0.4 | CI: the Linux `swift test` job runs on every push to main and on pull requests; the macOS app job only when started by hand with "app" ticked | The repository is private: macOS minutes count ten times against the free quota, Linux minutes are cheap |
| 2026-12-18 | T13.4 | Voices are read once off the main thread and cached; each word takes one draw from the injected generator | The voice lookup is slow IPC (it showed up in a lag log); randomness stays injectable for tests |
| 2026-12-18 | T13.4 | The iPhone 17 Simulator has one Korean voice (Yuna, female, super-compact); the male voice can only be checked on a device | Found with `speechVoices()` in a temporary test |
| 2026-12-18 | – | Xcode string extraction cannot follow a ternary inside `Text(…, tableName:)`; write two `Text` calls | Xcode filed two Quiz keys into Localizable.xcstrings without a translation |
| 2026-12-18 | T7.1 | Automated `performAccessibilityAudit` in UI tests; ignores only for system parts (keyboard, tab-bar blur, disabled button) and documented false positives, each matched narrowly with a reason | Keeps the audit useful as a regression check without silencing whole issue types |
| 2026-12-24 | T17.1 | Without speed mode a correct answer waits for "Weiter" instead of continuing after 0.6–1.2 s | Findings 4: "fast mode is off but it still goes fast"; the switch now makes a clear difference |
| 2026-12-24 | T17.1 | "Letzte 10" keeps the active window (max 10 items) and drops the unseen rest | The window holds exactly the half-answered words the owner wants to finish |
| 2026-12-24 | T17.1 | Eloquence voices get their gender from a name table | They report gender "unspecified" (checked with `speechVoices()` on macOS 27), so "Männlich" always fell back to Yuna |
| 2026-12-24 | T17.2 | "Geschafft" = every word at stage ≥ 5, not the unlock threshold | Every level below the current one has passed the threshold, so that mark would say nothing |
| 2026-12-24 | T17.3 | One freeze comes back every 7 days (not all three at once); practice counts for the streak | Reading of "refreshed every 7 days until 3/3"; on days with nothing due, practice is the only way to learn |
| 2026-12-27 | T18.2 | "Immer schreiben" keeps the facets: at stages 1–2 only the meaning is asked | The owner wants to write instead of choosing, not more questions per word |
| 2026-12-27 | T18.3 | "Als richtig werten" stays limited to typed answers, also in the placement test | A wrong tap is no unlisted synonym (R5.11); the test types after three right answers anyway |
| 2026-12-27 | T19.1 | "Hörfragen" is off by default; about half of the Meaning questions from stage 3 on | It makes reviews harder and needs sound, so nobody should be surprised by it; new words are read first |
| 2026-12-27 | T19.2 | Difficult = at least 2 wrong reviews and at least a third of all | One slip is no pattern, and the share lets a word leave the list once it goes well |
| 2026-12-27 | T19.2 | From "Fortschritt" difficult words can be practised while reviews are due (the Home card still waits) | The learner opens it on purpose, and practice changes nothing |
| 2026-12-27 | T19.3 | The backup leaves out settings and the Lern-Sperre | They are set again in a minute; the password must not lie in a file |
| 2026-12-30 | T20.1 | Four pastel designs (Kirschblüte, Seoul, Jeju, Busan), Kirschblüte is the default; whoever chose a design keeps it | Findings 6: blossom background, Korean sights, pastel colours, "new default"; the old five stay selectable |
| 2026-12-30 | T20.2 | The mascot is a flower crab called Kani | 꽃게 (crab) literally is "flower crab", which fits the blossoms; crabs walk sideways, like a progress bar; and "Kani" is in the app's name |
| 2026-12-30 | T20.3 | Sounds follow the silent switch, the pronunciation still does not | Clicks and chimes in a quiet room would annoy; the spoken word is the content |
| 2026-12-30 | T20.4 | Gap sentences are part of the normal reviews (on by default) and a game | The app teaches words, so the sentence is the setting of the word: same answer, same stages, no second learning system |
| 2026-12-30 | T20.5 | Games change no stages, but count for the streak and earn "Blüten" for a cherry tree | The owner's worry was both: spacing must stay, and playing must not feel pointless |
| 2026-12-30 | T20.5 | Games open after 10 reviews of the day or when nothing is due | Findings 6 asks for 10 "dry" words first; someone with 4 due words cannot do 10 |
| 2026-12-30 | T20.5 | "Auflösen" in Wortsalat before any word is found earns no "Blüte" and does not count for the streak | Otherwise two taps a day would keep the streak |
| 2026-12-30 | T20.4 | The filled gap sentence is laid out with `hidden()`, not with opacity 0 | At opacity 0 the answer was still in the accessibility tree (found by the audit); `testGapSentence` guards it |
| 2026-12-31 | T20.1 | Question card and feedback box have a solid base under their tint (`tintedBox`), the tile tray does not | On a small iPhone the drawn trees showed through behind "Leider falsch"; behind the tray a colour flashes on "nochmal versuchen", which a solid base would hide |
| 2026-12-31 | T21.1 | "Nochmal tippen" replaces "Als richtig werten" and can be used again and again; an unlisted meaning is added as a synonym instead | iPhone test: the owner doesn't want a wrong answer to count, only to type it again |
| 2026-12-31 | T21.1 | A new synonym also makes the wrong typed answer right that it matches | Otherwise the learner would add it and still be marked wrong for the same word |
| 2026-12-31 | T21.2 | Sounds play on a muted iPhone by default, with a switch (replaces T20.3's "follow the silent switch") | Owner request in the iPhone test; the switch is there for quiet rooms |
| 2026-12-31 | T21.3 | No bundled or online voice; the app shows how to load Apple's natural voices | They are free, work offline and sound like people; Apple gives apps no way to load them. A bundled speech model would add hundreds of MB and be a big project of its own |
| 2026-12-31 | T21.3 | "Abwechselnd" leaves out the Eloquence voices while there is a better female voice | The owner found the male voice "very robotic"; "Männlich" still offers it to whoever wants it |
| 2026-12-31 | T21.4 | The audit rule for the page "Natürliche Stimmen" ignores contrast for its heading and footer | Measured in the screenshot: at least 4.7:1 on every colour of the drawing; the audit is confused by the mix |
| 2026-12-31 | T21.5 | New sentences for levels 1–30 first, the word-by-word line only in levels 1–6 as before | Every learner meets these first, and the main user can judge the style before 3,600 more follow |
| 2027-01-01 | T22.2 | A story replaces the single sentences as soon as four of its words are learned; there is no choice between the two | Findings 7 asks for the longer text; a second game with nearly the same name would only confuse |
| 2027-01-01 | T22.2 | Extra words in the bank are nouns of a topic none of the gaps has | "Milch" next to a gap for "Kaffee" would fit as well and be marked wrong |
| 2027-01-01 | T22.2 | The story counts with "Prüfen", not with the summary | Whoever closes the game after seeing the result has played it |
| 2027-01-01 | T22.3 | A marked word is replaced by the next new one, so a lesson keeps its size | "It will not appear": someone who knows many words gets through them in one lesson instead of quizzing two words at a time |
| 2027-01-01 | T22.3 | The mark is saved with the next step and can be taken back until then; no question before it | A confirmation for every known word would be tiresome, and a harvested word never comes back by itself |
| 2027-01-01 | T22.3 | "Zurück" and "Weiter" stand side by side now | Two more buttons below each other would leave a small iPhone no room for the card |
| 2027-01-01 | T22.5 | "drei Tage" is no longer accepted as a typo of "zwei Tage" | Found while adding the digits: two letters were within the tolerance, but it is another number |
| 2027-01-01 | T22.5 | Digits count in German answers only; a Korean answer must still be written in Hangul | 6 can be 여섯 or 육, and writing the word is what the question asks for |
