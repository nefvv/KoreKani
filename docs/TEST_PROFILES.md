# Test profiles (DEBUG)

Ready-made learner states to see how the app behaves for different learners: brand new, level 50,
four months without studying, and so on. They exist only in DEBUG builds (Xcode, Simulator, your
iPhone from Xcode), never in Release.

## The profiles

| id | Menu name | What it shows | What to try |
|---|---|---|---|
| `new` | Neu installiert | Fresh install: onboarding, level 1, nothing learned | Click through onboarding, do a first lesson |
| `firstWeek` | Erste Woche | 5 days in, about 60 % of level 1 learned, a few reviews due, keyboard hint not yet shown | Reviews and lessons side by side on Home; the Korean-keyboard hint |
| `levelUp` | Kurz vor dem Level-up | Level 3: 5 words due, the rest one step from the threshold | Answer 2 of the 5 correctly: level 4 opens with the level-up sheet |
| `waiting` | Alles erledigt | Learned through level 4, everything reviewed, nothing due | Home with only "next review at …" and the practice card |
| `steady` | Regelmäßig dabei | Level 12 after about 3 months, a normal day: some reviews, new lessons, reminders on | The everyday flow; combine with time travel (below) |
| `overloaded` | Zu viele Lektionen | Levels 5 and 6 crammed into the last 3 days | The "too many new words" hint and a long review queue |
| `comeback` | 4 Monate Pause | Learned through level 18, then 4 months nothing | Hundreds of due reviews; how a huge queue feels |
| `level50` | Level 50 | Level 50 after more than a year, over 1,000 harvested words | Word list performance, forecast, stage groups |
| `skipped` | Mit Vorwissen gestartet | Levels 1–15 skipped ("Vorwissen"), 16–17 learned, 3 words relearned | Harvested words, "Wieder lernen", mixed stages |
| `finished` | Alle 100 Level | All levels unlocked, level 100 almost done | The "Alle Level freigeschaltet" sheet, practice mode |

The numbers are tuned in `TestProfileTests` (`summary` prints one line per profile).

## Three ways to use them

1. **On the iPhone or in the Simulator:** Settings → Debug → Testprofile → tap a profile. The app
   switches at once and lands on Home. The choice is remembered, so the next launch loads the same
   profile again (freshly seeded). "Zurück zu meinen echten Daten" ends it; "Profil neu laden"
   starts the active profile from scratch.
2. **From the terminal:** `scripts/profile.sh list` shows the ids; `scripts/profile.sh level50`
   builds, installs and launches the app in the iPhone 17 simulator with that profile
   (`--no-build` skips the build).
3. **From Xcode:** Product → Scheme → Edit Scheme → Run → Arguments → add
   `-profile level50` to "Arguments Passed On Launch". The argument wins over the remembered choice
   and is not remembered. UI tests pass `-uitest-reset -profile <id>` (`TestProfileUITests`
   screenshots every profile).

An orange strip at the top ("Testprofil: …") shows that a profile is running.

## Real data is never touched

A profile runs on an in-memory progress store, a separate `UserDefaults` suite
(`de.korekani.testprofile`, wiped at every load) and a reminder scheduler that only records. Your
real progress, settings and notifications stay as they were. Time travel inside a profile is reset
at every load as well. Switching back loads the real store again.

## Tips

- The profiles are relative to "now" at launch (e.g. "5 days ago"), so they look the same every
  time you load them.
- Combine them with time travel (Debug → Zeitreise): `steady` plus "+7 Tage" shows what a week
  away does; `waiting` plus "+8 Stunden" brings the next reviews.
- `levelUp` is the quickest way to see the level-up sheet; `finished` for the completion sheet.

## Add a profile

1. Add a case to `TestProfile` (one `case` per line; `scripts/profile.sh list` reads them), its
   title and summary, and a seed (below).
2. Add `testprofiles.profile.<id>.title` and `.summary` to `TestProfiles.xcstrings`.
3. In `TestProfileSeeder.states(for:content:now:)` return a `Plan` for the generic simulation
   (start and stop day, days per level, target level, lesson fraction, accuracy, lateness) or
   build the states by hand like `levelUp` and `finished`.
4. Add expectations to `TestProfileTests` and a method to `TestProfileUITests`; run
   `scripts/check.sh full` and `python3 scripts/check-strings.py`.
