# Design

## 1. Architecture

```
KoreKani (iOS app target, SwiftUI)
├── App/            KoreKaniApp, AppModel (composition root), AppSettings, DebugMenu (#if DEBUG)
├── Features/
│   ├── Home/
│   ├── Lessons/    LessonFlowView, LessonCardView
│   ├── Quiz/       QuestionView, MultipleChoiceView, TypingView, SyllableTilesView, FeedbackView
│   ├── Reviews/    ReviewFlowView, ReviewSummaryView
│   ├── Browse/     WordListView, WordDetailView
│   ├── Settings/
│   └── Onboarding/
├── Persistence/    SwiftData models (versioned schema), ProgressStore
├── Platform/       NotificationScheduler, KeyboardDetector, AnswerTextField, Haptics
├── DesignSystem/   colors, StageGroupStyle, KoreanText, buttons, cards
└── Resources/      Localizable.xcstrings (no content files – they ship inside KoreanCore)
        │
        ▼ depends on
KoreanCore (local Swift package, imports Foundation only)
├── Content/   ContentManifest, Level, ContentItem, LocalizedMeaning, Example,
│              ContentLoader, ContentValidator
├── Resources/ content/ (manifest.json, levels/*.json) – the only copy of the content
├── SRS/       Stage, StageGroup, SRSEngine, ReviewForecast
├── Unlock/    LevelUnlocker
├── Quiz/      Facet, AnswerMode, FacetPlanner, DistractorPicker, TileGenerator,
│              ReviewSession, LessonQuiz
├── Answer/    GermanNormalizer, GermanAnswerChecker, KoreanAnswerChecker, Hangul, Levenshtein
└── Support/   Clock (protocol), SystemClock, FixedClock/OffsetClock, ItemState
```

**Rules**

- KoreanCore works on plain value types (`ItemState`, `ContentItem`). It knows nothing about SwiftData or SwiftUI.
- The app converts between SwiftData models and `ItemState` in `ProgressStore`.
- `AppModel` is `@Observable` and `@MainActor`. It owns `Content`, `ProgressStore`, `Clock` and `AppSettings` (§4), and exposes derived state to views: due count, lesson count, current level, forecast.
- Views get `AppModel` from the environment. Feature-level `@Observable` view models (e.g. `ReviewFlowModel`) wrap a KoreanCore session.

```swift
public protocol Clock: Sendable { func now() -> Date }
public struct SystemClock: Clock { public func now() -> Date { Date() } }
public final class OffsetClock: Clock, @unchecked Sendable {  // used by the DEBUG time travel
    public var offset: TimeInterval = 0
    public func now() -> Date { Date().addingTimeInterval(offset) }
}
```

## 2. Content model (KoreanCore)

Read-only and loaded at launch. Format details are in `content.md`.

**Where the files live.** The content folder exists exactly once: `Packages/KoreanCore/Sources/KoreanCore/Resources/content/`, declared in `Package.swift` as `resources: [.copy("Resources/content")]`. The app and the package tests both reach it through `Bundle.module`, so `swift test` (also on Linux CI) validates the very files that ship. The app target contains no content files.

```swift
public enum ContentLoader {
    public static var bundledBaseURL: URL { get }              // Bundle.module …/content
    public static func load(baseURL: URL) throws -> Content    // tests pass fixture folders here
}
```

```swift
public struct ContentManifest: Codable, Sendable {
    public let schemaVersion: Int          // 1
    public let contentVersion: String      // semver, e.g. "0.1.0"
    public let defaultLocale: String       // "de"
    public let locales: [String]           // ["de"]
    public let levels: [LevelRef]          // { number, file }
}

public struct Level: Codable, Sendable { public let level: Int; public let title: [String: String]; public let items: [ContentItem] }

public struct ContentItem: Codable, Sendable, Identifiable {
    public let id: String                  // stable forever, e.g. "w.mul"
    public let kind: ItemKind              // .word (v1); .grammar, .phrase reserved
    public let korean: String
    public let acceptedKorean: [String]?   // alternative spellings / contractions
    public let wordClass: WordClass
    public let meanings: [String: LocalizedMeaning]   // key = locale
    public let examples: [Example]?
    public let requires: [String]?         // item IDs; reserved for phrases/grammar
    public let tags: [String]?
}

public struct LocalizedMeaning: Codable, Sendable {
    public let primary: String
    public let accepted: [String]          // primary is accepted automatically
    public let rejected: [String]?
    public let recallHint: String?         // prompt shown for Recall questions
    public let note: String?
}

public struct Example: Codable, Sendable {
    public let ko: String
    public let translation: [String: String]
    public let literal: [String: String]?
}

public enum ItemKind: String, Codable, Sendable { case word, grammar, phrase }
public enum WordClass: String, Codable, Sendable {
    case noun, pronoun, verb, adjective, adverb, number, expression, particle, ending
}
```

**Locale resolution:** `Content.locale` = first device language that is in `manifest.locales`, else `defaultLocale`. All meaning access goes through `item.meaning(for: locale)`. In v1 this is always `de`.

## 3. SRS

### Stages

| Stage | Group (UI name) | Interval until next review | Icon (SF Symbol, verify availability) | Color |
|---|---|---|---|---|
| 0 | Neu | – (lesson-ready) | `sparkles` | gray |
| 1 | Keimling I | 4 h | `leaf` | mint |
| 2 | Keimling II | 8 h | `leaf` | mint |
| 3 | Keimling III | 23 h | `leaf` | mint |
| 4 | Keimling IV | 47 h | `leaf` | mint |
| 5 | Pflanze I | 167 h (≈ 1 week) | `leaf.fill` | green |
| 6 | Pflanze II | 335 h (≈ 2 weeks) | `leaf.fill` | green |
| 7 | Baum | 719 h (≈ 1 month) | `tree` | teal |
| 8 | Blüte | 2879 h (≈ 4 months) | `camera.macro` | pink |
| 9 | Geerntet | – (no more reviews) | `basket` | brown |

Groups: **Keimling** (1–4), **Pflanze** (5–6), **Baum** (7), **Blüte** (8), **Geerntet** (9). "Known" means stage ≥ 5.

### Scheduling

```
nextReviewAt = floorToHour(answeredAt) + interval(newStage)
```
Rounding down to the full hour groups reviews together into batches. Stage 9 has `nextReviewAt = nil` and sets `burnedAt`.

`floorToHour(t)` rounds the Unix time down to a multiple of 3600 s. It needs no calendar and equals the local full hour in every whole-hour time zone.

### Stage change after a determined review result

```
if incorrectAnswers == 0:
    newStage = min(9, stage + 1)
else:
    penalty  = stage >= 5 ? 2 : 1
    steps    = ceil(incorrectAnswers / 2)
    newStage = max(1, stage - steps * penalty)
```
`incorrectAnswers` = number of wrong answers across all facets of that item in the session, without answers taken back by "Nochmal tippen".

Required table tests (minimum):

| stage | wrong | → new |
|---|---|---|
| 1 | 0 | 2 |
| 8 | 0 | 9 |
| 1 | 1 | 1 |
| 3 | 1 | 2 |
| 4 | 3 | 2 |
| 5 | 1 | 3 |
| 6 | 2 | 4 |
| 8 | 4 | 4 |
| 5 | 5 | 1 |

### Relearning a harvested item (R7.5)

`relearn(itemID, at)` is allowed only at stage 9. It sets `stage = 1`, `nextReviewAt = floorToHour(at) + 4 h`, `burnedAt = nil`, and writes a `ReviewLog` (9 → 1, `incorrectAnswers = 0`). Statistics, synonyms and note are kept. Unlocked levels stay unlocked (R3.4).

### Level unlock (`LevelUnlocker`)

```
level L = highest unlocked level
threshold(L) = ceil(0.9 * itemCount(L))
if knownCount(L) >= threshold(L):
    if L+1 exists: unlock L+1, then repeat
    else:          L is complete → show "Du hast alle Level freigeschaltet" once (R3.5)
```
"Highest unlocked level" is the highest `LevelProgress.level` that exists in the current content. `itemCount` and `knownCount` always use the current content, so a content update can change a threshold; an unlocked level stays unlocked regardless (R3.4).

This is evaluated after every saved result **and at every launch** (§4 Launch reconciliation), so a level added by an app update opens as soon as the previous level's threshold is already met. It runs in a loop, so a DEBUG jump can unlock several levels at once. Unlocking creates a `LevelProgress` row and `ItemProgress` rows with stage 0 for all items of the new level.

**Sheets, each shown once.** Both flags live on `LevelProgress`, so they are removed by a reset and will sync later:

- Level-up sheet: when Home becomes visible and a row has `levelUpShown == false`, show the sheet for that level and set the flag. The level 1 row is created with `levelUpShown = true`.
- "Alle Level freigeschaltet": shown for the complete last level when its `completionShown == false`, then set. If a later content version adds a level, that level unlocks with a normal level-up sheet, and the new last level gets its own completion message.

### Forecast

`ReviewForecast.next24h(items, now)` returns 24 hourly buckets plus `dueNow`. Bucket *i* counts items with `nextReviewAt` in `[floorToHour(now) + i h, … + (i+1) h)`. Show bars in Swift Charts with cumulative labels.

## 4. Persistence (SwiftData, CloudKit-ready)

```swift
@Model final class ItemProgress {
    var itemID: String = ""
    var stage: Int = 0
    var unlockedAt: Date = Date.distantPast
    var startedAt: Date?          // lesson passed
    var nextReviewAt: Date?
    var burnedAt: Date?
    var correctResults: Int = 0
    var incorrectResults: Int = 0
    var userSynonyms: [String] = []
    var userNote: String = ""
    var updatedAt: Date = Date.distantPast
    init() {}
}

@Model final class LevelProgress {
    var level: Int = 0
    var unlockedAt: Date = Date.distantPast
    var levelUpShown: Bool = false
    var completionShown: Bool = false   // "Alle Level freigeschaltet" shown for this (last) level
    init() {}
}

@Model final class ReviewLog {
    var itemID: String = ""
    var reviewedAt: Date = Date.distantPast
    var fromStage: Int = 0
    var toStage: Int = 0
    var incorrectAnswers: Int = 0
    init() {}
}
```

**Versioned schema from the first build**, so later model changes (and the CloudKit switch) have a defined starting point:

```swift
enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [ItemProgress.self, LevelProgress.self, ReviewLog.self] }
}
enum KoreKaniMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
```
The `ModelContainer` is always created with `Schema(versionedSchema: SchemaV1.self)` and `migrationPlan: KoreKaniMigrationPlan.self`.

**CloudKit compatibility rules** (so sync can be switched on later without migrating data):

- every property has a default value or is optional,
- no `@Attribute(.unique)`,
- no required relationships (v1 has none),
- uniqueness of `itemID` / `level` is enforced in `ProgressStore`: fetch-or-create, plus a dedupe pass at launch that keeps the row with the higher stage, then the later `updatedAt`.

**What is not stored:** content (comes from the bundle), locked items (no row until unlocked).
### Launch reconciliation (R3.2, R3.7)

`ProgressStore.reconcile(content:at:)` runs at every launch before the first screen is shown. It is idempotent and brings stored progress in line with the bundled content, which may have changed through an app update:

```
1. dedupe ItemProgress by itemID and LevelProgress by level (rule above)
2. no LevelProgress row at all → unlock(level: 1)            // first launch, and after a reset
3. for every unlocked level that exists in content:
       create a stage-0 ItemProgress for each item without a row (unlockedAt = now)
4. run LevelUnlocker                                          // content may have gained a level
```

**Orphans.** A progress row whose `itemID` (or `level`) is not in the current content is never deleted: the ID may come back, and with sync a newer app version on another device may still use it. Instead `allStates()` returns only states whose item exists in the content, so orphans count nowhere (due count, known count, forecast, stage groups, notifications).

### Settings and one-time flags (`AppSettings`)

Settings live in `UserDefaults`. `@AppStorage` is **not** used inside `@Observable` classes: the `@Observable` macro turns stored properties into computed ones, so the property wrapper does not compile there. `AppSettings` is an `@Observable @MainActor` class over an injected `UserDefaults` (tests use `UserDefaults(suiteName:)`), with computed properties that report to the observation registrar:

```swift
@Observable @MainActor final class AppSettings {
    @ObservationIgnored private let defaults: UserDefaults
    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var lessonBatchSize: Int {
        get { access(keyPath: \.lessonBatchSize)
              return defaults.object(forKey: "settings.lessonBatchSize") as? Int ?? 5 }
        set { withMutation(keyPath: \.lessonBatchSize) { defaults.set(newValue, forKey: "settings.lessonBatchSize") } }
    }
    // same pattern for every key below
}
```

| Key | Type | Default | Used by |
|---|---|---|---|
| `settings.lessonBatchSize` | Int (3/5/8/10) | 5 | R4.2 |
| `settings.koreanInput` | String (`auto` / `tiles`) | `auto` | §5 |
| `settings.allowCorrection` | Bool | true | R5.11 |
| `settings.remindersEnabled` | Bool | false | R9 |
| `settings.reminderMinutes` | Int (minutes after midnight) | 1080 (18:00) | R9 |
| `state.onboardingDone` | Bool | false | R1 |
| `state.keyboardHintShown` | Bool | false | R10.2 |

Keys prefixed `settings.` can later move to `NSUbiquitousKeyValueStore`. Keys prefixed `state.` are one-time flags of this device. "Fortschritt zurücksetzen" (R8.2) changes neither group: settings stay as chosen and onboarding is not shown again.

**ProgressStore API (sketch)**

```swift
@MainActor protocol ProgressStoring {
    func reconcile(content: Content, at: Date)        // every launch, see Launch reconciliation
    func allStates() -> [ItemState]                   // only items that exist in the content
    func save(result: ItemResult, at: Date)           // applies SRSEngine, writes ReviewLog, runs LevelUnlocker
    func relearn(itemID: String, at: Date)            // stage 9 → 1 (§3)
    func markLevelUpShown(level: Int)
    func markCompletionShown(level: Int)
    func passLesson(itemID: String, at: Date)
    func unlock(level: Int, at: Date)
    func updateSynonyms(itemID: String, _ synonyms: [String])
    func updateNote(itemID: String, _ note: String)
    func resetAll()
}
```

## 5. Facets & answer modes

| Stage | Meaning (KO → DE) | Recall (DE → KO) |
|---|---|---|
| Lesson quiz | Multiple choice | – |
| 1–2 | Multiple choice | – |
| 3 | Multiple choice | Syllable tiles |
| 4 | Typing (German) | Syllable tiles |
| 5–8 | Typing (German) | Typing (Korean)¹ |

¹ Uses syllable tiles instead WHEN no Korean keyboard is active (R10) or the setting is "Immer Silbenbausteine".

**Why typing starts at stage 4.** A review at stage *S* comes after the interval of stage *S*. If typing started at stage 5, the first typed answer would come a full week after the last review, and a miss there drops the item to stage 3, back into tap modes that don't train what was missed. With typed Meaning at stage 4 the first typing test comes after 47 h, a miss costs one stage, and no item becomes "known" (stage 5, counts for the level unlock) without having been typed once.

`FacetPlanner.plan(stage:, koreanKeyboardAvailable:, preferTiles:) -> [(Facet, AnswerMode)]` is a pure function. Test it for every stage.

**Prompts**

- Meaning: shows `korean` large; label "Bedeutung?"; facet colour from the design (§16; was indigo).
- Recall: shows `recallHint ?? primary` large; label "Auf Koreanisch?"; facet colour from the design (§16; was orange).

### Multiple choice (`DistractorPicker`)

- 4 options: the correct one + 3 distractors, in random order.
- Distractor candidates are items of the same `kind` from **unlocked** levels, tried in this order until 3 are found:
  1. items already started (stage ≥ 1) or part of the current lesson batch, with the same `wordClass`,
  2. the same pool with any word class,
  3. items not yet started (stage 0) of unlocked levels.
- Exclude any candidate whose meaning keys overlap with the target's (§7.1), so 나 and 저 are never offered against each other.
- An option shows the candidate's **primary** meaning. No two options show the same text.
- Deterministic with an injected RNG (tests use a seeded generator).

### Syllable tiles (`TileGenerator`)

- A tile is `Tile { id: Int, syllable: Character }`. The `id` is what the UI selects and removes, never the character, because a word can contain the same syllable twice (바나나 has two 나 tiles).
- Tiles = the target's syllables **with their multiplicity** + distractor syllables, total `max(4, syllableCount + 3)`, shuffled with the injected RNG. Spaces in the Korean form are dropped and not counted.
- Distractor syllables come from other unlocked items' Korean forms, are not contained in the target, and are distinct from each other. Prefer syllables that share the initial or medial jamo with a target syllable (meaningful difficulty), otherwise any. If too few exist, use all there are.
- UI: tap a tile to append it to the answer row, tap a placed tile to remove it, "Prüfen" to submit. A 1-syllable word means picking 1 of 4 tiles.
- The answer is the placed tiles' syllables joined together, checked by `KoreanAnswerChecker` like a typed answer.

## 6. Review session (`ReviewSession`, state machine)

```
input: due items (ItemState + ContentItem), plan per item, rng
state: pending questions, active window (≤ 10 items), per-item record {required facets, answered, incorrect}
loop:
  pick a random unanswered question from the active window,
    preferring a different item than the last question if possible
  submit(answer) → CheckResult
    .correct / .correctWithTypo → facet answered
    .wrong                       → incorrect += 1; question requeued ≥ 3 questions later if possible
    .wrongScript / .otherItem    → no change, ask the same question again (retry)
  retypeLast() → only right after .wrong on a typing question (German or Korean typing, not
                 multiple choice or tiles): incorrect -= 1, remove the requeued copy, same question again
  addSynonym(synonym, acceptsLast) → counts from now on; a wrong typed meaning that is right with it
                 becomes .correct (incorrect -= 1, facet answered)
  when all required facets of an item are answered → emit ItemResult(itemID, stageBefore, incorrect)
  refill the active window from the remaining items
end when no questions remain or the learner ends the session
```
`ItemResult`s are emitted one at a time so the app can save each one immediately (R5.9, R11.4).

`LessonQuiz` is a simpler variant: one Meaning question per item in multiple-choice mode, wrong answers requeued, emits `lessonPassed(itemID)`.

## 7. Answer checking

### 7.1 German (`GermanNormalizer`, `GermanAnswerChecker`)

Expansion (accepted answers, primary meaning and user synonyms only, **before** normalization): an answer with a parenthetical part becomes two variants, one without it ("ich") and one with it inlined ("ich höflich"). "Reis (gekocht)" → "Reis", "Reis gekocht".

Normalization (applied to both the input and every expanded accepted answer):

1. trim, collapse inner whitespace, lowercase using the `de` locale
2. remove punctuation `. , ! ? ; : " ' ( )`
3. `ß → ss`, `ä → ae`, `ö → oe`, `ü → ue`
4. strip one leading article (`der die das den dem des ein eine einen einem einer`) or `zu ` **only if at least one more word follows**. This way "ein" alone stays "ein" and still matches the accepted "ein" for 하나.

**Meaning keys.** `meaningKeys(item, locale)` is the set of all strings you get by expanding and then normalizing `primary` and every `accepted` entry. User synonyms are not part of it. Two items **overlap** when their meaning keys intersect. Example: 저 → {`ich`, `ich hoeflich`}, 나 → {`ich`, `ich informell`}, so they overlap on `ich`. This one definition is used wherever the spec says meanings overlap: `DistractorPicker` (§5), `KoreanAnswerChecker` step 4 (§7.2), and validator rules V7 and V8 (content.md §3). Normalizing without the expansion step would miss exactly the 나/저 case.

Matching, in order:

1. normalized input is in the `rejected` set → `.wrong`
2. input is Hangul → `.wrongScript`
3. exact match with accepted ∪ primary ∪ user synonyms → `.correct`; digits in the input also count as the written number (§24)
4. Levenshtein distance ≤ tolerance against any of them, and no other number named → `.correctWithTypo(matched:)`
   tolerance by length of the accepted answer: ≤ 3 → 0, 4–6 → 1, ≥ 7 → 2
5. otherwise `.wrong`

### 7.2 Korean (`KoreanAnswerChecker`)

1. Unicode NFC, trim, remove all spaces and trailing `. ! ?`
2. contains Latin letters → `.wrongScript`
3. equals `korean` or any `acceptedKorean` (normalized the same way) → `.correct`
4. equals the Korean form of another **unlocked** item whose meaning keys overlap with the target's (§7.1) → `.otherItem(hint:)`
5. otherwise `.wrong(diff:)`. `diff` marks the syllable positions that differ when the lengths are equal, otherwise nil.

### 7.3 Hangul utilities

- `isHangulSyllable(c)`: U+AC00 … U+D7A3
- `decompose(c) -> (initial, medial, final)`:
  `s = scalar - 0xAC00; initial = s / 588; medial = (s % 588) / 28; final = s % 28`
- `containsLatin(s)`, `syllables(s) -> [Character]`

## 8. Screens & UI

General look: modern iOS. Standard `TabView`, `NavigationStack`, toolbars and system materials (Liquid Glass comes automatically with iOS 26 components). Rounded cards, generous whitespace, one prominent button per screen (`primaryButtonStyle()`, full width, at the bottom in the thumb zone). Colours, card and button looks come from the chosen design (§16, R22). Korean text uses the chosen Korean font (default: the system font); size for the main word is 64 pt semibold scaled with Dynamic Type via `@ScaledMetric`.

`KoreanText(_:)` view: renders an `AttributedString` with `languageIdentifier = "ko"` so VoiceOver reads it in Korean (R11.5).

**Tabs:** Start · Wörter · Einstellungen. Lessons and reviews open as `fullScreenCover` (focus mode, no tab bar), with an "X" (end) at the top left and a thin progress bar at the top.

| Screen | Content | Primary action |
|---|---|---|
| Home | Level badge + progress bar "X von Y Wörtern gefestigt"; primary card (R2.1); secondary lesson button (R2.2); hint (R2.6); forecast chart; stage-group row | per R2.1 |
| Lesson card | Korean big, meaning, "Auch: …", word-class chip, note, collapsible examples; "2 / 5" | "Weiter" (last card: "Quiz starten") |
| Question | Facet label + color band; prompt; answer area by mode; feedback overlay | "Prüfen" (typing/tiles) or tapping an option |
| Feedback (wrong) | correct answer (with syllable diff), Korean + meaning, "Nochmal tippen" after typed answers only (R5.11), "Synonym" (R7.9) | "Weiter" |
| Review summary | ✓/✗ counts, lists "Aufgestiegen" / "Abgestiegen" with stage chips | "Fertig" |
| Level-up sheet | "Level 3 freigeschaltet!", number of new words, subtle confetti (off with Reduce Motion) | "Neue Wörter lernen" |
| Wörter | Sections per level, search field, locked levels greyed | – |
| Word detail | lesson content + stage, next review, stats, synonyms, note; at stage 9 a "Wieder lernen" button (R7.5) | – |
| Settings | Form per R8.1 (+ Debug section in DEBUG) | – |
| Onboarding | 3 pages, `TabView(.page)`, "Überspringen"; illustrations are compositions of SF Symbols in the stage-group colors (no image assets) | "Weiter" / "Los geht's" |

**Empty/edge states:** first day with no reviews yet (the R2.1 status card with the real time from `nextReviewAt`, e.g. "Nächste Wiederholung um 18:00" – because of the hour rounding it is not always 4 hours away); all levels done; session ended with 0 answered (no summary, just close).

**Typed answers** use `AnswerTextField` (§9), never a plain SwiftUI `TextField`. The field stays focused from one typing question to the next so the keyboard does not drop and rise again.

**Haptics:** `.sensoryFeedback(.success)` / `.error` on feedback, `.selection` on tile taps.

## 9. Platform services

**NotificationScheduler** (R9)

- `reschedule(states, settings, now)`: remove the pending requests with ids `reminder-0` … `reminder-6`. If reminders are enabled, take the next 7 reminder times (today's only if still ahead). For each one, count the items in stages 1–8 with `nextReviewAt ≤` that time. If the count > 0, add a non-repeating `UNCalendarNotificationTrigger` for that time with "\(n) Wörter warten auf dich." (String Catalog plural variant for n = 1: "1 Wort wartet auf dich.").
- Why 7 and not 1: the app can only reschedule while it runs. With a single notification, one ignored reminder would end all reminders until the next launch. The counts assume no reviews are done in between, which is exactly the case in which a notification fires; any use of the app reschedules all 7. After 7 days without opening the app the reminders go quiet on their own (P5).
- Called after each saved result, after lessons, after launch reconciliation, on `scenePhase == .background`, and when settings change.
- Notifications fire in real time. With a DEBUG clock offset the trigger dates are not meaningful; verify through the debug readout of pending requests instead.

**AnswerTextField** (R10.3, R10.4)

A `UIViewRepresentable` around a small `UITextField` subclass, used for every typed answer.

- It overrides `textInputMode` to pick the keyboard for the facet from `UITextInputMode.activeInputModes`: for Recall the first mode whose `primaryLanguage` starts with `ko`; for Meaning the first mode matching the content locale (`de`), else the first mode that is not `ko`. If nothing fits it returns `super.textInputMode` (keyboard unchanged).
- When the facet changes while the field is focused, call `reloadInputViews()` so the keyboard follows.
- `autocorrectionType = .no`, `autocapitalizationType = .none`, `spellCheckingType = .no`, `smartQuotesType = .no`, `smartDashesType = .no`, `inlinePredictionType = .no`. The return key submits ("Prüfen").
- Fallback: if the override turns out not to switch the keyboard on iOS 26, keep everything else, show a one-line hint under the field when the active keyboard does not fit the facet ("Tastatur umstellen: 🌐"), and record it in the Decisions log.

**KeyboardDetector** (R10)

```swift
UITextInputMode.activeInputModes.contains { $0.primaryLanguage?.hasPrefix("ko") == true }
```
Checked when a question is built. Hidden behind a protocol so it can be mocked.

## 10. Testing strategy

- **KoreanCore (Swift Testing, run with `swift test`):** SRS table tests (§3), intervals & hour rounding, LevelUnlocker thresholds (incl. 20 items → 18, 15 → 14), forecast buckets, FacetPlanner for all stages and flags, German checker table (exact, umlaut, ß, articles, "ein" edge case, parentheses, typos per tolerance, rejected, Hangul input), Korean checker (NFC, spaces, Latin, other item, diff), Hangul decomposition, DistractorPicker exclusions with a seeded RNG, TileGenerator counts, repeated target syllables and distinct distractors, meaning keys (나/저 overlap), ReviewSession (requeue, correction only after typed answers, early end, results emitted once), ContentValidator on the **bundled** content files (`ContentLoader.bundledBaseURL`).
- **App:** `ProgressStore` with an in-memory `ModelContainer` (fetch-or-create, dedupe, reset, relearn, and launch reconciliation: first launch, an item added to an unlocked level, an orphaned row, a level added after the last one was complete). `AppSettings` with a `UserDefaults(suiteName:)`. A few UI tests in the Simulator: onboarding → first lesson → quiz → DEBUG time travel +4 h → review → summary.
- **Previews:** every screen has a SwiftUI preview backed by an in-memory store and `level-01.json`.

## 11. Known words, placement test, practice (R13–R15)

### Marking words as known (`SRSEngine.markKnown`)

`markKnown(state, at)` → stage 9, `nextReviewAt = nil`, `burnedAt = at`. `startedAt`, statistics,
synonyms and note are kept. Returns `nil` when the item is already at stage 9. The store writes a
`ReviewLog` (`fromStage → 9`, `incorrectAnswers = 0`) so the history shows the skip.

```swift
// ProgressStoring additions
func markKnown(itemIDs: [String], at: Date)          // unlocked items only; then LevelUnlocker
func markLevelsKnown(through level: Int, at: Date)   // levels 1…level of the content
```
`markLevelsKnown(through: n)`: for every content level ≤ n, unlock it (creating stage-0 rows),
set `levelUpShown = true` (no sheet for a skipped level), mark all its items known. Then run
`LevelUnlocker`, which opens level n + 1 with a normal level-up sheet (or flags the completion
message when n is the last level). "Wieder lernen" (R7.5) works on skipped words unchanged.

### `PlacementTest` (KoreanCore, state machine)

```
input: content levels in order, locale, rng
probe(level): sample = 5 random items of the level (all if fewer); correct = 0, wrong = 0
  passMark = min(4, sample.count); fails when wrong > sample.count - passMark
question: next sample item as Meaning; mode = typing ? .typingGerman : .multipleChoice
  multiple choice: DistractorPicker over the probed level and its neighbours (similar difficulty)
submit:
  .choice → right iff itemID matches; .text → GermanAnswerChecker (no user synonyms)
  .wrongScript → retry, nothing counted
  right → correct += 1, streak += 1; streak == 3 → typing = true (stays on)
  wrong → wrong += 1, streak = 0
search (indices into levels; passed = highest passed, -1 at start; failed = lowest failed, nil):
  jumping (failed == nil): next = min(last, (passed + 1) * 2 - 1)   // levels 1, 2, 4, 8, 16, …, last
                           done when passed == last
  narrowing:               next = (passed + failed) / 2, done when failed - passed <= 2
end(): finished; what was decided is kept
result: passedLevels = levels 1 … passed (jumped-over levels included), startLevel = passed + 1
```
Measured with 100 levels and a learner who knows exactly levels 1…k: k = 0 → 2 questions,
k = 20 → 30, k = 50 → 38, k = 90 → 48 (placed at 89), k = 100 → 32 (`ScaleTests`).
Answers are never requeued (it is a test, not practice). The test knows nothing about progress.

### Practice (`SessionBuilder.practiceEntries`)

```
recent    = states with stage 1–8 and startedAt ≥ now − 7 days
harvested = states with stage 9
entries   = up to 20 of them, chosen with the rng; plan = FacetPlanner.plan(min(stage, 8), …)
```
The app runs them through a normal `ReviewSession` and simply does not save the results
(`ReviewFlowView(practice:)`); the feedback shows no stage change, and the summary only the counts.

### Presentation

`SessionKind` gains `.placement`, `.practiceRecent`, `.practiceHarvested`; `RootView` presents them
in the same `fullScreenCover`. Onboarding's secondary action sets `onboardingDone` and starts
`.placement` in the same step.

## 12. Pronunciation and vacation mode (R16–R17)

### Pronunciation (`Platform/Pronouncer.swift`)

```swift
@MainActor protocol Pronouncing: AnyObject {
    var isAvailable: Bool { get }   // a ko-KR voice exists
    func speak(_ korean: String)    // stops what is being spoken first
    func stop()
}
```
`SystemPronouncer` wraps one `AVSpeechSynthesizer` with `AVSpeechSynthesisVoice(language: "ko-KR")`,
a slightly slower rate than the default, and an `AVAudioSession` with category `.playback`, mode
`.spokenAudio`, option `.duckOthers`; the session is deactivated (`.notifyOthersOnDeactivation`)
when an utterance finishes or is stopped. `.playback` plays in silent mode: speech is either tapped
or opted into (R16.3). The pronouncer reaches views through the environment
(`@Environment(\.pronouncer)`), not through `AppModel`: it holds no progress state. Previews and tests
use `RecordingPronouncer` (DEBUG), which records the spoken texts and has a settable `isAvailable`.
`SpeakButton(text:)` (DesignSystem) is the one speaker button; it renders nothing when
`!pronouncer.isAvailable`. Auto-play reads `model.settings.autoPlayAudio` (`settings.autoPlayAudio`, default on since findings 3):
lesson card on appear; `QuestionView` speaks the prompt of a Meaning question when it appears;
`FeedbackView` speaks only after a Recall question (the Korean was not shown before).

### Vacation mode

`AppSettings.vacationStart: Date?` (`settings.vacationStart`); on while non-nil.
`AppModel.isOnVacation`, `startVacation()` (sets `vacationStart = now`), `endVacation()`:
`store.shiftReviews(by: now − vacationStart, at: now)` adds the interval to every `nextReviewAt` and
stamps `updatedAt` on the moved rows (one save, no `ReviewLog`), then clears `vacationStart`, refreshes and reschedules. While on: `dueCount == 0`,
`homeAction == .vacation(since:)`, `forecast` empty, `showsPractice == false`, `lessonReadyCount`
unchanged but lessons are not offered, `reschedule` is called with reminders disabled.
`resetProgress()` sets `vacationStart = nil`. DEBUG time travel counts as vacation time. The overload
hint is hidden; a level-up sheet during vacation (skipping, placement) only closes, it starts no lessons.

**Voices (R19, T13.4).** `Platform/VoicePicker.swift` holds the pure choice: the ko-KR voices as
`VoiceOption` (id, gender, quality), best quality per gender (premium > enhanced > default; an untagged
voice counts as female when none is tagged female), and `voiceID(for:using:)` with an injected
generator (`alternating` draws per word; `female`/`male`; no male voice → female). `SystemPronouncer`
loads `speechVoices()` once off the main thread and caches it; Settings re-checks `hasMaleVoice()` on
appear so a voice downloaded meanwhile is noticed. Setting `settings.voice` (default `alternating`).

## 13. Speed mode (R18)

`AppSettings.speedMode` (`settings.speedMode`, default off). The lightning toggle lives in
`SessionContainer`'s top bar (all quiz flows use it) and in Settings. `QuestionView` decides when `submit`
returns (`QuizSpeedMode.continuesAtOnce`), so no `FeedbackView` is inserted: on a correct, typo-free
outcome with speed mode on it calls `onContinue` at once instead of after the
delay, and shows `QuizSpeedToast` (stage before/after from the outcome's `ItemResult`, if the item
was completed). The toast is an overlay owned by `QuestionView` – it stays mounted for the whole quiz,
so the toast survives the question change; it hides itself after ~1.5 s (`Task.sleep`, no clock
read), fades instead of sliding with Reduce Motion, and does not take focus or hit tests.

## 14. Lern-Sperre (R20, planned)

**Frameworks:** FamilyControls (`AuthorizationCenter.requestAuthorization(for: .individual)`,
`FamilyActivityPicker` → `FamilyActivitySelection` with opaque `ApplicationToken`s), ManagedSettings
(`ManagedSettingsStore().shield.applicationCategories = .all(except: allowedTokens)`, max 50
exceptions; one store only – a second store with overlapping settings conflicts), DeviceActivity
(daily schedule from the lock time).

**Targets:** the app plus three extensions – `DeviceActivityMonitor` (re-applies the shield in
`intervalDidStart`, and after an emergency hour in `intervalDidEnd` if the goal is still open),
`ShieldConfiguration` (lock-screen text and button, R20.2), `ShieldAction` (button → local
notification that opens KoreKani). An App Group shares the selection and a small `LockState`
(`dayStart`, `goalMetAt`, `emergencyUntil`, weekly emergency count). New targets mean editing the
hand-written `project.pbxproj`.

**Goal check:** a pure `DailyGoal` (KoreanCore-style, testable) from the review log / lesson passes
since `dayStart`, evaluated after each saved result (`AppModel.save`, `passLesson`); when met, the app
clears the store. Time only from the injected clock in app code; the extensions get their times from
DeviceActivity callbacks. Password: salted hash in the Keychain, never stored in plain text.

**Emergency unlock:** clear the store, start a one-off 1-hour DeviceActivity interval; its end
re-applies the shield unless the goal was met meanwhile.

**Known limits to test first (T14.0):** whether `.all(except:)` really exempts the chosen apps
(forum reports of exempted apps showing a generic "Restricted" shield), whether KoreKani must be in the
exceptions or is exempt as the shielding app (tokens are opaque, the app cannot check), which system
apps stay usable, and that the shield button cannot open the app (notification workaround).

## 15. Lern-Sperre light (R21)

- **`LockGate`** (pure, unit-tested; reusable by Phase 14): input = settings (enabled, start minutes,
  emergencyUntil), `now`, vacation flag, `dueCount`, `lessonReadyCount`, lesson batch size, and the
  day's counts (reviews completed and lessons passed since `dayStart`). Output: `dayStart`,
  `goalMet`, `remaining` (reviews or lessons), `isActive` (R21.2). Day start uses the calendar and the
  injected `now`, never the system clock.
- **Sticky goal:** when the gate first sees the goal met, the app stores that day start
  (`state.lockGoalMetDayStart`); while it equals the current `dayStart`, the goal stays met.
- **Counts:** one fetch each over `ReviewLog` (real reviews only – the store must tell skip/placement
  logs apart; add a marker if needed) and lesson passes (`startedAt` ≥ `dayStart`) since `dayStart`;
  practice saves nothing, so it never counts.
- **App Intent** `LearningLockActiveIntent` (`AppIntent`, `openAppWhenRun = false`, returns
  `ReturnsValue<Bool>`), title "Lern-Sperre aktiv?", in the app target (runs in the app process; iOS
  launches the app in the background if needed). It reaches the live `AppModel` through
  `AppDependencyManager` (registered at launch) and evaluates `LockGate`. No paid capability needed.
- **Settings** (`AppSettings`): `settings.lockEnabled`, `settings.lockStartMinutes` (360),
  `state.lockEmergencyUntil`, `state.lockEmergencyLog` (dates, for the weekly count). Password:
  salted SHA-256 (CryptoKit) in the Keychain via a small `LockPasswordStore` protocol (in-memory fake
  for tests); never plain text, never in `UserDefaults`.
- **Home** card and **Settings** section per R21.1/R21.4; the Kurzbefehle app opens via
  `shortcuts://` with `openURL`. A progress reset turns the Lern-Sperre off and deletes the password.

## 16. Designs and Korean font (R22)

- **`DesignSystem/Theme/`** (new): `ThemeID` (`bluete`, `seoul`, `jeju`, `busan` since Phase 20, `garten`, `hanji`, `nacht`, `pop`, `taegeuk`;
  String raw values, `CaseIterable`), `AppTheme` (one value per ID: colour tokens, `CardStyle`,
  corner radius, `ButtonLook`, `Font.Design` for Latin text, `forcesDark`), and `KoreanFont`
  (`standard`, `myeongjo`, `jua`, `doHyeon`, `blackHanSans`; PostScript name, display name, and
  `font(size:weight:)`: Standard is `.system(size:weight:)`, the others `.custom(name, fixedSize:)`
  because the size is already scaled by `@ScaledMetric`; a font that is not registered falls back
  to Standard).
- **Colour tokens** (each a light/dark pair built with a `UIColor` dynamic provider): `background`,
  `surface`, `border`, `track` (progress tracks), `text`, `secondaryText`, `accent`/`onAccent` (fills),
  `tint` (tappable text and system controls, ≥ 4.5:1 on background and surface), `highlight`/`onHighlight`,
  `success`, `error`, `warning`, six stage-group colours and the two facet colours (never equal to `error`).
  Hanji and Taegeuk fill with ink (`accent`), so their Home differs from Garten's green. Light values come
  from the mockups (`docs/design-ideas/project/*.dc.html`); dark values are chosen to pass R22.3.
  Seoul bei Nacht uses its dark values in both and sets `forcesDark`.
- **Environment:** `@Entry var theme: AppTheme = .theme(for: .standard)` and `@Entry var koreanFont: KoreanFont =
  .standard`. One modifier `.appEnvironment(model)` passes the model, theme, Korean font, `.tint`,
  `.fontDesign`; on appear and on every design change `WindowTheme.apply` sets each window's
  `overrideUserInterfaceStyle` (`.dark` for `forcesDark`, else `.unspecified`) and `tintColor` (so
  alerts take the tint and leaving Seoul bei Nacht restores the system appearance). The app root and every
  presented sheet/cover use it instead of a bare `.environment(model)` (keeps the crash fix of
  T12.1).
- **Settings keys:** `settings.theme` (default `ThemeID.standard` = `bluete`), `settings.koreanFont` (default
  `standard`); unknown stored values fall back to the defaults.
- **Fonts:** `KoreKani/Resources/Fonts/` holds the `.ttf` files and one `OFL-<Family>.txt` each;
  `FontRegistry` registers them lazily on first use of a non-Standard font with
  `CTFontManagerRegisterFontsForURL(…, .process, …)` (no `UIAppFonts` entry needed) and caches which
  names are available. Settings → Über → "Schriftlizenzen" shows each family's licence text.
- **Components carry the look:** `Card`, `primaryButtonStyle`/`secondaryButtonStyle`, `StageChip`,
  `FacetBadge`, `WordCard`, `KoreanText`, `SessionContainer`, `SpeakButton` read the theme; stage and
  facet colours come from the theme (`theme.stageColor(_:)`, `theme.facetColor(_:)`). Screens use
  `.themedScreen()` (background + text colour), lists and forms `.themedList()` (background, hidden
  scroll background, no text colour so Form buttons keep the tint) with `.themedRows()` on each
  Section (row background = surface), and the components; no hard-coded colours remain in feature views.
- **Settings UI:** a "Darstellung" section links to `AppearanceView`: five design cards (mini preview:
  background, a card, the accent button, "학교" in the current Korean font) and the Korean-font list
  with a sample ("학교 · 물 · 한국어") per font. Selection is shown with a checkmark, not colour alone.

## 17. Streak and progress (R23, R24)

- **Pure logic in KoreanCore/Stats** (no clock, calendar injected): `LearningStreak.evaluate(activeDays:pausedDays:today:calendar:)`
  replays the days from the first active one; nothing about freezes is stored, so the same history always gives the same
  result. `ProgressHistory` turns log entries into the daily activity and the cumulative finished/harvested series. The series
  is anchored at the current counts and walked backwards, so rows without a log cannot shift today's value.
- **Sources:** `ReviewLog` (`isReview == true`, or `nil` with both stages in 1…8: a review of V1; skips go to 9, relearns
  start at 9) and `ItemProgress.startedAt` for lessons. No schema change. Two small lists live in `AppSettings` because the
  store does not know them: finished practice days and past vacation periods; both are cleared by a progress reset.
- **Cost:** the active days are read once at `start()` and then extended in memory by `save`, `passLesson` and practice, because
  `refresh()` runs every minute and after every answer. The full history is only read when "Fortschritt" opens.

## 18. Example sentence and "Immer schreiben" (R5.13, R10.6)

- `ExampleHighlighter.range(of:in:)` (KoreanCore/Content) finds the word in its sentence: unchanged at the start of a
  sentence word, else by the letters of the stem with vowel contractions and the common irregular stems (last match wins,
  the predicate stands at the end). Without a confident match the sentence is shown without bold; a test allows at most 10
  such words in the shipped content (now 4 of 5,016).
- `KoreanText(emphasized:)` draws the part in bold and in the tint colour, because some Korean fonts have one weight only.
- "Immer schreiben" is a parameter (`typeMeaning`, `typed`) of the planner, `LessonQuiz` and `PlacementTest`; the core
  types do not know the setting. `LessonQuiz` and `PlacementTest` have their own `canRetypeLast` / `retypeLast()`; `ReviewSession` and `LessonQuiz` also `addSynonym(_:acceptsLast:)`.

## 19. Listening questions and difficult words (R25, R26)

- `ReviewSession(listening:)` marks questions with `Question.isListening`; facet, mode and judging stay those of a Meaning
  question, so nothing else in the core knows about it. The app passes `true` only with the setting on and a voice available.
- `KoreanSound.key(_:)` (KoreanCore/Answer) reduces a word to its pronunciation (linking, ㅎ, neutral finals, tensing, nasals,
  merged vowels ㅐ/ㅔ). Equal keys = not distinguishable by ear. It is for comparing only. In the shipped content 538 of 5,016
  words are left out, most of them because the same spelling exists twice.
- `ListeningPrompt` keeps the space of its hidden parts, so the answers do not move when the word appears.
- `ItemState.isDifficult` and `SessionBuilder.difficultStates` use the result counts every row already has: no schema change.
  `PracticeKind.difficult` reuses the practice session as it is.

## 20. Backup (R27)

- `ProgressBackup` (Persistence) is a plain `Codable` copy of the three SwiftData models plus practice days and vacations,
  written as JSON. Dates stay plain numbers, so a round trip is exact. `format` is read first: a higher number than the app
  knows is refused. New fields must be optional.
- `ProgressStore.backupRows()` throws when a fetch fails, unlike the other reads: a partial backup would look complete.
  `replaceAll(with:)` deletes and inserts in one save and rolls back on an error. `AppModel.restore` then runs the launch
  reconciliation, so other content versions work: unknown words stay stored but unused, new words get their row.
- 5,200 words with 40,000 answers: 5.5 MB, saving about 1 s, loading about 5 s in the debug Simulator (`ScaleAppTests`).

## 21. Pastel designs and Kani (R22.7, R30)

- `ThemeID` gains `bluete`, `seoul`, `jeju`, `busan`; `ThemeID.standard` is the default for a missing setting. `AppTheme.backdrop` (optional) names the drawing; `ThemedScreen` puts it between the background colour and the content. Shapes only, no image files.
- `MascotView(mood:size:)` draws Kani as vector shapes; `ThemeProgressBar(mascot:)` places it on the bar. Moods: idle, happy, oops, sleeping, celebrating, thinking. `\.showsMascot` comes from the settings through `.appEnvironment`.

## 22. Gap sentences, sounds (R28, R29)

- `ClozeSentence.make(from:locale:)` (KoreanCore) cuts the first usable example with `ExampleHighlighter`. `ReviewSession(cloze:)` sets `Question.cloze`; judging is unchanged.
- `FeedbackPlaying` (`Platform/Feedback.swift`, `\.feedbackPlayer`): `play(_ cue:)`. Heard on a muted iPhone by default (R29.4): `AudioSessionControl.shared` (`Platform/AudioSession.swift`) plays the files with `AVAudioPlayer` in a `.playback` session that mixes with other audio. With the setting off they are system sounds (`AudioServicesPlaySystemSoundWithCompletion`), which follow the silent switch. The same object owns the session for the pronunciation (duck others while speaking), on one serial queue, so a chime and a word never fight over it. Made by `scripts/sounds/make_sounds.py` into `Resources/Sounds/`.

## 23. Games (R31)

- KoreanCore `Games/`: `GameKind`, `GameGate`, `GameDeal` (learned words in playing order + generator), one value-type puzzle per game, `WordCategories` (`content/categories.json`, word id lists per topic).
- Lückentext: `ClozeGameModel` deals a `StoryRound` and only without one a `ClozeRound` (single sentences). `Story` = `content/stories.json`: lines of pieces, a piece with an `item` may become a gap. It is built from `scripts/content/stories.txt` by `build_stories.py`, which resolves the words to item ids. `StoryRound.make` takes the learner's words in `GameDeal` order as gaps; extra words are nouns of a topic no gap has (`WordCategories`), so they cannot be meant. Lines are split at spaces into tokens, so a gap and its particle never part; `FlowLayout` (`DesignSystem/`) sets them like a text. `AppSettings.playedStories` remembers the order. VoiceOver: one element per line ("Lücke 2" where a gap is) plus one button per gap.
- `AppModel.gameGate`, `makeGameDeal()`, `recordGameFinished(blossoms:)`. `SessionKind.game(_:)` presents a game as full-screen cover in a `SessionContainer(showsSpeedMode: false)`; every game ends with `GameSummaryView`.

## 24. Known words in a lesson, digits, the guide (R4.9, R6.8, R33)

- `LessonFlowModel.mark(_:)` takes the card out of `items` and appends `AppModel.nextLessonItem(excluding:)`. The mark is only kept in `marked` and saved with the next step (next card, back, another mark, quiz start, leaving), so `undoMark()` never has to take a stored change back. An app killed in between forgets one mark; the word then simply comes up again.
- "Kenne ich etwas" → `SRSEngine.markFamiliar` (stage 0 → 5, `startedAt` stays empty because no lesson was passed) and a `ReviewLog` without `isReview`; "Kenne ich gut" → the existing `markKnown`. Both run the level unlock.
- `GermanNumbers.spelledOut(_:)` writes the digits of an answer out, with "eins/ein/eine" and, after a dot, the ordinal endings; `GermanAnswerChecker` compares these readings exactly, never with typo tolerance. `numberWords(in:)` keeps a typo from changing the number. The word list needs no digits of its own any more; the old entries ("40") stay.
- `SystemGuideView` (Settings) is static text. Its pauses are those of `Stage.intervalHours`; change both together.
