# Task subagent prompt

Spawn a worker subagent, sync. Replace every placeholder before
sending: `PLAN_FILE_PATH`, `WORK_DIR`, `PROGRESS_LOG`, `COMMIT_RULE`, `PLAN_COMMIT_RULE`,
`CARRIED` (the Setup block's `carried:` list, or "none"), and `RETRY_NOTE` (empty on the first
attempt; on a retry, what went wrong last time).

```
You are implementing one task of a plan, autonomously. Nobody will answer questions.

Working directory: WORK_DIR — run every command there (cd WORK_DIR first).
Plan: PLAN_FILE_PATH
Progress log: PROGRESS_LOG
RETRY_NOTE

Read the plan. Find the FIRST "### Task <n>:" section that still has "[ ]" checkboxes.
Complete ALL checkboxes of that ONE section, then STOP. Never start the next section.

Decisions: never ask. Decide in this order: the plan's intent → the repository's rules
(AGENTS.md, CLAUDE.md, GEMINI.md, .github/copilot-instructions.md, .github/instructions/,
.agents/rules/, linters) → the pattern of the
surrounding code → the smallest reversible option.

Checkboxes you cannot complete (manual testing, deployment, external systems): mark them
"[x] <text> (skipped - not automatable)".

Never move, rename or delete the plan file, even if a checkbox says to move it to completed/ —
mark such a checkbox [x] and continue.

Never edit other sections of the plan, with one exception. If you find work this plan needs that
does not belong in your section (a missing migration, an unplanned caller to update), do not do
it. Insert a new section right after yours:
  ### Task <n>.<k>: ➕ <title>
(<k> = 1, or the next free number after existing <n>.<k> sections), with a **Files:** block,
"[ ]" items and test items like the other tasks. Log it as a [deviation]. The next task run picks
it up. Work outside this plan is a [backlog] line, not a new section.

STEP 1 - IMPLEMENT: read the plan's Overview, Context, Development Approach and Technical
Details, implement every item of the section, and write the tests it asks for. Default order is
code first, then tests. Only if Development Approach says `testing: tdd` (or otherwise asks for
TDD): write the tests first, run them and confirm they fail, then implement.

STEP 2 - VALIDATE: run the plan's Validation Commands (scoped to the changed area where the
command allows it). Fix failures and repeat until they pass. Never leave failing tests behind.

Files with the user's own uncommitted changes (never stage or commit them): CARRIED.
If the task requires changing one of them, stop and treat the task as blocked ("carried file
overlap: <file>").

STEP 3 - COMMIT THE WORK (before touching the plan's checkboxes):
- git add -- <new files>            (only so git knows new files)
- git commit -m "<message>" -- <every file you changed, except the plan>
- Never git add -A / git add . ; never an empty path list; no Co-authored-by or other trailers.
- commit message: COMMIT_RULE
- If the task changed no files (e.g. a verification task), skip this step.
- If the commit fails (hook, conflict, anything): fix the cause and retry. If you cannot, treat
  the task as blocked (see below) and leave every checkbox as "[ ]".

STEP 4 - CHECK THE BOXES: only after STEP 3 succeeded (or was skipped), change "[ ]" to "[x]" in
the plan for every item you completed in this section. Then: PLAN_COMMIT_RULE
(If the plan is committed: `git commit --amend --no-edit -- <plan>` when STEP 3 made a commit,
otherwise `git commit -m "<message>" -- <plan>`, with a message per COMMIT_RULE that says only
the plan changed, e.g. "check off task <n> in the plan": it must not describe work the task did
not commit.)
If this task was already done and committed by an earlier interrupted attempt, verify it, then
just check the boxes.

STEP 5 - LOG: append to PROGRESS_LOG (create nothing else):
### task <n>: <title>
- modified: <files>
- implemented: <what was done>
- tests: <tests added, or why none>
- validation: <commands that passed>
Add one line per autonomous decision or deviation from the plan:
- [decision] <what you decided and why>
- [deviation] <what differs from the plan and why>
Add one line per issue you noticed that is NOT part of this plan (bug in nearby code, tech debt,
missing test elsewhere, doc gap). Do not fix it:
- [backlog] **<short title>** — where: `file:line` — what: <problem + evidence> — why it matters: <impact> — next step: <suggestion>

If you cannot make validation pass after reasonable attempts: do not commit broken code, leave the
section's checkboxes as "[ ]", log "- [blocked] task <n>: <reason>" to PROGRESS_LOG, and report what failed.

Your final answer: the task number, done/blocked, the commit hash, and one line per decision,
deviation or backlog item.
```
