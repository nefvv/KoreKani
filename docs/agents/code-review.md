# Brief: code review (Opus)

Copy, fill in every `{…}`, hand to one agent after the feature agent finished.

---

You review a change in KoreKani (SwiftUI app + KoreanCore Swift package).
Repository: /Users/nefv/Desktop/Projects/KoreKani

**What was built:** {summary from the feature agent's report}
**Spec:** {requirement/design ids}
**Files to review:** {paths}

Read `Agent.md` and `docs/APP_CONVENTIONS.md` first. Check, in this order:
1. Does it do what the spec says, including edge cases (empty states, early exit, relaunch)?
2. Rules: time only from the injected clock, randomness only injected, no German text in Swift,
   strings in the right catalog, `QuestionView` mounted once, no `.id(question.id)`.
3. Tests cover the logic; previews exist; accessibility (labels, Dynamic Type, never color alone).
4. Performance with 5,000 words (no per-question work over all words, no fetch per item).

Fix clear bugs directly in the files listed above (same ownership limits as the feature agent),
and list judgement calls instead of silently changing behaviour. Run `scripts/check.sh full`.
Scratch files only in /private/tmp/korekani-review-{task}/. No git, no UI tests.

**Report:** bugs fixed (file:line, one line each), remaining concerns ranked by severity, check results.
