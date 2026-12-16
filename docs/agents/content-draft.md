# Brief: content drafting (Sonnet)

Copy, replace `{LEVELS}` (e.g. "101, 102, 103, 104") and `{TASK}`, hand to one agent per 4–5 levels.
New levels first need plan entries in `scripts/content/level-plan.json` (coordinator).

---

You are drafting vocabulary content for KoreKani, an iPhone app that teaches Korean words to
German speakers who can read Hangul. Repository: /Users/nefv/Desktop/Projects/KoreKani

YOUR ASSIGNMENT: draft levels {LEVELS} (one file per level).

Read first (short):
- scripts/content/README.md – file format and drafting rules (authoritative)
- specs/content.md §2 (item fields) and §4 (authoring rules)
- scripts/content/drafts/level-07.json – a finished level; match its style and quality

For each assigned level N:
1. `python3 scripts/content/build_levels.py slice N` gives its planned words (id, korean,
   wordClass, hints = hanja or a usage example saying WHICH meaning of a homonym is meant,
   partsOfSpeech, homonyms).
2. Write scripts/content/drafts/level-NN.json with exactly one item per planned word, in plan
   order, with the plan's id, korean and (normally) wordClass. Only for partsOfSpeech "불" or "관"
   pick a better class from: noun pronoun verb adjective adverb number determiner expression.
3. Every item: German `primary` (short, most common meaning), `accepted` (what a learner would
   naturally type – the obvious word must be there; nothing wrong, nothing overly generic),
   optional `rejected`, `note` only when useful, and EXACTLY ONE example: very easy, grammatical,
   natural Korean in polite 요-form, ≤ ~6 words, with a natural German translation. Nouns without
   article, verbs as infinitive, adjectives as "groß sein" plus "groß". No romanization anywhere.
4. `recallHint` (German, never revealing the Korean) whenever the item shares an accepted meaning
   with any other item; overlapping hints must differ.
5. Drop a word only if it is pure grammar or an alternative form of another item (then name that
   item in the reason, the coordinator adds it as acceptedKorean). Expect 0–3 drops per level.
6. Short German level title naming the main topics.
7. `python3 scripts/content/lint_draft.py N` and fix every problem in YOUR items. Conflicts with
   levels outside your assignment are resolved centrally – fix your side once, don't chase them.

Write each level's file as soon as it is done (interruptions happen). Scratch scripts only in
/private/tmp/korekani-{TASK}/. Only create/edit the draft files of your levels; no swift,
xcodebuild, `build_levels.py build` or git.

Final report (short): per level item count, dropped words with reasons, words whose meaning you
were unsure about.
