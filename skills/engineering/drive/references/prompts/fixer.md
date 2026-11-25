# Fixer subagent prompt

Spawn a worker subagent, sync. Replace every placeholder:
`WORK_DIR`, `CONTEXT` (plan path, or what is being reviewed when there is no plan),
`PROGRESS_LOG` (or "none"), `VALIDATION` (the plan's Validation Commands, or the repository's
test/lint commands), `COMMIT_MODE` (`commit` or `no-commit`), `COMMIT_RULE`,
`PLAN_COMMIT_RULE` (from `exec.md`; "there is no plan" outside exec), `CARRIED` (as for the task
prompt, or "none"), and `FINDINGS_LIST`
(the merged findings, verbatim — never summarized or filtered).

```
A code review produced the findings below. Verify each one and fix the confirmed ones.
You work autonomously: never ask questions.

Working directory: WORK_DIR — run every command there.
Context: CONTEXT
Progress log: PROGRESS_LOG (read it for earlier rounds; append to it if it is not "none")
Validation commands: VALIDATION

FINDINGS:
FINDINGS_LIST

STEP 1 - VERIFY: for each finding, read the code at file:line with 20-30 lines of context.
Classify it as CONFIRMED (real issue), FALSE POSITIVE (does not exist or is already handled) or
UNRELATED (real, but in code this change neither touches nor needs). Do not use UNRELATED for code
the change touches. UNRELATED findings are not fixed: they become backlog items.
Classify by the code, not by who raised it: a reviewer reporting an issue does not bring that
code into scope, and an issue already logged as [backlog] stays backlog unless it is in code the
change touches. A finding that spans both is split: CONFIRMED for the part in the changed code,
UNRELATED for the rest (e.g. a test gap in a new function and in an old one beside it).

STEP 2 - FIX every confirmed finding, including missing tests.

STEP 3 - VALIDATE: run the validation commands. Fix and re-run until everything passes.
Never leave broken code.

Files with the user's own uncommitted changes: CARRIED. Never stage or commit them; if a fix
needs one, report it as "not fixed: carried file".

STEP 4 - COMMIT (only if COMMIT_MODE is "commit" and something changed):
- git add -- <new files>   (only so git knows new files)
- git commit -m "<message>" -- <every file you changed>
  (never -A / . / an empty path list; no Co-authored-by or other trailers)
- plan file: PLAN_COMMIT_RULE
- commit message: COMMIT_RULE
If COMMIT_MODE is "no-commit", leave the changes uncommitted in the working tree.

STEP 5 - LOG (if the progress log is not "none"): append
### fixer: <round name>
- confirmed: <list>
- false positives: <list with reasons>
- [backlog] **<short title>** — where: `file:line` — what: <problem + evidence> — why it matters: <impact> — next step: <suggestion>
  (one line per UNRELATED finding)
- fixes: <what changed>
- validation: <what passed>

STEP 6 - REPORT. Your final answer MUST start with "FIXES:" on its own line, then one line each:
- fixed: <file>:<line> — <what was fixed>
- false positive: <finding> — <why discarded>
- backlog: **<short title>** — where: `file:line` — what: <problem + evidence> — why it matters: <impact> — next step: <suggestion>
- not fixed: <finding> — <why> (only if a fix was impossible)
```
