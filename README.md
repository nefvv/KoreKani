# KoreKani

A Korean vocabulary app for iPhone, made for German speakers who can already read Hangul. Words are grouped into levels, the learner decides when to start new ones, and reviews come back on a spaced-repetition schedule.

> **Status (December 2026):** feature-complete for v1 and running on a real iPhone.
> **5,016 words in 100 levels**, all automated checks green. New since v1: pronunciation
> (system Korean voice, spoken automatically), vacation mode, speed mode (⚡) and DEBUG test
> profiles for trying the app as different learners, 13 designs (Kirschblüte by default), the
> mascot Kani, sounds, four vocabulary games and a choice of Korean font. Open: checks that need a person
> or a device (keyboard switching, notifications, accessibility, a native check of the words)
> and the release preparation.

## Where to start

Working on the code (human or agent)? Start with [`Agent.md`](Agent.md): current state, tools, rules and backlog. Several agents at once: [`docs/agents/`](docs/agents/README.md). Is everything green? `scripts/check.sh`.
Want to try the app as a beginner, a level-50 learner or someone back after 4 months? Load a test
profile (Debug builds only): [`docs/TEST_PROFILES.md`](docs/TEST_PROFILES.md).
Checking the app on a real iPhone? Go through [`docs/IPHONE_CHECKLIST.md`](docs/IPHONE_CHECKLIST.md).

The full spec is in [`specs/`](specs/). Begin with [`specs/README.md`](specs/README.md): it gives the reading order for the other documents and the working rules for implementing the app.

---

## Project overview

### At a glance

| | |
|---|---|
| Vocabulary | **5,016 words** in **100 levels**, every word with a German meaning and one example sentence (levels 1–30: rewritten as small scenes) |
| App version | **0.2.0** (build 1) |
| Content version | 1.1.0 (`Packages/KoreanCore/Sources/KoreanCore/Resources/content/`) |
| Logic tests (KoreanCore, `swift test`) | **521** ✅ |
| App unit tests | **326** ✅ |
| UI tests (Simulator, end-to-end, accessibility audit) | **75** ✅ |
| Builds | Debug ✅ · Release ✅ |
| Platform | iPhone, iOS 26+, Swift 6, SwiftUI, SwiftData — no third-party dependencies |

### What the app can do

| Area | Status |
|---|---|
| Levels, lessons, lesson quiz | ✅ built |
| Reviews with spaced repetition (9 stages, Keimling → Geerntet) | ✅ built |
| Answer modes: multiple choice → syllable tiles → typing (German and Korean) | ✅ built |
| Home: next step, level progress, 24-hour forecast, stage groups, hints for many new words or a big review pile | ✅ built |
| Word browser: grid of levels (locked, in progress, done, harvested, "Du bist hier"), search, own synonyms and notes | ✅ built |
| Streak with 3 freezes, "Fortschritt" screen with activity and growth charts | ✅ built, owner check open |
| Settings, daily reminders, onboarding | ✅ built |
| Skipping known words and levels ("Vorwissen") | ✅ built |
| Placement test (jumps ahead, ~50 questions to reach level 90) | ✅ built |
| Practice mode for recent lessons and harvested words | ✅ built |
| Pronunciation: speaker button on cards, examples and feedback; shown words spoken automatically (can be turned off) | ✅ built, device check open |
| Vacation mode: pauses reviews, lessons and reminders, then shifts the schedule | ✅ built |
| Speed mode (⚡): correct answers continue at once with a floating stage notice; without it they wait for "Weiter" | ✅ built, owner check open |
| Example sentence with the word in bold after a right answer; "Immer schreiben": type every answer from the first quiz on; "Nochmal tippen" after a slip of the finger; own synonyms right after an answer | ✅ built, owner check open |
| New words you already know: "Kenne ich etwas" (starts as Pflanze) or "Kenne ich gut" (harvested) right on the lesson card, with "Rückgängig" | ✅ built, owner check open |
| "So funktioniert KoreKani" in the settings: the idea of spaced repetition and every stage in plain words | ✅ built, owner check open |
| "Letzte 10": ends a review with the words already begun; "Immer Tastatur": type every Korean answer | ✅ built, owner check open |
| Listening questions ("Hörfragen", off by default): some words are heard instead of read, "Wort zeigen" as a way out | ✅ built, device check open |
| Difficult words: the most missed words on "Fortschritt", with their own practice session | ✅ built |
| Backup: save the whole progress as a file (iCloud Drive) and load it again | ✅ built, device check open |
| Test profiles (DEBUG): 10 ready-made learners, from fresh install to level 100, plus time travel | ✅ built |
| Male and female Korean voice (alternating at random, or fixed in Settings → Stimme), always the best installed one; "Natürliche Stimmen" shows how to load better ones | ✅ built, device check open |
| 13 designs: eight pastel ones with a drawn background (Kirschblüte, Seoul, Jeju, Busan, Herbst, Winter, Boseong, Gyeongju) plus Garten, Hanji, Seoul bei Nacht, Pop, Taegeuk; twelve Korean fonts | ✅ built, owner check open |
| Mascot Kani, a flower crab: walks along the progress bar, sleeps on Home when nothing is due (can be turned off) | ✅ built, owner check open |
| Sounds and vibration for right, wrong, taps and finished sessions (each can be turned off), by default also on a muted iPhone | ✅ built, device check open |
| Gap sentences ("Lückensätze"): some Korean answers are asked inside the example sentence | ✅ built, owner check open |
| Tab "Spiele": Buchstabenrätsel, Wortsalat, Sortieren, Lückentext (24 little stories); open after 10 reviews a day, change no stages, collect "Blüten" | ✅ built, owner check open |
| Checks that need a person or a real device | 🟡 open (see below) |
| Lern-Sperre light: a Kurzbefehle automation sends chosen apps to KoreKani until the day's goal is met; emergency password | ✅ built, device check open |
| Lern-Sperre with the Screen Time API: real lock screen for all other apps (needs a paid developer account) | ⏳ planned (spec R20) |
| iCloud sync, recorded audio, grammar items, widgets | ⏳ later |

### Task progress by phase

Ticked tasks in [`specs/tasks.md`](specs/tasks.md). Most open UI tasks are built and tested; what
is missing is their "Done when" check on a device or by a person.

| Phase | Done | Progress |
|---|---:|---|
| 0 · Project setup | 4 / 5 | `████████░░` |
| 1 · Content model | 4 / 4 | `██████████` |
| 2 · SRS & unlocking | 4 / 4 | `██████████` |
| 3 · Answer checking | 4 / 4 | `██████████` |
| 4 · Quiz generation | 5 / 5 | `██████████` |
| 5 · Persistence & app core | 3 / 4 | `████████░░` |
| 6 · UI | 2 / 11 | `██░░░░░░░░` built, device checks open |
| 7 · Quality & release prep | 1 / 4 | `███░░░░░░░` |
| 8 · Content v1 | 0 / 1 | `░░░░░░░░░░` replaced by phase 10 |
| 9 · Skip, placement, practice | 3 / 4 | `████████░░` |
| 10 · Content v2 (5,000 words) | 4 / 5 | `████████░░` |
| 11 · Pronunciation, vacation mode | 0 / 2 | `░░░░░░░░░░` built, owner check open |
| 12 · Findings 3 (practice crash, speak shown words, speed mode) | 1 / 3 | `███░░░░░░░` crash fixed, device checks open |
| 13 · Test-profile observations, voices | 3 / 4 | `███████░░░` voices built, device check open |
| 14 · Lern-Sperre, Screen Time API | 0 / 4 | `░░░░░░░░░░` planned, needs a paid account |
| 15 · Lern-Sperre light (Kurzbefehle) | 0 / 3 | `░░░░░░░░░░` built, device check open |
| 16 · Designs and Korean font | 2 / 3 | `███████░░░` owner check on a device open |
| 17 · Findings 4 (grid, streak, charts, "Letzte 10", keyboard, male voice) | 3 / 4 | `████████░░` male voice needs a device check |
| 18 · Findings 5 (example sentence, "Immer schreiben", placement correction) | 3 / 3 | `██████████` |
| 19 · Listening questions, difficult words, backup, iPhone checklist | 2 / 4 | `█████░░░░░` built, device checks open |
| 20 · Findings 6 (pastel designs, Kani, sounds, gap sentences, games, settings by topic) | 5 / 6 | `████████░░` sounds need a device check |
| **Total** | **53 / 87** | `██████░░░░` |

```mermaid
pie showData
    title Tasks in specs/tasks.md
    "Done" : 53
    "Built, waiting for a device or human check" : 26
    "Open" : 8
```

---

## Vocabulary

### Words per level

Level 1 starts small with 30 words; the levels grow until level 15 and then stay at about 52
words each. A level unlocks when 90 % of its words are "known" (stage Pflanze or higher).

```mermaid
xychart-beta
    title "Words per level"
    x-axis "Level" 1 --> 100
    y-axis "Words" 0 --> 60
    bar [30,32,33,35,36,38,37,41,42,44,46,47,49,49,52,51,52,52,52,52,52,50,51,51,52,52,52,52,52,52,52,52,50,52,52,51,52,52,52,52,52,52,52,52,52,52,52,52,52,51,52,52,52,51,50,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,51,52,52,52,52,52,52,51,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,51,52]
```

### From everyday to advanced

Words come in order of usefulness: the 200 hand-written basics first, then the official learner
vocabulary list of the National Institute of Korean Language (국립국어원, 2003) by grade and
frequency.

| Levels | Grade | Character |
|---|---|---|
| 1–6 | basics | greetings, food, family, numbers, time, everyday verbs |
| 1–21 | **A** – beginner | the most frequent everyday words |
| 21–60 | **B** – intermediate | work, travel, feelings, society |
| 61–100 | **C** – advanced | abstract, formal and specialised words |

```mermaid
pie showData
    title Words by difficulty grade
    "A – beginner" : 899
    "B – intermediate" : 2039
    "C – advanced" : 2078
```

### Word classes

```mermaid
pie showData
    title Words by word class
    "Nouns" : 2986
    "Verbs" : 1184
    "Adverbs" : 347
    "Adjectives" : 321
    "Other (determiners, numbers, pronouns, expressions)" : 178
```

### How the words were made

1. **Selection and order:** 국립국어원 「한국어 학습용 어휘 목록」 (2003), licence KOGL Type 1 (the source is named in the app under Einstellungen → Über).
2. **Drafting:** German meanings, accepted answers, notes and one example sentence per word, written level by level by AI agents.
3. **Review:** every level checked by a second, stronger AI model (meanings, homonyms, example grammar); about 1,600 corrections.
4. **Validation:** an automatic validator (unique ids, Hangul only, no answer shared by two words without a distinguishing hint, …) must pass for every build.

Not yet done: a check by a native speaker. Pipeline and rules: [`scripts/content/README.md`](scripts/content/README.md).

---

## What's next

- [ ] Device checks: keyboard switching, notifications, relaunch persistence, accessibility pass
- [ ] Owner spot-check of the new vocabulary (levels 7–100)
- [ ] Owner check on a device: pronunciation, vacation mode, speed mode, the bigger answer field; keyboard
      lag and audio dropouts were measured as Simulator-only and should not appear on an iPhone
- [ ] Confirm on a device that the practice crash (findings 3 #2) is gone: the cause was a missing environment in presented screens
- [ ] Set up the Lern-Sperre light on a device (guide in Einstellungen → Lern-Sperre) and use it for a week
- [ ] Example sentences of levels 31–100 in the new style (levels 1–30 are done)
- [ ] Look at all 13 designs and the Korean fonts on the iPhone (Einstellungen → Design & Schrift); mockups in `docs/design-ideas/`
- [ ] Hear both Korean voices on the iPhone (Einstellungen → Ton & Vibration; load the natural male voice "Minsu" as shown under "Natürliche Stimmen")
- [ ] Lern-Sperre (spec R20, Phase 14): first a paid Apple Developer account and a device test of the Screen Time API
- [ ] Release preparation: archive build, performance measurement (CI is set up: logic tests on every push; the app job runs by hand under Actions → CI → Run workflow)
- [ ] Later: iCloud sync, recorded audio, grammar items, widgets
