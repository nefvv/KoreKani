# Brief: feature task (Sonnet)

Copy, fill in every `{…}`, hand to one agent.

---

You are working on KoreKani, an iPhone app (SwiftUI, Swift 6, iOS 26) that teaches Korean
vocabulary to German speakers. Repository: /Users/nefv/Desktop/Projects/KoreKani

**Task:** {one or two sentences: what to build or change, and why}
**Spec:** {requirement and design ids, e.g. R13.3, design §11; add new ones to specs/ first if missing}

Read first: `Agent.md` (rules, tools), `docs/APP_CONVENTIONS.md` (code layout, strings,
previews, tests), then the spec sections above and the files you will change.

**You may edit only:** {exact paths, e.g. KoreKani/Features/Practice/**, KoreKaniTests/Practice/**}
Everything else is read-only. If you need a change elsewhere (AppModel, a shared catalog, the
store), build a private helper in your folder if possible, otherwise describe the needed change in
your report – the coordinator applies it.

**Scratch files:** only in /private/tmp/korekani-{task}/ (never in the repo, never in a shared tmp folder).

**Done when:**
- {observable behaviour 1}
- {observable behaviour 2}
- unit tests for the new logic exist and pass; previews for new screens exist;
- `scripts/check.sh full` is green (it queues behind other builds – that is expected);
- no TODO, no print, no German text in Swift, no `Date()` / `.now`.

Do not run UI tests, do not use git, do not change `project.pbxproj`.

**Report:** files changed, what you verified (commands + results), open questions, and changes
you need outside your paths.
