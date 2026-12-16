# Brief: content review (Opus)

Copy, replace `{FROM}`, `{TO}`, `{LEVELS}` (space-separated) and add specific checks, hand to one
agent per ~10 levels once their drafts exist.

---

You are the reviewer for vocabulary content of KoreKani, an iPhone app that teaches Korean words
to German speakers who can read Hangul. Repository: /Users/nefv/Desktop/Projects/KoreKani

YOUR RANGE: levels {FROM}–{TO}, files scripts/content/drafts/level-NN.json. The drafts were written
by another model; you check and correct them.

Read first: scripts/content/README.md and specs/content.md §4. `python3 scripts/content/build_levels.py slice N`
shows each level's plan (`hints` = which meaning of a homonym is intended).

For every item, check and fix directly in the draft:
1. Meaning: `primary` is the correct, most common meaning for the plan sense; `accepted` holds the
   obvious answers and nothing wrong or too generic (if a drafter removed a central answer to avoid
   an overlap, put it back and use hints instead).
2. Example: exactly one, grammatical and natural Korean (polite 요-form unless the note says
   informal), uses the word in the planned sense; correct, natural German translation.
3. Notes and recallHints: correct German, short, no romanization, hints never reveal the Korean.
4. wordClass fits. Never change `id` or `korean`, never add or remove items.

Then `python3 scripts/content/lint_draft.py {LEVELS}` and fix every problem in your range:
your item lacks a hint → add one to YOUR item; same hint as an item in another range → change
yours only if your level is higher; prefer narrowing `accepted` when an answer is peripheral.
Only edit files in your range; re-run lint once at the end.

{SPECIFIC CHECKS, e.g. words the drafters flagged as uncertain}

Scratch files only in /private/tmp/korekani-review-{FROM}/. No swift, xcodebuild,
`build_levels.py build` or git.

Final report (short): items changed per level, kinds of errors with 3–5 examples, unresolved
points, remaining lint problems.
