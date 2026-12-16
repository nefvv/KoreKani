# Content pipeline (content v2: about 5000 words in 100 levels)

Spec: `specs/content.md` §5–6. Shipped content is generated; never edit
`Packages/KoreanCore/Sources/KoreanCore/Resources/content/` by hand any more.

```
source/nikl-learning-vocabulary-2003.tsv   word list (which words, which order)
plan_levels.py  → level-plan.json          level, id, Korean, word class of every word (frozen)
drafts/level-NN.json                       German meanings, notes, examples (written per level)
build_levels.py build <version>            → levels/*.json + manifest.json
swift test --filter ContentValidatorTests  (in Packages/KoreanCore) must be green
```

## Source and licence

Word selection and order: 국립국어원 (National Institute of Korean Language),
「한국어 학습용 어휘 목록」, May 2003, 5,965 entries graded A/B/C with a frequency rank.
Downloaded from https://www.korean.go.kr/front_eng/down/down_02V.do?etc_seq=70 (text file,
converted from CP949 to UTF-8; proper nouns have no rank and are skipped). Licence:
공공누리 (KOGL) Type 1 – free use including commercial use, **with the source named**. The app
names it in Settings → Über (`settings.about.wordSource`). Only the selection and order come from
the list; meanings, notes and examples are our own.

## Commands

```sh
python3 scripts/content/build_levels.py status        # drafted levels and what is missing
python3 scripts/content/build_levels.py slice 12      # the plan entries of level 12 (for drafting)
python3 scripts/content/build_levels.py build 0.4.0   # ship levels 1…k (all complete drafts)
cd Packages/KoreanCore && swift test --filter ContentValidatorTests
```

`level-plan.json` is frozen: ids never change once a level shipped. `plan_levels.py` refuses to
overwrite it.

## Drafting one level

Input: the output of `slice N` plus the ids/meanings of all shipped items (for overlaps).
Output: `drafts/level-NN.json`:

```json
{ "level": N, "title": { "de": "short German title of the level's main topics" },
  "items": [ { "id": "<from plan>", "kind": "word", "korean": "<from plan>",
               "wordClass": "<from plan; for 불/관 words choose the fitting class>",
               "meanings": { "de": { "primary": "…", "accepted": ["…"], "rejected": ["…"],
                                     "recallHint": "…", "note": "…" } },
               "examples": [ { "ko": "…", "translation": { "de": "…" } } ] } ],
  "dropped": [ { "id": "…", "reason": "…" } ] }
```

Rules (content.md §4 applies in full):

- Exactly one item per plan entry, same `id` and `korean`; the `hints` field of the slice
  (hanja or a usage like "~을 먹다") says **which** meaning of a homonym is meant.
- Drop an entry only when it is not teachable as a vocabulary word (pure grammar, or an
  alternative form of another item; then add it as `acceptedKorean` there). Give the reason.
- `primary`: short, the most common meaning. `accepted`: what a learner would naturally type;
  nothing that would be wrong in a typical context. Verbs as infinitive, adjectives "groß sein".
- `recallHint` whenever another item (any level) shares an accepted meaning; hints must differ
  and must not give away the Korean. Prefer keeping `accepted` narrow over adding hints.
- One example per word: polite 요-form, at most about 6 words, mostly words from the same or
  earlier levels, natural German translation.
- `note` only when it helps (politeness, typical use, a pitfall); one or two short sentences.
- No romanization in learner-visible fields.

After writing: `build`, run the validator, and fix every issue it reports. V7 issues may require a
`recallHint` on an item of an earlier level: edit that level's draft (never change ids).
