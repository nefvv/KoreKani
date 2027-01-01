# iPhone checklist

What automated tests can't check: sound, keyboards, notifications and how it feels. Tick a line when it
works, and write a short note next to it when it doesn't. The codes at the end are the tasks in
[`specs/tasks.md`](../specs/tasks.md) that the line closes.

You don't have to do it all at once. Parts 1 to 3 matter most and take about half an hour.

## Before you start

- Install the newest version from Xcode over the app you have. **Don't delete the app first:** that
  deletes your progress.
- Do part 1 first, so your progress is saved.
- "Profile: …" means: Einstellungen → Debug → Testprofile → choose that profile. It uses made-up data
  and never touches yours. Go back with "Zurück zu meinen echten Daten".

## 1. Save your progress (your own data)

- [ ] Einstellungen → Daten & Sicherung → "Fortschritt sichern", choose iCloud Drive. "Fortschritt gesichert."
      appears, and the file is in the Dateien app. (T19.3)
- [ ] Profile: Neu installiert, skip the introduction. Then "Sicherung laden" and choose that file. Your
      own words, streak and notes appear in the profile. Your real data is not changed by this. (T19.3)

## 2. Sound

Turn the volume up. Go back to your own data or use Profile: Regelmäßig dabei.

- [ ] Ton & Vibration → "Natürliche Stimmen": follow the three steps and load "Minsu". Back in KoreKani, the page
      shows Minsu under "Männlich", and he sounds like a person, not like a robot. (T21.3)
- [ ] Stimme → "Männlich": the speaker button on a word speaks with that voice. (T13.4, T17.1)
- [ ] Stimme → "Abwechselnd": over several words you hear both voices. (T13.4)
- [ ] The Korean sounds right to you, for words and for example sentences. (T11.1)
- [ ] With "Aussprache automatisch abspielen" on, "Bedeutung?" speaks the word at once, and "Auf
      Koreanisch?" only after your answer. With it off, nothing speaks by itself. (T12.2)
- [ ] Music from another app gets quieter while a word is spoken, then louder again. (T11.1)
- [x] The sounds play and sound good. (T20.3, iPhone test 2026-12-31)
- [ ] The spoken word starts after the chime, not on top of it. (T20.3)
- [ ] With the iPhone muted you still hear chimes and clicks. With "Auch bei stummem iPhone" off you don't, but
      the speaker button still speaks. (T21.2)
- [ ] Music from another app keeps playing when a chime sounds. (T20.3)
- [ ] Turn on "Hörfragen" and start "Wiederholen": some words are only spoken. You understand them well
      enough to answer, and "Wort zeigen" shows the word. (T19.1)

## 3. Keyboard and reviews

Have the German and the Korean keyboard installed. Profile: Regelmäßig dabei.

- [ ] Koreanische Eingabe → "Immer Tastatur", then "Wiederholen": the keyboard switches between German and
      Korean by itself. (T6.4)
- [ ] While typing there are no suggestions above the keyboard, and nothing is corrected. (T6.4)
- [ ] A correct answer waits for "Weiter". With the ⚡ button on, it goes on at once and a short notice
      shows the new stage. (T12.3)
- [ ] Give a wrong typed answer and tap "Nochmal tippen": the same question comes again, and the slip doesn't
      count. (T21.1)
- [ ] After an answer tap "Synonym" and add your own word: it counts as right from then on, and right away if you
      had just typed it. (T21.1)
- [ ] End a review early with X: the summary lists the words that moved up or down, and the words you
      finished are no longer due. (T6.5)
- [ ] Remove the Korean keyboard in the iOS settings and open the profile again: Korean answers use tiles.
      Add the keyboard again afterwards. (T6.10)

## 4. The rest of the app

- [ ] Profile: Neu installiert. The introduction has 3 pages, and after it "Neue Wörter lernen" works. (T6.9)
- [ ] Same profile, last page: "Ich kenne schon Wörter – Einstufungstest" gives a sensible result. (T9.4)
- [ ] Profile: Kurz vor dem Level-up. Answer the words correctly: "Level 4 freigeschaltet!" appears once. (T6.6)
- [ ] Profile: Alle 100 Level. The card "Üben" starts a practice session. (T9.4)
- [ ] Profile: Mit Vorwissen gestartet. Open a harvested word and tap "Wieder lernen": it is back at the first
      stage, with a review in about 4 hours. (T6.7)
- [ ] Add your own synonym to a word. It counts as right in the next typed question about that word. (T6.7)
- [ ] Profile: Regelmäßig dabei. Tap the streak card on Start: "Schwierige Wörter" lists words, and its button
      practises just these. (T19.2)
- [ ] Turn "Urlaubsmodus" on and off: while it is on, nothing is due. (T11.2)
- [ ] Look at all 13 designs and the 12 Korean fonts under "Design & Schrift", in light and dark mode. (T16.3, T20.1, T21.4)
- [ ] The example sentences of levels 1 to 30 are fun, easy to understand and sound natural. Best done with someone
      who speaks Korean well. (T21.5)
- [ ] Kani walks along the progress bar, hops after a right answer, and is not in the way. (T20.2)
- [ ] Profile: Alles erledigt. Play each of the four games once. They are fun, not too hard, and the cherry
      tree gets blossoms. (T20.5)
- [ ] Profile: Regelmäßig dabei. In "Wiederholen" some questions show a sentence with a gap. The sentence
      helps, and the text is easy to read with the keyboard open. (T20.4)
- [ ] "Lückentext": the little stories are fun, the right words are clear, and the text is easy to fill in. (T22.2)
- [ ] Start "Neue Wörter lernen" with your own data. "Kenne ich gut" and "Kenne ich etwas" take a word out of the
      lesson, "Rückgängig" brings it back. (T22.3)
- [ ] Einstellungen → "So funktioniert KoreKani" explains the stages so that someone new understands them. (T22.4)
- [ ] Answer a number word with digits, for example "6": it counts as right. (T22.5)
- [ ] You find every setting quickly in the new topics. (T20.6)
- [ ] With your own data: change a few settings, close the app completely and open it again. They are still
      set. (T6.8)

## 5. Over a few days (your own data)

- [ ] Turn on "Tägliche Erinnerung". When words are due, a notification comes at the chosen time with the
      right number of words. (T6.11)
- [ ] Einstellungen → Debug → "Geplante Erinnerungen" lists at most 7 entries. (T6.11)
- [ ] Set up the Lern-Sperre with "Einrichtung in Kurzbefehle": the action "Lern-Sperre aktiv?" is there, and a
      chosen app sends you to KoreKani until the day's goal is met. (T15.1, T15.2)
- [ ] Use the Lern-Sperre for a week. "Notfall-Entsperren" works with your password. (T15.3)
- [ ] Read through some words of different levels. The meanings and sentences are right. Best done with someone
      who speaks Korean well. (T10.5, T8.1)

## 6. VoiceOver (10 minutes)

Einstellungen (iOS) → Bedienungshilfen → VoiceOver. Tip: ask Siri to turn it on and off.

- [ ] In a review, every button has a sensible name, and Korean words are read in Korean. (T7.1)
- [ ] A listening question says "Was hörst du?" and doesn't show or spell the word. (T7.1, T19.1)

## 7. On the Mac, not on the phone

- [ ] GitHub → Actions: the newest run on `main` is green. (T0.4)
- [ ] Xcode → Product → Archive finishes without an error. (T7.3)
- [ ] Xcode previews in `DesignGallery.swift` look right in light, dark and large text. (T6.1)
- [ ] Simulator, Debug → "+8 Stunden" after a lesson: its words are due. (T5.4)
- [ ] Instruments: the app starts quickly, and the time is noted in the decisions log. (T7.4)
