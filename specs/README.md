# KoreKani – Spec

A Korean vocabulary app for iPhone. Content is grouped into **levels** (like WaniKani). The learner **decides when to start new words**, and reviews come back on a **spaced-repetition** schedule.

**Target learner:** German speakers who can already read Hangul and know little to no Korean vocabulary.
**Core promise:** *Always obvious what to do next.* It should be as easy as possible to get started.

---

## How to use this spec (for the coding agent)

Read in this order:

1. `README.md` – principles, scope, constraints (this file)
2. `requirements.md` – what the app must do (EARS-style, IDs `R…`)
3. `design.md` – how it is built (architecture, data model, algorithms, screens)
4. `content.md` – content format, authoring rules, level plan
5. `tasks.md` – ordered implementation plan (IDs `T…`)

Working rules:

- Do the tasks in `tasks.md` in order, one task per change or commit. Tick the checkbox when its "Done when" criteria are met.
- Write tests first for everything in `KoreanCore`.
- Priority when things conflict: **requirements.md > design.md > tasks.md**. If something isn't specified, choose the simpler option and record it in the *Decisions log* at the bottom of `tasks.md`.
- Never hardcode vocabulary in Swift code. Content is data (JSON, see `content.md`).
- Never hardcode German UI text in views. All UI strings go into the String Catalog.

Repository layout:

```
<repo root>
├── specs/                   this spec: README, requirements, design, content, tasks
├── KoreKani.xcodeproj
├── KoreKani/                app target sources
├── KoreKaniTests/ · KoreKaniUITests/
└── Packages/KoreanCore/     logic and the bundled content
    └── Sources/KoreanCore/Resources/content/    the only copy of the content (after T0.3)
```

---

## Product principles

These hold for every screen and every decision.

| # | Principle | In practice |
|---|---|---|
| P1 | **One obvious next step** | Every screen has exactly one primary action. The Home screen always says what to do now. |
| P2 | **No setup hurdles** | No account, no login, no network. At most 3 onboarding screens, all skippable. Learning can start within 60 seconds of first launch. |
| P3 | **Small steps** | One item = one word. Never quiz something that hasn't been taught. Early stages use tap answers, not typing. |
| P4 | **Learner controls new content, app controls reviews** | Lessons only start when the learner taps them. Review timing comes from the SRS. |
| P5 | **Gentle, not punishing** | No streaks, no lives, no guilt-trip notifications. A mistake only lowers that item's stage. |
| P6 | **Always clear what is being asked** | Each question type has its own color and label ("Bedeutung?" vs. "Auf Koreanisch?"). |
| P7 | **German first, localizable everywhere** | v1 ships German only, but no code may assume a single language. |

---

## Engineering rules

- **Swift 6** (strict concurrency), **SwiftUI**, **Observation** (`@Observable`), **SwiftData**, **Swift Testing**, **Swift Charts**.
- **Minimum iOS 26**, iPhone only, portrait only. Use standard SwiftUI components so the system's current design (Liquid Glass) applies automatically. Don't build custom imitations of system chrome.
- **No third-party dependencies in v1.**
- All logic that doesn't need UI goes in the local Swift package **`KoreanCore`**, which imports **Foundation only**. That means `swift test` runs from the terminal or on Linux CI without the iOS Simulator.
- Time and randomness are injected (`Clock` protocol, `RandomNumberGenerator`). No direct `Date()` calls or unseeded `random` in KoreanCore.
- Persistence models must be **CloudKit-compatible from day one** (see design §4), even though sync isn't in v1.

---

## Constraints of the development setup

- Development machine: **MacBook Neo (A18 Pro, 8 GB RAM)**. Xcode runs on it but memory is tight:
  - Keep the project small and dependency-free. Install only **one** iOS Simulator runtime.
  - Prefer `swift test` in `KoreanCore` (lightweight) over full Xcode test runs during logic work.
  - Don't run Xcode, the Simulator and other heavy apps at the same time if avoidable.
  - Watch disk space: Xcode, simulator runtimes and DerivedData take tens of GB.
- **No physical iPhone available.** v1 therefore leaves out anything that needs on-device verification (iCloud sync, audio quality, push). Everything must be testable in the Simulator.
- A **DEBUG-only time-travel menu** is required (see R12), because SRS intervals are hours to months and must be testable in the Simulator.
- TestFlight or App Store distribution later requires a paid Apple Developer Program membership. Not needed for Simulator development.

---

## Scope

### In v1

- Words only (item kind `word`), levels 1–10 with about 20 words each
- Lessons (learner-started, batch size adjustable) and a lesson quiz
- Reviews with progressive answer modes: multiple choice → syllable tiles → typing
- SRS with 9 stages, level unlock at 90 %
- Home screen with one primary action, level progress, 24-hour forecast
- Word browser with search and detail page (own synonyms, own note)
- Settings, optional daily local reminder
- Local storage only (SwiftData), modeled for later CloudKit sync
- German UI and content

### Not in v1 (planned later, see `tasks.md` → "Later")

iCloud sync · audio/TTS · grammar items (particles, endings) · phrases · more UI/content languages · iPad · widgets · accounts · Android/web

---

## Open questions (agent: don't block on these, use the default)

| Question | Default until decided |
|---|---|
| Bundle identifier | `com.example.KoreKani` (placeholder, must change before TestFlight) |
| Romanization shown anywhere? | No. The learner reads Hangul. |
| Who proofreads content (native speaker)? | AI draft + human check by the owner, flagged in `content.md` |
| Stage names final? | Plant metaphor in design §3 |
