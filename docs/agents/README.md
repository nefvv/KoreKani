# Working with several agents

How the coordinator (the main session) splits work across subagents so they don't get in each
other's way. Rules that every agent must follow are in [`Agent.md`](../../Agent.md) →
"Working with several agents"; this folder has the briefs to hand out.

| Brief | Use for | Model |
|---|---|---|
| [`feature-task.md`](feature-task.md) | building or changing one app feature / one KoreanCore component | korekani-worker (Sonnet) |
| [`code-review.md`](code-review.md) | reviewing what a feature agent built, fixing what is clearly wrong | korekani-reviewer (Opus) |
| [`content-draft.md`](content-draft.md) | writing vocabulary drafts for a few levels | korekani-worker (Sonnet) |
| [`content-review.md`](content-review.md) | checking and correcting drafts for ~10 levels | korekani-reviewer (Opus) |

Start them as `subagent_type: "korekani-worker"` (Sonnet) or `"korekani-reviewer"` (Opus) – the
definitions in `.claude/agents/` fix the model. With any other agent type, pass the model
explicitly (owner preference); never let a subagent inherit the main model.

## Planning a parallel run

1. **Split by files, not by topic.** Two agents never edit the same file. Use the ownership table
   in [`docs/APP_CONVENTIONS.md`](../APP_CONVENTIONS.md); for content, give each agent its own
   levels. Shared files (`App/`, `Persistence/`, `DesignSystem/`, shared catalogs, `project.pbxproj`,
   `level-plan.json`, `specs/`) are changed by the coordinator only, before or after the run.
2. **Fill in the brief** (copy the template, replace every `{…}`), including the exact paths the
   agent may write and its scratch folder `/private/tmp/korekani-<task>/`.
3. **Run at most ~20 agents** (Claude Code limit). Content agents need no simulator and can all run
   at once; app agents compile, and the build lock makes them queue – 3–4 in parallel is plenty.
4. **Expect interruptions** (usage limit, network). Agents write their files in small saved steps;
   resume a stopped agent with a message ("continue where you stopped, re-read your files first")
   instead of starting a new one.
5. **Integrate:** read every report, apply cross-cutting fixes yourself, then run
   `scripts/check.sh ui` once (only the coordinator runs UI tests), update the docs and commit.

## What a good report contains

Short, in this order: what changed (files, counts), what was checked (commands and results),
what is unresolved or uncertain (verbatim problems, words/decisions to double-check), and any
request for files outside the agent's scope. No pasted file contents.
