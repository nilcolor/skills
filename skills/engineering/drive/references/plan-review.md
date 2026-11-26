# Plan review

Two stages: one AI critique, then the user's review loop until approval.

## 1. AI critique (one pass)

Run one critic subagent (sync) with this prompt, with the placeholders filled in:

```
Critique the implementation plan at PLAN_PATH for the repository at REPO_ROOT. Read-only: do not
modify any files. Read the plan, the repository instruction files (AGENTS.md, CLAUDE.md,
GEMINI.md, .github/copilot-instructions.md, .agents/rules/, README) and the code the plan touches. Check:
- problem definition: is the goal clear and correct?
- solution correctness: wrong assumptions about existing code, missing steps, wiring gaps
- scope creep and over-engineering
- testing: every task has separate test items and ends with "run tests — must pass"
- task granularity and ordering: does any task leave the build or the test suite broken?
- conventions: does the plan follow the repository's patterns?
- validation commands: do they exist in this repository?
Do not flag the template's boilerplate. Report only findings you are confident in, one per line:
`SEVERITY: <plan section or task> — <issue> — <suggested change>` with SEVERITY in
CRITICAL/MAJOR/MINOR. If there is nothing to report, output exactly `NO ISSUES FOUND`.
```

Apply the findings you agree with directly to the plan file. Findings about problems outside this
plan's scope become backlog items (`backlog.md`), not plan changes. Tell the user in a few bullets what
changed and which findings you rejected and why. Do not loop the critique.

## 2. Pick the review tool

Use the first one available, in this order. Skip a tool that is not installed without comment.

| Tool | Available when | Guide |
|---|---|---|
| **Plannotator** | `command -v plannotator` succeeds | `review-tools/plannotator.md` |
| **revdiff** | `command -v revdiff` succeeds and the revdiff skill's launcher is found (`review-tools/revdiff.md`) | `review-tools/revdiff.md` |
| **Built-in form** | always | `review-tools/form.md` |

If the user asks for a specific tool, use it if it is installed. Load only the chosen tool's guide.
If a tool fails (its guide says when), tell the user and switch to the next one in the order.

## 3. Review loop

Each round, the tool guide shows the plan to the user and returns one of:

- **approved** — no annotations: the loop ends.
- **annotations** — revise the plan file, briefly summarize how each annotation was handled, and
  run the next round.
- **failed** — switch to the next tool.

Repeat until the user approves with no annotations and no open questions.

**Classifying annotations** (all tools), by intent, not by keywords:

- *Question*: the user asks something ("why not reuse FooService?", "what happens on retry",
  "explain this"). Answer it in chat and do not change the plan because of it. Fold the answer
  into the plan only when it adds missing context. "Why not X?" is a question, not an order to
  switch to X.
- *Change directive*: the user states what the plan should do differently. Amend the plan.
- Unsure → treat it as a question and say how you read it.

A round with questions only is re-opened for confirmation, so the user can turn an answer into a
change.

## 4. Done

When approved, run the tool guide's cleanup, then continue with `handoff.md`.
