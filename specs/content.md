# Content

Content is bundled JSON, read-only at runtime, and versioned with the app. It exists in exactly one place: as a resource of the KoreanCore package, at `Packages/KoreanCore/Sources/KoreanCore/Resources/content/` (design §2). The app and the tests both read it from there. Until task T0.3 has moved them, the starting files sit in `content/` next to this spec.

An app update may add levels, add items to a level, or remove items. The app handles this at launch (requirements R3.7). The one thing an update must never do is change or reuse an existing `id`.

```
content/
├── manifest.json
└── levels/
    ├── level-01.json
    ├── level-02.json
    └── …
```

## 1. Files

**manifest.json**

```json
{
  "schemaVersion": 1,
  "contentVersion": "0.1.0",
  "defaultLocale": "de",
  "locales": ["de"],
  "levels": [
    { "number": 1, "file": "levels/level-01.json" }
  ]
}
```

**levels/level-NN.json**

```json
{
  "level": 1,
  "title": { "de": "Erste Wörter" },
  "items": [ /* ContentItem, in lesson order */ ]
}
```

## 2. Item fields

| Field | Type | Required | Meaning |
|---|---|---|---|
| `id` | string | ✓ | Stable forever. Format `w.<romanization>` (Revised Romanization, lowercase, no hyphens). On collision append `-2`, `-3`. **Never change or reuse an ID**, because progress is keyed by it. |
| `kind` | `word` \| `grammar` \| `phrase` | ✓ | v1: `word` only |
| `korean` | string | ✓ | Hangul only, NFC. Verbs/adjectives in dictionary form (가다, 크다). |
| `acceptedKorean` | [string] | – | Other accepted spellings or contractions (아니요 → 아뇨) |
| `wordClass` | enum | ✓ | `noun pronoun verb adjective adverb number determiner expression` (+ `particle ending` reserved). `determiner` ("Begleiter") is for 관형사 such as 모든, 새, 무슨 and the counting forms 한, 두, 세. |
| `meanings.<locale>.primary` | string | ✓ | Short main meaning, shown everywhere. Parentheses allowed for clarification: "Reis (gekocht)". |
| `meanings.<locale>.accepted` | [string] | ✓ | All accepted answers. The primary is accepted automatically, but list it anyway for readability. |
| `meanings.<locale>.rejected` | [string] | – | Close but wrong answers that typo tolerance must not accept |
| `meanings.<locale>.recallHint` | string | (✓) | Recall prompt. **Required** when another item in the content shares an accepted meaning (e.g. 나 / 저 → "ich (informell)" / "ich (höflich)"). |
| `meanings.<locale>.note` | string | – | One or two short sentences: usage, politeness, pitfalls |
| `examples` | [Example] | – | 0–2 examples |
| `examples[].ko` | string | ✓ | Small concrete scene in easy Korean (§4), polite 요-form by default |
| `examples[].translation.<locale>` | string | ✓ | Natural German |
| `examples[].literal.<locale>` | string | – | Word-by-word gloss, pieces joined with "-" |
| `requires` | [id] | – | Reserved for grammar/phrases (not used in v1) |
| `tags` | [string] | – | Topic tags, e.g. `food`, `family`, `greeting` |

## 3. Validation rules (`ContentValidator`, must pass in tests)

- **V1** `manifest.levels` numbers are 1…n without gaps, and every file exists.
- **V2** Each level has 20–60 items (`ContentValidator.levelSizeRange`; plan v2 uses 30 → 52).
- **V3** Item IDs are unique across all levels and match `^w\.[a-z]+(-[0-9]+)?$`.
- **V4** `korean` and `acceptedKorean` consist only of Hangul syllables and spaces, and are NFC.
- **V5** Every item has a meaning for every locale in `manifest.locales`.
- **V6** `primary` is non-empty. `accepted` is non-empty and contains no duplicates after normalization (each entry normalized as a whole, without the parenthesis expansion).
- **V7** If the **meaning keys** of two items overlap (design §7.1: expansion, then normalization, so "ich (höflich)" and "ich (informell)" overlap on "ich"), both have a `recallHint`, and the hints differ.
- **V8** No normalized `rejected` entry is one of the item's meaning keys.
- **V9** Every example has a translation for every locale.
- **V10** v1: every `kind` is `word`. `requires` is empty or missing.
- **V11** The same Korean form doesn't appear twice unless the IDs carry `-2` suffixes (homonyms).

## 4. Authoring rules

1. **Easy beats complete.** One clear main meaning per item. Rare meanings go out, or into `note`.
2. **German meanings:** nouns without articles ("Wasser", not "das Wasser"). Verbs as infinitive ("gehen"). Korean adjectives (descriptive verbs) as "groß sein", with "groß" also accepted.
3. **Accepted answers:** include common synonyms a learner would naturally type (Haus / Zuhause / Wohnung for 집). Don't include anything that would be wrong in a typical context.
4. **Examples:**
   - a small, concrete scene instead of a pattern sentence: "고양이가 제 우유를 마셨어요", not "우유를 마셔요". Some
     humour is welcome. No sentence twice. (Owner request after the iPhone test, 2026-12-31),
   - easy: 3 to 8 words, 10 at most, one or two short sentences, everyday vocabulary, simple endings,
   - the sentence helps to guess the word, because it is also shown with a gap (R28); so the word
     stands in it only once,
   - no Latin letters in the Korean sentence,
   - polite 요-form unless the item is informal (then mark it in the note),
   - the German translation is natural, not literal. Use `literal` for the gloss.
5. **Politeness:** when an item is only informal or only polite, say so in `note` and in `recallHint` if needed.
6. **Order inside a level:** lesson order. Put things that belong together next to each other (네 / 아니요; 나 / 저; 하나 / 둘 / 셋).
7. **No romanization** anywhere in learner-visible fields.

## 5. Level plan v2 (owner request, findings 2 #4): about 5000 words in 100 levels

Replaces plan v1 (10 themed levels of 20 words). The 200 curated v1 words keep their ids, text and
order and now fill levels 1–6.

- **Sizes:** 30 words at level 1, rising evenly to 52 at level 15, then 52 per level up to
  level 100: 5,035 words. A level may end a few words short when plan words are dropped (§6).
- **Which words, in which order:** the 국립국어원 「한국어 학습용 어휘 목록」 (2003, 5,965 entries,
  grades A/B/C with a frequency rank; KOGL Type 1, source named in the app's About section).
  After the curated words: grade A, then B, then C, each by frequency rank. One item per lexeme
  (headword + homonym number: 사과05 "Apfel" and 사과08 "Entschuldigung" are two items; 오늘 as
  noun and adverb is one). Auxiliary-verb rows and proper nouns are skipped. Grades end up at
  about A: levels 1–20, B: 21–60, C: 61–100; 749 rare C words stay in reserve for later levels.
- **Level titles:** levels are ordered by frequency, not by theme; each draft gets a short title
  naming its main topics.
- **ids:** taken from `scripts/content/level-plan.json`, generated once by
  `scripts/content/plan_levels.py` (letter-by-letter romanization, `-2`, `-3` for homonyms) and
  frozen there. v1 words keep their ids.
- **Performance:** the validator, multiple choice and the store were checked with 5,200 words
  (`ScaleTests`, `ScaleAppTests`).

## 6. Drafting workflow with AI

Content v2 is produced with the pipeline in `scripts/content/` (its README has the drafting rules
and the file format). The steps below still apply, with these changes: drafts go to
`scripts/content/drafts/level-NN.json`, and `build_levels.py build <version>` writes the level
files and the manifest. Never edit the shipped level files by hand.

1. Generate one level at a time (`build_levels.py slice N` gives its words).
2. Build, then run the `ContentValidator` tests (`swift test` in KoreanCore) and fix every failure.
3. Check by hand: are the meanings correct, natural German, and is the Korean spelling right? Ideally a native speaker looks over each level before release. Track this per level in the table below.
4. Bump `contentVersion` in the manifest.

**Prompt template**

```
You are writing vocabulary content for a Korean learning app for German speakers
who can read Hangul but are beginners.

Write level {N} "{title}" with exactly {count} items. Focus: {focus}.
Already used in earlier levels (do not repeat, may be used in examples): {list of korean words}

Output only JSON matching this structure: {paste the level-01.json structure and one item}
Rules:
- follow these authoring rules: {paste section 4}
- IDs: "w." + Revised Romanization, lowercase, no hyphens
- meanings in German ("de"); polite 요-form examples that show a small concrete scene (see 4.), natural German translation
- add "recallHint" when a German meaning is shared with another item (also with earlier levels)
- no romanization in any learner-visible field
```

**Review status**

| Level | Drafted | Validator | Checked by owner | Native speaker |
|---|---|---|---|---|
| 1–6 (the 200 v1 words, regrouped) | ✓ | ✓ | – | – |
| 7–100 (AI-drafted, AI-reviewed, 2026-11) | ✓ | ✓ | – | – |

Content 1.1.0 (2026-12-31): the example sentences of levels 1–30 (1,386 words) are rewritten in the new style
(`scripts/content/examples/`, AI-written); levels 31–100 still have the short ones of 1.0.0.

Content 1.0.0: 100 levels, 5016 words (19 plan words dropped as grammar or as alternative
forms, which became `acceptedKorean` of their main word). Drafted by Sonnet subagents, reviewed
level by level by Opus subagents (meanings, homonym senses, examples, hints). Not checked by a
native speaker; the owner spot-checks (T10.5).
