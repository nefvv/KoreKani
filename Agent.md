# Agent.md — handover for the next agent

Read this first, then `specs/README.md` (reading order of the spec) and `docs/APP_CONVENTIONS.md`
(how app code is organised). State as of 2026-11-19.

## What this is

KoreKani: an iPhone app for German speakers who read Hangul to learn Korean vocabulary,
WaniKani-style (levels, learner-started lessons, spaced-repetition reviews). The spec in
`specs/` is the source of truth: `requirements.md` > `design.md` > `tasks.md` when they conflict.
Decisions where the spec was silent or was changed are logged at the bottom of `specs/tasks.md`;
add a row for every new one.

## Status

- Branch `app-v1`, local only (not pushed; `main` still holds only the spec). Ask the owner
  before pushing or merging.
- All v1 features are built: KoreanCore logic + 10 content levels (200 words), persistence,
  Home, lessons, reviews, quiz components, Wörter tab, Settings + DEBUG menu, onboarding,
  reminders. Every feature was built by one agent and reviewed by another.
- Tests: 403 in KoreanCore (`swift test`), 129 app unit tests, 3 UI tests (end-to-end
  walkthrough with screenshots). Debug and Release build. `scripts/check-strings.py` clean.
- The owner runs the app in the Simulator and on a real iPhone (free Personal Team signing,
  bundle id `de.steven.KoreKani`; free signatures expire after 7 days, re-run from Xcode).
- Open tasks in `specs/tasks.md` are mostly the "Done when" checks that need a human or a real
  device: keyboard switching (T6.4/T6.10), notifications (T6.11), relaunch persistence
  (T6.6/T6.8/T6.9), accessibility pass (T7.1), archive (T7.3), performance (T7.4), CI (T0.4),
  owner check of content levels 2–10 (T8.1, with open wording questions in `specs/content.md`).

## Machine and tools

- MacBook with 8 GB RAM, Xcode 27.2, iOS 27.2 SDK, simulator "iPhone 17". Never run two
  xcodebuilds at once; `scripts/build.sh` serialises them with a lock.
- `scripts/build.sh build|release|test|uitest` — quiet build/test in the simulator.
- `scripts/screenshots.sh <xcresult> <dir>` — export UI-test screenshots (+ 900 px copies).
  Agents can and should look at them (Read tool on the PNGs) to check UI changes themselves.
- `cd Packages/KoreanCore && swift test` — logic tests, no simulator needed.
- `python3 scripts/check-strings.py` — every UI string key exists in its catalog and vice versa.
- Simulator by hand: `xcrun simctl install booted <app>`, `xcrun simctl launch booted
  de.steven.KoreKani`, `xcrun simctl io booted screenshot x.png`.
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
- `QuestionView` is mounted once per quiz; never put `.id(question.id)` on it (keeps the keyboard
  up). Its contract is in its doc comment.
- Content edits: run the validator test (`swift test --filter ContentValidatorTests`); never
  change or reuse an item `id` (progress is keyed by it).
- Owner preferences: show diffs before changing Claude Code configuration; subagents get an
  explicit cheaper model (Sonnet to build, Opus to review), never inherit the main model.

## Owner feedback and backlog

The owner writes findings to `../KoreKani-human-findings*.md` (outside the repo). Done so far:
stage change shown on correct answers (↑/↓ + stage, 1.2 s auto-continue), Home stage groups
expand to Keimling I–IV / Pflanze I–II. Simulator log noise ("cannot add handler…",
"System gesture gate timed out") is not from the app.

Requested next (from `KoreKani-human-findings2.md`, not started, needs spec work first —
write requirements and design additions before code and confirm open choices with the owner):
1. Skip levels/words the learner already knows: a setting that is findable but not prominent.
2. Placement test that scores the learner to a level; words below it count as known and are not
   tested. Offered at the start and later in Settings. Starts as multiple choice and switches to
   typing the meaning after a few correct answers.
3. Study mode when no reviews are left: practise recent lessons again without changing stages,
   and practise harvested (fully learned) words.
Points to settle with the owner: which stage "known" words get (e.g. Pflanze I vs. Geerntet),
whether they still come back in reviews, and how the placement test decides the level.
