# Requirements

Format: **EARS** ("WHEN <trigger>, THE app SHALL <response>"). Every requirement has an ID that `tasks.md` and tests refer to.
UI text in quotes is the German string as shown to the user. Each one is a String Catalog entry, not a hardcoded string.

Terms:
- **Item**: one learnable unit. In v1 always a word.
- **Stage**: SRS stage 0–9 of an item (design §3). 0 = ready for a lesson, 1–8 = in review, 9 = done ("Geerntet").
- **Known**: an item at stage ≥ 5.
- **Facet**: one direction of asking. **Meaning** (Korean → German) or **Recall** (German → Korean).

---

## R1 Onboarding

- **R1.1** WHEN the app launches for the first time, THE app SHALL show at most 3 onboarding screens:
  1. what the app does ("Lerne koreanische Wörter – Schritt für Schritt"),
  2. how it works (levels → lessons → reviews, one sentence each, with an illustration),
  3. a choice of lesson batch size (3/5/8/10, default 5) and an optional "Erinnerungen aktivieren" toggle.
- **R1.2** Every onboarding screen SHALL have a "Überspringen" action. Skipping applies the defaults.
- **R1.3** THE app SHALL NOT require an account, login or network connection at any time.
- **R1.4** WHEN onboarding ends, THE app SHALL show the Home screen with "Neue Wörter lernen" as the primary action.
- **R1.5** WHEN the reminder toggle is switched on in onboarding, THE app SHALL request notification permission at that moment, not before.

## R2 Home screen

- **R2.1** THE Home screen SHALL show exactly **one primary action**, chosen in this order:
  1. due reviews > 0 → "Wiederholen" with the count,
  2. else lesson-ready items > 0 → "Neue Wörter lernen" with the count,
  3. else a status card "Alles erledigt 🎉" with the time of the next review ("Nächste Wiederholung um 14:00"). If no further reviews exist, "Alles gelernt".
- **R2.2** WHEN reviews are due AND lesson-ready items exist, THE Home screen SHALL also show the lessons as a **secondary** (less prominent) button.
- **R2.3** THE Home screen SHALL show the current level and progress to the next level as "X von Y Wörtern gefestigt" with a progress bar, where Y is the unlock threshold (R3.3).
- **R2.4** THE Home screen SHALL show a review forecast for the next 24 hours, grouped by hour.
- **R2.5** THE Home screen SHALL show the number of items per stage group (design §3) with the group's icon and name.
- **R2.6** WHEN more than 50 items are in stages 1–4, THE Home screen SHALL show a gentle hint ("Du hast gerade viele neue Wörter – Wiederholen festigt sie."). Lessons SHALL NOT be blocked.
- **R2.7** WHEN 100 or more reviews are due, THE Home screen SHALL show, instead of the R2.6 hint, a gentle hint "Du hast {n} offene Wiederholungen. Arbeite sie in Etappen ab, bevor du neue Wörter lernst." Lessons SHALL NOT be blocked. Only one hint is shown at a time.
- **R2.8** WHEN reviews are due now AND none come due in the next 24 hours, THE forecast SHALL say "Jetzt fällig: {n} – in den nächsten 24 Stunden kommen keine weiteren dazu." instead of "Keine weiteren Wiederholungen in den nächsten 24 Stunden" (which stays for nothing due at all).

## R3 Levels & unlocking

- **R3.1** Content SHALL be organized in levels numbered from 1, each with 20–60 items (plan v2: 30 at level 1 rising to 52 from level 15 on, 100 levels, content.md §5).
- **R3.2** WHEN the app starts for the first time, THE app SHALL unlock level 1 and make all its items lesson-ready (stage 0).
- **R3.3** WHEN, in the highest unlocked level, at least `ceil(0.9 × itemCount)` items are known (stage ≥ 5), THE app SHALL unlock the next level, make its items lesson-ready, and show a level-up sheet exactly once.
- **R3.4** An unlocked level SHALL stay unlocked even if its items drop below stage 5 again.
- **R3.5** WHEN the last level has been reached and its threshold is met, THE app SHALL show "Du hast alle Level freigeschaltet" once instead of a level-up.
- **R3.6** Items of locked levels SHALL NOT appear in lessons, reviews or as multiple-choice distractors.
- **R3.7** WHEN the app launches, THE app SHALL bring stored progress in line with the bundled content before the first screen is shown (design §4), because an app update can change the content:
  - items added to an already unlocked level become lesson-ready (stage 0),
  - progress for items that no longer exist is ignored everywhere but not deleted,
  - the unlock rule (R3.3) is evaluated again, so a newly added level opens with a normal level-up sheet when the previous level's threshold is already met.

## R4 Lessons

- **R4.1** Lessons SHALL only start when the learner taps the lesson action. The app never starts them on its own.
- **R4.2** A lesson session SHALL take the next N lesson-ready items (N = batch size setting), ordered by level, then by their position in the content file.
- **R4.3** For each item THE app SHALL show a lesson card with:
  - the Korean word (large),
  - the primary German meaning,
  - other accepted meanings ("Auch: …"),
  - the word class ("Nomen", "Verb", …),
  - the optional note,
  - up to 2 example sentences with German translation, **collapsed** behind "Beispiel anzeigen".
- **R4.4** The learner SHALL move forward with "Weiter" or a swipe, and back with a swipe or "Zurück". A progress indicator ("2 / 5") SHALL be visible.
- **R4.5** WHEN the last card has been shown, THE app SHALL start a lesson quiz: every item once as a Meaning question in multiple-choice mode. A wrong answer puts that question back at the end of the queue.
- **R4.6** WHEN an item has been answered correctly in the lesson quiz, THE app SHALL move it to stage 1 and set its next review to 4 hours from now (rounded down to the full hour, design §3).
- **R4.7** WHEN the learner leaves a lesson early, items that already passed the quiz SHALL keep stage 1, and all others SHALL stay lesson-ready (stage 0). Nothing else is lost.
- **R4.8** Wrong answers in the lesson quiz SHALL NOT affect statistics or stages.
- **R4.9** (owner request, findings 7) On every lesson card the learner SHALL have three ways to go on: "Weiter" for a new word; "Kenne ich etwas", which starts the word at stage 5 ("Pflanze I", first question after a week); and "Kenne ich gut", which harvests it at once (R13.5). A marked word leaves the lesson and its quiz, and the next new word joins at the end, so the lesson keeps its size. A note says what happened and offers "Rückgängig" until the next step. Marking counts as no lesson (streak, statistics, Lern-Sperre).

## R5 Reviews

- **R5.1** An item is **due** WHEN its stage is 1–8 AND `nextReviewAt ≤ now`.
- **R5.2** A review session SHALL contain all items due at session start, in random order (design §6).
- **R5.3** Required facets and answer modes per stage SHALL follow design §5. Recall is not asked in stages 1–2. An item SHALL NOT reach stage 5 ("known") without its meaning having been typed correctly at least once (typing starts at stage 4).
- **R5.4** Each question SHALL clearly show which facet is asked, with its own color and label: "Bedeutung?" for Meaning, "Auf Koreanisch?" for Recall.
- **R5.5** WHEN an answer is correct, THE app SHALL show green feedback with success haptics and wait: it continues only on "Weiter", a tap on the banner or the return key. Only speed mode (R18) continues by itself. (Changed by findings 4; before: automatically after ≤ 0.6 s.)
- **R5.6** WHEN an answer is wrong, THE app SHALL show red feedback with error haptics, the correct answer, and the item's Korean word + primary meaning. It SHALL wait for "Weiter".
- **R5.7** WHEN an answer is wrong, the same question SHALL be asked again later in the same session until it's answered correctly.
- **R5.8** An item's result SHALL be determined when all its required facets have been answered correctly. It counts as **correct** only if no wrong answer was given for it in this session. Stage changes follow design §3.
- **R5.9** THE learner SHALL be able to end a session at any time ("Beenden"). Items with a determined result SHALL be saved immediately. Partly answered items SHALL stay unchanged and remain due.
- **R5.10** WHEN a session ends, THE app SHALL show a summary: number correct and wrong, plus a list of items that went up or down with their new stage group.
- **R5.11** WHEN the setting "„Nochmal tippen“ erlauben" is on (default on) and a **typed** answer (German or Korean typing mode) was wrong, THE app SHALL offer "Nochmal tippen". It takes the wrong answer back and asks the same question again with an empty field, as often as the learner wants. It SHALL NOT be offered after multiple-choice or syllable-tile answers: it exists for slips of the finger. (Changed by the iPhone test, 2026-12-31; before: "Als richtig werten" counted a wrong answer as right.)
- **R5.12** WHILE a review or practice session still has words that were not shown yet, its top bar SHALL offer "Letzte 10". It limits the session to the words already begun (at most 10), so each gets both its Korean and its German question; the words not shown yet stay due. The progress bar follows the shorter session. The button disappears once used or when no unseen words are left.
- **R5.13** WHEN an answer is accepted and its feedback is shown, THE app SHALL show an example sentence of the word with its translation and a speaker button; the word is in bold (nouns without their particle, verbs and adjectives in their inflected form). In speed mode there is no feedback and so no sentence. (Findings 5)

## R6 Answer checking

- **R6.1** German typed answers SHALL be accepted when they match any accepted meaning or a user synonym after normalization, or within typo tolerance (design §7.1).
- **R6.2** WHEN a typed German answer was accepted only through typo tolerance, THE app SHALL count it as correct and show "Kleiner Tippfehler – richtig: <meaning>".
- **R6.3** Answers on the item's `rejected` list SHALL always be wrong, even within typo tolerance.
- **R6.4** Korean typed answers SHALL be accepted only when they match the Korean form or an accepted Korean alternative exactly after normalization (design §7.2). There is no typo tolerance for Korean.
- **R6.5** WHEN the answer is in the wrong script (Hangul in a Meaning field, or Latin letters in a Recall field), THE app SHALL shake the input, show "Achte auf die Frage: <label>", and let the learner try again **without** counting it wrong.
- **R6.6** WHEN a Recall answer is the Korean form of a **different unlocked item** that shares a meaning with the asked one (e.g. 나 instead of 저 for "ich"), THE app SHALL shake, show "Auch richtig – gesucht ist aber: <recallHint>", and let the learner try again without counting it wrong.
- **R6.7** WHEN a wrong Korean answer differs only in single syllables, THE feedback SHALL highlight the differing syllables in the correct answer.
- **R6.8** (owner request, findings 7) Numbers in a German answer SHALL also count when written with digits: "6" for "sechs", "3 Tage" for "drei Tage", "10.000" for "zehntausend", "1." for "erste". Typo tolerance SHALL never turn one number into another ("drei Tage" is wrong for "zwei Tage").

## R7 Word browser & detail

- **R7.1** A tab "Wörter" SHALL show all levels as a grid of squares, grouped in tens ("Level 1–10"). Each square shows the level number, a status icon and its progress, never colour alone: **gesperrt** (lock), **in Arbeit** (open), **geschafft** (every word at stage ≥ 5), **geerntet** (every word at stage 9). The learner's current level (highest unlocked) is additionally marked "Du bist hier". Tapping an open square opens the level's words (Korean word, primary meaning, stage-group colour plus icon). Locked squares cannot be opened. (Changed by findings 4; before: one long list.)
- **R7.2** The list SHALL be searchable by Korean word or German meaning (normalized as in design §7.1).
- **R7.8** THE grid SHALL open scrolled to the learner's current level the first time it is shown after launch; afterwards it keeps the scroll position. While a search text is entered, the matching words are listed instead of the grid.
- **R7.3** The item detail SHALL show all lesson-card content plus: stage name, next review date and time, number of correct and wrong review results, the user's own synonyms (add/remove), and the user's own note (editable).
- **R7.4** User synonyms SHALL be used for Meaning answer checking (R6.1).
- **R7.9** After every answer in reviews, practice and the lesson quiz, right or wrong, THE feedback SHALL offer "Synonym": a small dialog that adds an own synonym to the word (after a wrong typed meaning it suggests what was typed). The synonym counts from then on. WHEN the wrong typed meaning is right with the new synonym, the answer SHALL become right. The placement test does not offer it. (iPhone test, 2026-12-31)
- **R7.5** WHEN an item is at stage 9 ("Geerntet"), THE item detail SHALL offer "Wieder lernen". After one confirmation the item returns to stage 1 with its next review in 4 hours, as after a lesson (design §3). Its statistics, synonyms and note are kept.

## R8 Settings

- **R8.1** A tab "Einstellungen" SHALL offer:
  - lesson batch size (3/5/8/10),
  - Korean answer input "Automatisch" / "Immer Silbenbausteine" (design §5),
  - "Antwort korrigieren erlauben" (on/off),
  - reminders on/off and time (default 18:00),
  - "Fortschritt zurücksetzen",
  - "Hörfragen" (R25) and "Sicherung" (R27),
  - "Vorwissen": skipping known words and the placement test (R13, R14),
  - an About section with app version and content version, and the source of the word list (content.md §5).
- **R8.2** WHEN "Fortschritt zurücksetzen" is chosen, THE app SHALL ask for confirmation twice. The first confirmation SHALL say that own synonyms and notes are deleted too ("Dein Fortschritt, deine eigenen Synonyme und Notizen werden gelöscht."). On confirmation it deletes all progress and returns to the first-launch state (onboarding not shown again). Settings are kept, and pending reminders are recalculated.

## R9 Reminders

- **R9.1** Reminders SHALL be **off by default**.
- **R9.2** WHEN reminders are on, THE app SHALL keep at most one pending local notification per day for the next 7 reminder times, each only if at least 1 review will be due by that time, with the count of reviews due by then. The text is neutral, e.g. "12 Wörter warten auf dich." No guilt wording. After 7 days without opening the app, no further reminders are sent.
- **R9.3** THE pending notifications SHALL be recalculated whenever progress changes, at launch, and when the app goes to the background.
- **R9.4** WHEN permission is denied, THE settings SHALL show a short hint with a button that opens the iOS Settings app.

## R10 Korean keyboard

- **R10.1** WHEN a Recall question would use typing mode and no Korean keyboard is active on the device, THE app SHALL use syllable-tile mode instead.
- **R10.2** In that case THE app SHALL show a one-time hint explaining how to add the Korean keyboard (Einstellungen → Allgemein → Tastatur → Tastaturen → Neue Tastatur → Koreanisch) and that tiles are used until then.
- **R10.5** Setting "Koreanische Eingabe": "Automatisch" (default: typing from stage 5), "Immer Silbenbausteine", "Immer Tastatur" (every Recall question is typed, from stage 3). WHEN "Immer Tastatur" is chosen and no Korean keyboard is active, the setting SHALL say how to add one, and tiles are used until then.
- **R10.6** Setting "Immer schreiben" (default off): Meaning is typed at every stage, including the lesson quiz and the placement test, and Recall as with "Immer Tastatur" (R10.5) unless "Immer Silbenbausteine" is chosen. Which facets a stage asks does not change. The typing rules of R6 and "Nochmal tippen" (R5.11) apply in the lesson quiz too. (Findings 5)
- **R10.3** WHEN a typing question appears, THE app SHALL switch the keyboard to fit the facet: a Korean keyboard for Recall, a non-Korean keyboard for Meaning (design §9). The learner SHALL NOT have to switch keyboards by hand between questions.
- **R10.4** Answer fields SHALL have autocorrection, autocapitalization, spell checking and predictive text switched off, so the system neither fixes nor suggests answers.

## R11 Non-functional

- **R11.1 Offline:** All features SHALL work without network access. The app SHALL make no network requests in v1.
- **R11.2 Privacy:** No analytics, no tracking, no third-party SDKs. The app SHALL include a privacy manifest declaring no data collection.
- **R11.3 Performance:** Content loading SHALL take < 200 ms, and the Home screen SHALL be interactive < 1 s after launch on a current iPhone (checked in the Simulator during development).
- **R11.4 Persistence:** Progress SHALL be stored locally with SwiftData in a CloudKit-compatible model (design §4). Every determined review or lesson result SHALL be saved immediately.
- **R11.5 Accessibility:**
  - Dynamic Type up to accessibility sizes,
  - full VoiceOver support, with Korean text tagged as Korean so VoiceOver pronounces it correctly,
  - stage groups and facets never shown by color alone (always icon/label too),
  - Reduce Motion respected (no shake animation; use a highlight instead).
- **R11.6 Localization:** All UI strings SHALL come from a String Catalog. Content meanings SHALL be stored per locale. Adding a language SHALL need only new translations, not changes to logic.
- **R11.7 Appearance:** Light and dark mode. Modern iOS look using system components and materials.
- **R11.8 Device:** iPhone only, portrait only, minimum iOS 26.

## R12 Developer tools (DEBUG builds only)

- **R12.1** DEBUG builds SHALL include a developer menu, opened via a hidden gesture or a "Debug" section in Settings, with:
  - time travel (+1 h, +8 h, +1 d, +7 d, reset to real time),
  - "Alle fälligen jetzt" (make all items in stages 1–8 due),
  - "Nächstes Level freischalten",
  - "Fortschritt zurücksetzen ohne Bestätigung".
- **R12.2** Time travel SHALL work through the injected `Clock` only. No other code path may read the system time directly.
- **R12.3** Release builds SHALL NOT contain the developer menu.

## R13 Skipping known words (owner request, findings 2 #1)

- **R13.1** Settings SHALL offer a screen "Vorwissen" in its own section at the end of the form (before About), with a footer that explains it is meant for learners who already know Korean words. It SHALL NOT appear on Home, in onboarding or in the word browser, so beginners don't stumble on it. Single new words can also be marked on their lesson card (R4.9).
- **R13.2** The screen SHALL explain in one short paragraph that skipped words count as harvested ("Geerntet"), are no longer asked in reviews, and can be brought back with "Wieder lernen" (R7.5).
- **R13.3** The screen SHALL list every level with how many of its words are harvested. A level's page SHALL offer "Level 1–n überspringen" (just "Level 1 überspringen" for level 1), which after one confirmation marks every word of levels 1 to n as known (R13.5).
- **R13.4** A level's page SHALL list its words. For each word of an unlocked level that is not harvested yet, it SHALL offer "Kenne ich", which marks that one word as known without a confirmation. Words of locked levels are listed without the action.
- **R13.5** Marking a word as known SHALL set it to stage 9 ("Geerntet") with no next review, from whatever stage it had. Its statistics, synonyms and note are kept. Skipped levels are unlocked without a level-up sheet; the unlock rule (R3.3) then runs, so the level after the skipped ones opens with a normal level-up sheet.

## R14 Placement test (owner request, findings 2 #2)

- **R14.1** The last onboarding page SHALL offer a secondary action "Ich kenne schon Wörter – Einstufungstest", which ends onboarding and starts the placement test. The "Vorwissen" screen (R13.1) SHALL offer "Einstufungstest starten" at any later time.
- **R14.2** The test SHALL probe single levels: per probe it asks 5 randomly chosen words of that level (all of them if the level has fewer) as Meaning questions. A probe is **passed** with 4 correct answers out of 5 and **failed** with 2 wrong ones; it ends as soon as one of them is reached. Which level comes next follows design §11: it jumps ahead (levels 1, 2, 4, 8, 16, … and the last level) while probes pass, then narrows down between the highest passed and the lowest failed level. With 100 levels it SHALL need at most about 60 questions; a learner who knows nothing is done after 2. Every level up to the highest passed one counts as passed, also levels that were jumped over.
- **R14.3** The test SHALL start in multiple-choice mode. After 3 correct answers in a row it SHALL switch to typing the German meaning for the rest of the test. Typo tolerance and the wrong-script retry apply as in reviews (R6.1–R6.3, R6.5). "Nochmal tippen" is offered after a wrong typed answer (R5.11). (Changed by findings 5 and the iPhone test.)
- **R14.4** The test SHALL end when the search is done (design §11), after passing the last level, or when the learner taps "X". It SHALL then show the result: the level the learner starts at, and how many words of the passed levels will be marked as known.
- **R14.5** Only after the learner confirms the result ("Übernehmen") SHALL the words of every passed level be marked as known (R13.5). "Verwerfen" changes nothing. When no level was passed, the result says the learner starts at level 1 and only offers "Fertig".
- **R14.6** Answers in the placement test SHALL NOT change stages or statistics of any word. Words of locked levels may appear in the test (as questions and distractors); this is the only exception to R3.6.

## R15 Practice mode (owner request, findings 2 #3)

- **R15.1** WHEN no reviews are due, THE Home screen SHALL show a card "Üben" below the primary card with up to three secondary buttons, each only when it has words:
  - "Letzte Lektionen üben" – words whose lesson was passed in the last 7 days and that are in stages 1–8,
  - "Schwierige Wörter üben" – the words of R26.1,
  - "Geerntete Wörter üben" – words at stage 9 (including skipped ones).
- **R15.2** A practice session SHALL ask up to 20 randomly chosen words of that set with the facets and answer modes of a review at the word's stage (design §5; harvested words use the stage 8 plan). It works like a review session (requeue after wrong answers, retries, "Als richtig werten").
- **R15.3** Practice SHALL NOT change stages, schedules, statistics or the level unlock, and SHALL NOT show stage changes after answers. Its summary SHALL show the ✓/✗ counts and say that stages stay unchanged ("Beim Üben bleiben die Stufen unverändert."), without the up/down lists.

## R16 Pronunciation (Later L2)

- **R16.1** WHERE the device has a Korean voice, a speaker button ("Aussprache anhören") SHALL appear next to the Korean word on lesson cards and in the word detail, and next to each shown example sentence. Tapping it SHALL speak that text with the system's Korean (ko-KR) voice. Without a Korean voice no speaker button is shown.
- **R16.2** After an answer in a review, the lesson quiz or practice, the feedback SHALL show the same speaker button for the item's Korean word.
- **R16.3** A setting "Aussprache automatisch abspielen" (default **on**, findings 3 #1) SHALL speak the Korean word as soon as it is shown: when a lesson card appears, when a question shows the Korean word as its prompt (Meaning questions), and when the feedback of a question that asked for the Korean word (Recall) appears. It SHALL NOT speak a Recall answer before it was answered. Its footer: "Spricht koreanische Wörter, sobald sie angezeigt werden. Aus: nur über das Lautsprecher-Symbol."
- **R16.4** Speaking new text SHALL stop the text being spoken; closing a lesson or review SHALL stop speech. Other audio (music, podcasts) SHALL be lowered while speaking, not stopped.

## R17 Vacation mode (Later L6)

- **R17.1** Settings SHALL have a toggle "Urlaubsmodus" with the footer "Pausiert Wiederholungen, Lektionen und Erinnerungen. Beim Beenden werden alle Wiederholungen um die Urlaubszeit verschoben."
- **R17.2** WHILE vacation mode is on, no item SHALL be due, no reviews or lessons SHALL be startable, and no reminders SHALL be scheduled. The Home screen SHALL show, instead of the primary card, forecast and practice card, a card "Urlaubsmodus" with "Seit {Datum}" and a button "Urlaubsmodus beenden". The Wörter tab and Settings work as usual.
- **R17.3** WHEN vacation mode is turned off, THE app SHALL move every scheduled review (items with a next review time) forward by the time vacation mode was on, then reschedule the reminders. Stages and statistics do not change.
- **R17.4** A progress reset (R8.2) SHALL turn vacation mode off without moving anything.

## R18 Speed mode (owner request, findings 3 #3)

- **R18.1** Every quiz session (lesson quiz, review, practice, placement) SHALL show a lightning button (SF Symbol `bolt` / `bolt.fill` when on, VoiceOver "Schnellmodus", value an/aus) in its top bar that turns speed mode on and off. The choice is kept (`settings.speedMode`, default off) and also offered in Settings as "Schnellmodus" with the footer "Richtige Antworten gehen sofort zur nächsten Frage."
- **R18.2** WHILE speed mode is on, a correct answer SHALL go to the next question at once, without the feedback screen. A small floating notice SHALL appear over the next question for about 1.5 s without blocking it:
  - "Richtig" with ↑ and the new stage in green when the word moved up,
  - "Richtig" with ↓ and the new stage in orange when it moved down because of an earlier mistake in this session,
  - "Richtig" alone when the stage does not change (another facet still open, lesson quiz, practice, placement).
  Icon and text, never color alone; VoiceOver announces the notice.
- **R18.3** Wrong answers, answers accepted with a typo, retries (wrong script, other word) and "Nochmal tippen" SHALL behave as without speed mode.

## R19 Male and female voice (owner request)

- **R19.1** WHERE the device has more than one Korean voice, pronunciation (R16) SHALL use a female or a male voice. Setting "Stimme" in Settings: "Abwechselnd" (default: each spoken word randomly uses the female or the male voice), "Weiblich", "Männlich". "Abwechselnd" SHALL leave out a male voice that sounds like a robot (Eloquence) while there is a better female one; "Männlich" still uses it.
- **R19.2** WHERE no male Korean voice is installed, the setting SHALL say how to add one (R19.4) and the app SHALL use the female voice.
- **R19.3** Voices that report no gender but are known by name (Eloquence: Eddy, Reed, Rocko, Grandpa male; Flo, Sandy, Shelley, Grandma female) SHALL count with that gender. A recorded voice of the same gender is always preferred.
- **R19.4** THE app SHALL always use the best installed voice of a gender (Premium, then Enhanced, then the simple one, then Eloquence). Settings → "Ton & Vibration" → "Natürliche Stimmen" SHALL show the voice in use for each gender with its quality and a listening sample, and explain step by step how to load a natural one (male: Minsu). iOS lets no app load voices or open that page of the iOS settings. (iPhone test, 2026-12-31)

## R20 Lern-Sperre: other apps locked until the day's Korean is done (owner request, planned)

Needs a paid Apple Developer Program membership (the Screen Time API is not available to free
Personal Teams) and a real iPhone. It is a self-commitment, not a parental control: iOS always
lets the learner end it in Einstellungen → Bildschirmzeit.

- **R20.1** Settings SHALL offer "Lern-Sperre" (default off). Turning it on SHALL ask for Screen Time permission (for this person, not a child), let the learner pick the apps that always work (system app picker, up to 50), set the daily lock time (default 06:00) and an emergency password (it may be set by someone else, e.g. a partner). KoreKani itself always works; phone and emergency calls are never blocked by iOS.
- **R20.2** Every day from the lock time, all other apps SHALL be locked until the day's goal is met. The lock screen SHALL say "Erst Koreanisch: Mach deine Wiederholungen in KoreKani." and its button SHALL send a notification that opens KoreKani (iOS does not let the lock screen open an app directly).
- **R20.3** The day's goal is met when, since the lock time, the learner has answered 20 reviews (or all that were due, if fewer) or, when no reviews were due, passed one lesson batch. WHEN neither reviews nor lessons are available, or vacation mode (R17) is on, there SHALL be no lock that day. Meeting the goal SHALL unlock at once.
- **R20.4** "Notfall-Entsperren" on the KoreKani Home screen (while locked) SHALL unlock everything for 1 hour after the emergency password is entered; then the lock returns until the goal is met. Settings SHALL show the number of emergency unlocks this week. Turning the Lern-Sperre off or changing its apps, time or password SHALL also require the password.
- **R20.5** Settings SHALL say plainly that the lock can be ended in iOS Einstellungen → Bildschirmzeit, and that iOS may keep some system apps (Telefon, Nachrichten) usable.

## R21 Lern-Sperre light via Kurzbefehle (owner request, free variant of R20)

Works with free signing: KoreKani provides a Shortcuts action, and a personal automation in the
Kurzbefehle app redirects chosen apps to KoreKani while the day's goal is open. The learner can
always switch the automation off; it is a self-commitment.

- **R21.1** Settings SHALL have a section "Lern-Sperre" (default off) with: the toggle, the daily start time (default 06:00), the emergency password (set when turning it on, entered twice, at least 4 characters), the number of emergency unlocks this week, a setup guide (R21.5) with a button that opens the Kurzbefehle app, and the note "Die Sperre wirkt nur über deine Kurzbefehle-Automation. Wenn du sie ausschaltest, ist die Sperre aus."
- **R21.2** KoreKani SHALL provide the Shortcuts action "Lern-Sperre aktiv?" that returns true exactly when: the Lern-Sperre is on, vacation mode is off, no emergency unlock is running, there is something to learn (reviews due or lessons ready), and the day's goal is not met. It runs without opening the app and answers within a second.
- **R21.3** The day starts at the most recent start time (before 06:00 the day that began yesterday at 06:00 still counts). The day's goal is met when, since the day started, the learner has completed 20 reviews; or completed at least one review and none are due any more; or, when no reviews are due, passed as many lessons as the lesson batch size (or all that were ready, if fewer). Skipped words ("Kenne ich", placement) and practice do not count. Once met, the goal SHALL stay met until the next start time, even if new reviews come due later that day.
- **R21.4** WHILE the Lern-Sperre is on and the goal is open, Home SHALL show a small card "Lern-Sperre aktiv – noch {n} Wiederholungen bis zum Tagesziel" (or "– eine Lektion bis zum Tagesziel") with a button "Notfall-Entsperren": after the correct password, R21.2 returns false for 1 hour. When the goal is met, the card says "Tagesziel erreicht – deine Apps sind frei." Turning the Lern-Sperre off, changing the start time or changing the password SHALL require the password.
- **R21.5** The setup guide SHALL explain, in German, the automation: Kurzbefehle → Automation → Neue Automation → App → choose the apps (e.g. Instagram, TikTok) → "Wird geöffnet" → "Sofort ausführen" → action "Lern-Sperre aktiv?" (KoreKani) → action "Wenn" (Ergebnis ist wahr) → "App öffnen: KoreKani".

## R22 Designs and Korean font (owner request, 2026-12-17)

- **R22.1** Settings SHALL offer "Design" with 13 designs: eight pastel ones, **Kirschblüte** (default), **Seoul**, **Jeju**, **Busan**, **Herbst**, **Winter**, **Boseong**, **Gyeongju**, and **Garten**, **Hanji**, **Seoul bei Nacht**, **Pop**, **Taegeuk** (mockups of these five in `docs/design-ideas/`). Each choice SHALL show a small preview and its name. A change SHALL apply at once to every screen, sheet and session. A learner who chose a design keeps it. (Changed 2026-12-30, findings 6: pastel designs and the new default; 2026-12-31, iPhone test: four more.)
- **R22.2** A design SHALL set: screen background, card surface and card style, accent and button style, text and secondary-text colours, right/wrong/warning colours, stage and facet colours, corner radius, and the style of Latin text (Garten and Pop rounded, Hanji serif, Seoul bei Nacht and Taegeuk default). The right-answer banner SHALL take the design's signature look (Garten green panel, Hanji red seal "정답", Seoul bei Nacht glowing "정답!", Pop colour block, Taegeuk blue line).
- **R22.3** Every design SHALL have a light and a dark variant that follow the system appearance; Seoul bei Nacht is always dark. All text SHALL keep a contrast of at least 4.5:1 (3:1 from 24 pt) against its background in both variants; colours that must be told apart SHALL also differ by icon or text, never colour alone.
- **R22.4** Settings SHALL offer "Koreanische Schrift", independent of the design: **Standard** (the iPhone's own Korean font, default), **Myeongjo** (serif, Nanum Myeongjo), **Rund** (Jua), **Schild** (Do Hyeon), **Kräftig** (Black Han Sans), **Sanft** (Gowun Dodum), **Knubbelig** (Dongle), **Schulheft** (Gaegu), **Handschrift** (Nanum Pen Script), **Herzchen** (Single Day), **Ladenschild** (Yeon Sung), **Pinsel** (East Sea Dokdo). Each choice SHALL show a sample in its font. The font SHALL apply to every Korean word on screen (prompts, tiles, options, word cards, lists, examples) and keep Dynamic Type scaling; the answer text field keeps the system font.
- **R22.5** System parts (tab bar, navigation bars, keyboard, alerts, switches, pickers) SHALL stay iOS-styled and take the design's accent colour.
- **R22.6** Bundled fonts SHALL be under the SIL Open Font License, with their licence texts in the app; if a font cannot be loaded, Korean text SHALL fall back to the Standard font.

- **R22.7** The pastel designs SHALL have a simple drawn picture behind the screen, made of flat pastel shapes: Kirschblüte blossoming branches and a few petals, Seoul the palace gate and the Namsan tower before hills, Jeju Hallasan, sea and tangerines, Busan the coloured houses of Gamcheon above the harbour, Herbst maples and a pavilion before mountains, Winter snowy hanok roofs, fermenting pots and a snowman, Boseong the green tea fields, Gyeongju the royal tombs, the Cheomseongdae observatory and paper lanterns. The picture SHALL stay behind cards and rows, be faint enough that R22.3 holds for text standing directly on it, stand still, and be hidden from VoiceOver. In dark mode it is an evening version.

## R23 Streak (owner request, findings 4)

- **R23.1** A calendar day is **active** when the learner answered at least one review, passed at least one lesson or finished a practice session. The streak is the number of active days in a row; today counts as soon as it is active, and a day that is not over yet never breaks it.
- **R23.2** The learner has up to 3 freezes and starts with 3. A missed day uses one freeze automatically: the streak survives but does not grow. Without a freeze the streak ends and starts again at the next active day. Missed days without a running streak use no freeze.
- **R23.3** WHILE fewer than 3 freezes are left, one SHALL come back every 7 days, counted from the day the first one was used (then from the last refill), until there are 3 again.
- **R23.4** Vacation days (R17) neither count nor cost a freeze.
- **R23.5** Home SHALL show the streak ("5 Tage in Folge"), the freezes left ("3 von 3") and, while today is not active and a streak runs, that learning today keeps it.
- **R23.6** A progress reset clears the streak and gives 3 freezes.

## R24 Fortschritt (owner request, findings 4)

- **R24.1** Home SHALL show how many words are finished ("gefestigt", stage ≥ 5) and how many of them are harvested (stage 9), and lead to the screen "Fortschritt".
- **R24.2** "Fortschritt" SHALL show the streak with the last 7 days, a bar chart of the activity per day (reviews and lessons, last 30 days) and a chart of the finished and harvested words over time (30 days, 90 days, all).
- **R24.3** The history comes from the stored review logs, so it covers the time before this version too. Charts have text alternatives for VoiceOver and a friendly empty state.

## R25 Listening questions (owner request, 2026-12-27)

- **R25.1** A listening question is a Meaning question whose Korean word is spoken instead of shown ("Was hörst du?"). The learner can hear it again as often as they like, and "Wort zeigen" shows the word without a penalty. It is answered and judged like any Meaning question; after the answer the word is shown.
- **R25.2** WHILE "Hörfragen" is on (default off) and the device has a Korean voice, reviews and practice SHALL ask about half of the Meaning questions this way, chosen at random, for words from stage 3 on. A question that is asked again after a wrong answer SHALL show the word.
- **R25.3** Words that sound like another unlocked word (낮/낫, 같이/가치, or the same spelling with another meaning) SHALL never be listening questions.
- **R25.4** A listening question speaks its word when it appears, whatever "Aussprache automatisch abspielen" says.

## R26 Difficult words (owner request, 2026-12-27)

- **R26.1** A word is **difficult** when it is in stages 1–8, was wrong in at least 2 reviews and in at least a third of all its reviews. It leaves the list by itself when it is answered right often enough or harvested.
- **R26.2** "Fortschritt" SHALL show the 5 words with the most wrong answers and how often each was wrong, lead to the full list and to each word's detail, and start a practice session (R15.2, R15.3) with difficult words only, also while reviews are due. Not on vacation. Without difficult words it says so.

## R27 Backup (owner request, 2026-12-27)

- **R27.1** Settings SHALL offer "Fortschritt sichern": the whole progress (stages, schedules, statistics, own synonyms and notes, history, streak days, vacations) as one file, saved where the learner chooses (iCloud Drive, "Auf meinem iPhone"). Settings and the Lern-Sperre password are not in it.
- **R27.2** "Sicherung laden" SHALL read and check the chosen file completely first. A file that is damaged, not from KoreKani or from a newer app version SHALL be refused with a plain message, and nothing changes.
- **R27.3** Before loading, THE app SHALL show the date of the backup and the number of learned words in it and now, and ask for confirmation. Loading replaces the whole progress; if it fails, the progress stays as it was.
- **R27.4** Settings SHALL show when the progress was last saved.

## R28 Gap sentences (owner request, findings 6)

- **R28.1** A gap sentence is a Recall question that also shows the word's example sentence with a gap where the word stands, and the translation of the sentence. The German prompt stays; the answer is the word itself, given and judged like any Recall answer. After the answer the gap is filled.
- **R28.2** WHILE "Lückensätze" is on (default on), reviews and practice SHALL ask about half of the Recall questions this way, chosen at random, for words from stage 3 on whose dictionary form stands in the sentence. Inflected words (놀랐어요) only appear in the game (R31.8).

## R29 Sounds and vibration (owner request, findings 6)

- **R29.1** A right answer SHALL play a short, pleasant rising chime, a wrong one a short, soft falling tone that is clearly different and not punishing; both with vibration. A finished session or game and a new level SHALL have their own short sound. Taps on answers, tiles and letters SHALL give a very quiet click and a light vibration.
- **R29.2** Sounds SHALL never stop music or a podcast, and not cover the spoken word: after an answer the pronunciation starts when the chime is over. In speed mode the right chime plays too.
- **R29.4** WHILE "Auch bei stummem iPhone" is on (default on), the sounds SHALL also play when the iPhone is muted, at the volume of the iPhone; when it is off they follow the silent switch. (iPhone test, 2026-12-31; before: they always followed it.)
- **R29.3** Settings SHALL offer "Töne" and "Vibration", both on by default. The sounds are made by a script in the repository, so they need no licence.

## R30 Mascot (owner request, findings 6)

- **R30.1** The mascot is **Kani**, a small pink flower crab (꽃게, "Blütenkrabbe") with a cherry blossom on its head. In lessons, reviews, practice, the placement test and games it SHALL stand at the end of the filled part of the progress bar and walk sideways along with it, hop after a right answer and look startled after a wrong one.
- **R30.2** Kani SHALL also appear where there is something to say: on Home (asleep when nothing is due), in the summaries, the level-up sheet, the games and the settings. It is never in the way of a control and never blames.
- **R30.3** Settings SHALL offer "Maskottchen zeigen" (default on). With Reduce Motion Kani changes its pose without moving. It is hidden from VoiceOver.

## R31 Games (owner request, findings 6)

- **R31.1** A tab "Spiele" SHALL offer four games built only from the learner's own learned words (stage 1–9): Buchstabenrätsel, Wortsalat, Sortieren, Lückentext.
- **R31.2** The games SHALL open each day after 10 reviews, or as soon as nothing is due; until then the tab says how many are left and leads to the reviews. With fewer than 10 learned words it says so and leads to the lessons.
- **R31.3** A game with too few suitable words SHALL say so instead of starting. A game lasts about 1–3 minutes, has no time limit, and can be left at any time.
- **R31.4** Games SHALL NOT change stages, schedules or statistics: the pauses between reviews are what makes words stick. Words that are due are used last, so a game does not give a review away.
- **R31.5** So that playing still counts: a finished game counts for the streak and earns 1–3 "Blüten". The total makes a cherry tree on the games screen blossom, step by step. "Blüten" are part of the backup and of "Fortschritt zurücksetzen".
- **R31.6** **Buchstabenrätsel**: guess a word of 4–6 letters (jamo as typed on the Korean keyboard, 학교 = ㅎㅏㄱㄱㅛ) in 6 tries; every try marks each letter as right place, wrong place or not in the word, by colour and symbol. The German meaning can be shown as a hint. **Wortsalat**: find 5–6 words in a grid of syllables, written to the right or downwards; the German meanings are the clues.
- **R31.7** **Sortieren**: put 10 words one after another into one of 2–3 topics (Tiere, Essen, Küche …); after a wrong choice the meaning and the right topic are shown.
- **R31.8** **Lückentext** for beginners: as long as no story (R31.9) has four words the learner knows, 8 sentences with a gap and their translation, four words to choose from, in the form they have in a sentence.
- **R31.9** **Lückentext** (owner request, findings 7): a little story of 7–9 lines with 4–6 gaps, all of them words the learner has learned, and one bank with these words plus up to two that fit nowhere. The learner fills the gaps in any order and can take a word back; the next empty gap is marked by itself. The translation is hidden until asked for. "Prüfen" opens once every gap is full and shows right and wrong gaps (by colour and symbol, a wrong one with the right word), the translation and the pronunciation of every line. Stories the learner has not played come first, then the ones played longest ago.

## R32 Settings by topic (owner request, findings 6)

- **R32.1** Settings SHALL open with a short list of topics, each with a coloured symbol, its name and a line that says what is inside or its current value: Lernen, Ton & Vibration, Design & Schrift, Erinnerungen & Pausen, Lern-Sperre, Daten & Sicherung, So funktioniert KoreKani (R33), Über KoreKani. Every setting that existed before SHALL still be there, at most one topic deep.

## R33 How it works (owner request, findings 7)

- **R33.1** The settings topic "So funktioniert KoreKani" SHALL explain in everyday German, without technical terms except the name SRS itself: why the pauses grow, what each stage (Neu, Keimling, Pflanze, Baum, Blüte, Geerntet) means and when its next question comes, what right and wrong answers do, when the next level opens, and what to do with words one already knows.
