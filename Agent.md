# Agent.md — handover for the next agent

Read this first, then `specs/README.md` (reading order of the spec) and `docs/APP_CONVENTIONS.md`
(how app code is organised). State as of 2027-01-01. App version 0.2.0 (build 1).

## What this is

KoreKani: an iPhone app for German speakers who read Hangul to learn Korean vocabulary,
WaniKani-style (levels, learner-started lessons, spaced-repetition reviews). The spec in
`specs/` is the source of truth: `requirements.md` > `design.md` > `tasks.md` when they conflict.
Decisions where the spec was silent or was changed are logged at the bottom of `specs/tasks.md`;
add a row for every new one.

## Status

- `main` holds everything and is pushed to GitHub (`origin`, github.com/nefvv/KoreKani).
  Feature branches (`app-v1`, `app-v1-findings2`, `later-audio-vacation`) are merged; new work goes on a new branch.
  Ask the owner before pushing or merging (since 2026-12-30 they allow it without asking for finished, checked work).
- All v1 features are built: KoreanCore logic, persistence, Home, lessons, reviews, quiz
  components, Wörter tab, Settings + DEBUG menu, onboarding, reminders; plus findings 2:
  skipping known words ("Vorwissen"), placement test, practice mode, content v2 (100 levels,
  5,016 words). Every feature was built by one agent and reviewed by another.
- `README.md` has the project overview with progress charts (Mermaid); update its numbers when
  tests, tasks or content change.
- Phase 11 (2026-12-16, merged from `later-audio-vacation`, spec R16–R17, design §12, tasks T11):
  pronunciation with the system ko-KR voice (`Platform/Pronouncer.swift`, `SpeakButton`, environment
  `\.pronouncer`, auto-play setting off by default) and vacation mode (`AppModel.startVacation()` /
  `endVacation()` shifts all reviews via `shiftReviews(by:at:)`; Home card, Settings toggle).
  Built by two Sonnet agents in parallel, reviewed by Opus. Open: owner check on a device (voice,
  ducking, silent switch).
- Test profiles (2026-12-16, DEBUG, `Features/TestProfiles/`, `docs/TEST_PROFILES.md`): ten seeded
  learners (new, firstWeek, levelUp, waiting, steady, overloaded, comeback, level50, skipped,
  finished) on an in-memory store; Debug menu → Testprofile, `-profile <id>`, `scripts/profile.sh`.
  They found the slow launch at high levels (`reconcile` re-read all rows per level: 6.9 s → 0.5 s
  at level 100). Their three observations are
  fixed (Phase 13: big-pile hint R2.7, forecast text R2.8, Wörter list opens at the current level
  R7.8). Male/female voice (R19, T13.4) built 2026-12-18 (`VoicePicker`, `settings.voice`); device check open.
- Phase 12 (findings 3, spec R16.3 changed, R18, design §13, tasks T12): auto-play now on by
  default and speaks Meaning prompts when shown, Recall answers only in the feedback; speed mode
  (`settings.speedMode`, ⚡ in `SessionContainer`, `QuizSpeedMode` decision, `QuizSpeedToast`).
  Built by Sonnet, reviewed by Opus (3 fixes: no feedback flash in speed mode, first lesson-quiz prompt
  no longer cut off, launch-argument override of auto-play).
  Answer field enlarged (`.title2`, ≥ 64 pt scaled with Dynamic Type, `TypingFieldUITests` screenshots).
  Keyboard lag measured in the Simulator (UI test, autoplay on/off, ±0.1 s): no difference from speech;
  first keyboard per launch ~0.4 s slower = Simulator. Script kept out of the repo (8 min).
  Practice crash (#2): cause found in an Xcode log ("No Observable object of type AppModel found" while a
  `fullScreenCover` was built); presented content now gets the model explicitly – since Phase 16 via `.appEnvironment(model)` (RootView,
  Lern-Sperre sheets). Keep doing that for every new sheet/cover. Owner to confirm on a device.
- Phase 15 (2026-12-17, spec R21, design §15): Lern-Sperre light – Shortcuts action "Lern-Sperre aktiv?"
  (`Features/LearningLock/`, `LockGate`, `LearningLockActiveIntent` via `AppDependencyManager`), Settings
  section + guide (opens after setup), Home card with emergency hour, password hash in the Keychain.
  **`SchemaV2`** adds `ReviewLog.isReview` (lightweight V1→V2 migration, tested on a real V1 file): a
  build from before this change cannot open a migrated store any more (launch failure screen, no data
  loss). Known bypasses (accepted, it is a self-commitment): vacation mode, the DEBUG menu in Debug
  builds (install a Release build on the learner's phone), "Kenne ich" on due words.
- Phase 16 (2026-12-17, spec R22, design §16): five designs (Garten, then the default, Hanji, Seoul bei Nacht, Pop,
  Taegeuk; mockups in `docs/design-ideas/`) and a separate Korean-font setting (Standard default,
  Myeongjo, Jua, Do Hyeon, Black Han Sans; bundled OFL fonts in `Resources/Fonts/`, ~10 MB).
  `DesignSystem/Theme/` (`AppTheme`, `ThemeID`, `KoreanFont`, `.appEnvironment(model)`, `.themedScreen()`);
  Settings → Darstellung → "Design & Schrift" (`AppearanceView`). No fixed colours in feature views:
  read the theme; text on a see-through tint goes in `.tintedBox(_:cornerRadius:)`. `ThemeContrastTests` guard R22.3 contrast in light and dark for every design.
- Accessibility (2026-12-18): `KoreKaniUITests/AccessibilityAuditTests` runs Apple's accessibility audit on the
  main screens in all designs, dark mode and the largest text size. New screens: add them there; use
  `.themedSecondary()` for headers/footers/values on themed surfaces and `.legiblePickerStyle()` for pickers.
- Phase 17 (2026-12-24, findings 4, spec R5.5 changed, R5.12, R7.1/R7.8 changed, R10.5, R19.3, R23, R24, design §17;
  branch `findings-4`): a correct answer waits for "Weiter" unless speed mode is on; "Letzte 10"
  (`ReviewSession.wrapUp()`); "Immer Tastatur"; male voice via the Eloquence name table (`EloquenceVoice`: these
  voices report no gender; the Simulator has only Yuna, so check on a device); Wörter tab as a level grid
  (`BrowseGrid`); streak with freezes and "Fortschritt" (`KoreanCore/Stats`, `Features/Stats/`). The streak is
  replayed from the review logs, nothing is stored except practice days and past vacations (`AppSettings`).
  Built by three Sonnet agents, reviewed by Opus. Open: owner check on a device.
- Phase 18 (2026-12-27, findings 5, spec R5.13, R10.6, R14.3 changed, design §18; same branch): example sentence with
  the word in bold after a right answer (`ExampleHighlighter`, `KoreanText(emphasized:)`), "Immer schreiben"
  (`settings.alwaysWrite`: `typeMeaning` in the planner, `typed` in `LessonQuiz` and `PlacementTest`), "Als richtig
  werten" in the placement test and the typed lesson quiz.
- Phase 19 (2026-12-27, owner request, spec R15.1 changed, R25–R27, design §19–20; branch `progress-tools`): listening questions
  (`ReviewSession(listening:)`, `Question.isListening`, `ListeningPrompt`; setting "Hörfragen", off; `KoreanSound` leaves out
  words that sound alike), difficult words (`ItemState.isDifficult`, `PracticeKind.difficult`, `StatsDifficultCard`), backup as a
  JSON file (`ProgressBackup`, `BackupSection`, `AppModel.makeBackup()` / `restore(_:)`; a new stored field must be added there
  too). Checks for a person with an iPhone: `docs/IPHONE_CHECKLIST.md`.
- Phase 20 (2026-12-30, findings 6, spec R22.1/R22.7, R28–R32, design §21–23; branch `findings-6`): four pastel designs with
  drawn backdrops (`DesignSystem/Theme/PastelThemes.swift`, `Theme/Backdrops/`; `ThemeID.standard` = Kirschblüte), the mascot Kani
  (`MascotView(mood:size:)`, `ThemeProgressBar(mascot:)`), sounds and vibration (`Platform/Feedback.swift`: use
  `@Environment(\.feedbackPlayer)`, never `.sensoryFeedback`; files made by `scripts/sounds/make_sounds.py`), gap sentences
  (`ClozeSentence`, `Question.cloze`), the tab "Spiele" (`KoreanCore/Games`, `Features/Games`; games never touch stages) and
  settings by topic (`Features/Settings/Settings*View.swift`). Word topics for "Sortieren": `content/categories.json`
  (AI-assigned nouns; a new word is simply missing there until someone adds it). Built by Sonnet agents (artwork: Opus), reviewed by
  Opus. Open: owner check of sounds on a device.
- Phase 21 (2026-12-31, first test on a real iPhone 14 Pro Max, spec R5.11 changed, R7.9, R19.1/R19.4, R22.1/R22.4/R22.7, R29.4):
  "Nochmal tippen" replaces "Als richtig werten" (`retypeLast()`), "Synonym" after every answer (`addSynonym`, `AppModel.addSynonym`),
  sounds on a muted iPhone (`Platform/AudioSession.swift`: `AudioSessionControl.shared` is the only place that touches the audio
  session), "Natürliche Stimmen" (`VoiceGuideView`; iPhones without a downloaded voice only have a robotic male one), eight pastel
  designs (`PastelSeasonThemes.swift`), twelve fonts (33 MB). Example sentences are rewritten as small scenes: levels 1–30 are done,
  31–100 open; how to: `scripts/content/README.md` ("Rewriting example sentences"). Built inline, checked with tests and screenshots.
- Phase 22 (2027-01-01, findings 7, spec R31.8 changed, R31.9, design §23): "Lückentext" is a little story with several gaps and a word bank
  (`StoryRound`, `StoryGameView`, `FlowLayout`; 24 stories in `scripts/content/stories.txt`, built by `build_stories.py`); single sentences
  (`ClozeRound`) only while no story fits the learner's words. Also (R4.9, R6.8, R33, design §24): "Kenne ich etwas" / "Kenne ich
  gut" on lesson cards (`LessonFlowModel.mark`, saved with the next step), digits as answers (`GermanNumbers`), the settings page
  "So funktioniert KoreKani" (`SystemGuideView`). Built inline.
- Tests: 521 in KoreanCore (`swift test`), 326 app unit tests, 75 UI tests (about 45 min) (end-to-end
  walkthrough + placement/practice/skip + one per test profile, with screenshots). `ScaleTests` / `ScaleAppTests` guard 5,000 words. Debug and Release build. `scripts/check-strings.py` clean.
- The owner runs the app in the Simulator and on a real iPhone (free Personal Team signing,
  bundle id `de.steven.KoreKani`; free signatures expire after 7 days, re-run from Xcode).
- Open tasks in `specs/tasks.md` are mostly the "Done when" checks that need a human or a real
  device: keyboard switching (T6.4/T6.10), notifications (T6.11), relaunch persistence
  (T6.6/T6.8/T6.9), accessibility pass (T7.1), archive (T7.3), performance (T7.4), CI (T0.4),
  owner spot-check of the vocabulary (T10.5; T8.1 is replaced by it).

## Machine and tools

- MacBook with 8 GB RAM, Xcode 27.2, iOS 27.2 SDK, simulator "iPhone 17". Never run two
  xcodebuilds at once; `scripts/build.sh` serialises them with a lock.
- **`scripts/check.sh quick|full|ui`** — the one command to see whether everything is green:
  strings, content lint, KoreanCore tests (quick, no simulator, ~1 min) + app unit tests (full,
  default) + UI tests (ui, coordinator only). Shares the build lock, so parallel agents queue.
- `scripts/build.sh build|release|test|uitest` — quiet build/test in the simulator.
- `scripts/profile.sh list|<id>` — launch the app in the simulator with a DEBUG test profile.
- `scripts/screenshots.sh <xcresult> <dir>` — export UI-test screenshots (+ 900 px copies).
  Agents can and should look at them (Read tool on the PNGs) to check UI changes themselves.
- `cd Packages/KoreanCore && swift test` — logic tests, no simulator needed (with other agents
  around, prefer `scripts/check.sh quick`: it takes the build lock).
- `python3 scripts/check-strings.py` — every UI string key exists in its catalog and vice versa.
- Simulator by hand: `xcrun simctl install booted <app>`, `xcrun simctl launch booted
  de.steven.KoreKani`, `xcrun simctl io booted screenshot x.png`.
- Korean keyboard in the Simulator (otherwise "Immer Tastatur" falls back to tiles): `xcrun simctl spawn <device>
  defaults write -g AppleKeyboards -array "de_DE@sw=QWERTZ;hw=Automatic" "ko_KR@sw=Korean;hw=Automatic" "emoji@sw=Emoji"`,
  the same with `AppleKeyboardsExpanded -int 1`, then restart the device. For a small screen: `xcrun simctl create <name>
  com.apple.CoreSimulator.SimDeviceType.iPhone-SE-3rd-generation`.
- Homebrew has no XcodeGen bottle for macOS 27; the project file is hand-written and uses
  file-system-synchronized folders, so new files under `KoreKani/`, `KoreKaniTests/`,
  `KoreKaniUITests/` are picked up automatically. Don't hand-edit `project.pbxproj` unless needed.
- Xcode rewrites `project.pbxproj` formatting and drops `"extractionState": "stale"` lines in
  `.xcstrings` when the owner opens the project; those diffs are harmless.

## Layout (short; details in docs/APP_CONVENTIONS.md)

- `Packages/KoreanCore/` — Foundation-only logic: content loading/validation, SRS, unlocking,
  answer checking (German typo tolerance, Hangul), quiz generation, `ReviewSession`, `LessonQuiz`.
  Content JSON lives only here: `Sources/KoreanCore/Resources/content/`.
- `KoreKani/App/` — `AppModel` (the `@Observable` composition root every view uses),
  `AppSettings`, `RootView` (owns lesson/review presentation via `@Environment(\.startSession)`),
  `UITestLaunch` (DEBUG `-uitest-reset` launch argument for a fresh-install state).
- `KoreKani/Persistence/` — SwiftData `SchemaV1` (CloudKit-compatible), `ProgressStore`.
- `KoreKani/Features/<Feature>/` — one folder and one String Catalog per feature.
- `KoreKani/DesignSystem/`, `KoreKani/Platform/` (notifications, keyboard, `AnswerTextField`).

## Rules that bit before

- Never read the system clock in app or core code (`Date()`, `.now`, relative date formats,
  `TimelineView`): time comes from `AppModel` / the injected `Clock`, so DEBUG time travel works.
- Randomness only through injected generators (tests use `SeededGenerator`).
- No German text in Swift: keys in the feature's `.xcstrings` (see the conventions doc for the
  `Toggle`/`Picker`/`.navigationTitle` table trap). Run `check-strings.py`.
- Korean text in a chosen font goes through `KoreanText` or `.hangulFont(...)`: a design's `.fontDesign`
  (even `.default`) otherwise makes SwiftUI draw bundled fonts as the system font.
- `QuestionView` is mounted once per quiz; never put `.id(question.id)` on it (keeps the keyboard
  up). Its contract is in its doc comment.
- Content: never edit the shipped level files; edit `scripts/content/drafts/` and run
  `scripts/content/build_levels.py build <version>`. Run the validator test (`swift test --filter ContentValidatorTests`); never
  change or reuse an item `id` (progress is keyed by it).
- Owner preferences: show diffs before changing Claude Code configuration; subagents get an
  explicit cheaper model (Sonnet to build, Opus to review), never inherit the main model.

## Working with several agents

Briefs to hand out (feature, code review, content drafting, content review) and how to plan a
parallel run: [`docs/agents/`](docs/agents/README.md). Agent types in `.claude/agents/`:
`korekani-worker` (Sonnet: features, drafting) and `korekani-reviewer` (Opus: reviews) – use them
as `subagent_type` so the model is set automatically. They are only offered when Claude Code was
started inside this repo; otherwise use `general-purpose` with `model` set explicitly. `CLAUDE.md` imports this file, so every
session in the repo reads it. Rules for every agent:

- **One owner per file.** Edit only the paths your brief names (ownership table in
  `docs/APP_CONVENTIONS.md`). Shared files – `App/`, `Persistence/`, `DesignSystem/`,
  `Platform/`, `Resources/Localizable.xcstrings`, `project.pbxproj`, `specs/`, `Agent.md`,
  `README.md`, `scripts/content/level-plan.json` – are changed by the coordinator; ask in your report.
- **Own scratch folder:** `/private/tmp/korekani-<task>/`. Never a shared one (`/private/tmp/kk`
  was overwritten by four agents at once), never scratch files in the repo.
- **One build at a time:** compile and test only through `scripts/check.sh` / `scripts/build.sh`
  (they queue on a lock). Only the coordinator runs UI tests or drives the simulator; an
  overloaded 8 GB Mac made every UI test time out after hours.
- **Survive interruptions:** usage limits and network errors stop agents mid-task. Write each
  file as soon as it is done, keep edits idempotent (a script that sets values, not one that
  appends), and re-read your files when resumed.
- **No git for subagents.** The coordinator commits once everything is integrated and checked.
- UI tests share `waitFor`/`tap`/`wait(for:)`/`scrollTo` from `KoreKaniUITests/UITestSupport.swift`; don't copy them into new test files.
- **Report** what changed, what you checked (commands + results), what is uncertain, and what you
  need outside your paths – short, no pasted files.
- **Coordinator:** pass a model explicitly (Sonnet builds/drafts, Opus reviews), at most ~20
  agents at once (Claude Code limit), integrate cross-cutting fixes yourself, run
  `scripts/check.sh ui`, update `README.md` numbers and this file, then commit.

## Owner feedback and backlog

The owner writes findings to `../KoreKani-human/` (`KoreKani-human-findings*.md`, `Findings7.md`, `Real-Iphone-Test.md`) (outside the repo; never edit them). Done so far:
stage change shown on correct answers (↑/↓ + stage), Home stage groups
expand to Keimling I–IV / Pflanze I–II. Simulator log noise ("cannot add handler…",
"System gesture gate timed out", and with speech: "Error fetching voices … Using fallback voices",
`EnhanceDialogueProcessor`, `LoudnessManager`, "AudioQueue underflow", `AddInstanceForFactory`,
`IOSurfaceClientSetSurfaceNotify`, `PointerUI`) is not from the app. The AVAudioSession
"UI unresponsiveness … main thread" warning was ours; activation now runs on a serial queue.

More log noise seen with findings 4, also not from the app: `AVAudioBuffer … mDataByteSize (0)`,
"unsafeForcedSync called from Swift Concurrent context", `UIKBDynamicRenderFactory`, `TUIPredictionViewCell`
constraints (the system keyboard), "variant selector cell index", `UAFAssetSetConsistencyToken`. Unexplained: one
"Charts: Custom UnitPoint … AxisValueLabel's anchor" line; our charts set no anchor.

Findings 2 (built 2026-11-19 on branch `app-v1-findings2`, spec R13–R15, design §11, tasks T9):
1. "Vorwissen" in Settings (own section before About): skip levels 1–n or single words ("Kenne ich").
2. Placement test (`KoreanCore/Quiz/PlacementTest`, `Features/Placement/`): from onboarding page 3
   (secondary action) and from "Vorwissen". 5 words per level, 4 right passes, typing after 3
   right in a row; applied only on "Übernehmen".
3. Practice ("Üben" card on Home when nothing is due): recent lessons (7 days) or harvested
   words, max 20, via `ReviewFlowView(practice:)`; nothing is saved.
Findings 2 #4 (content v2, about 5000 words): plan and pipeline in `scripts/content/` (README
there), spec content.md §5–6, tasks T10. All 100 levels are built (content 1.1.0, 5016 words, drafted and
AI-reviewed); the owner's spot-check is open (T10.5). The placement test now jumps and bisects (design §11).
Owner choices: known/skipped words go to stage 9 "Geerntet" (no reviews, "Wieder lernen" brings
them back). Open: T9.4 owner check on a device. Item 4 of findings 2 was empty.
