# Review phases

Shared by exec (after all tasks) and the review track. You (the orchestrator) only launch
reviewers, merge their output and hand it to the fixer. You never fix code yourself and never
filter, soften or dismiss findings.

## Inputs

- `WORK_DIR`: where the code is.
- `DIFF_CMD`: how reviewers see the change — `git diff BASE_REF...HEAD` for a branch (exec), or
  one of the review track's forms (`track-review.md`).
- `CONTEXT`: what the change is supposed to do — the plan path (exec) or the PR/branch/ticket
  description (review track).
- `PROGRESS_LOG`: the exec progress log, or `none`. With `none`, skip every event named below.

## Reviewer prompt

Each reviewer gets: the preamble below + the role file from `SKILL_DIR/references/agents/<role>.md`
(+ the critical-only addendum when the phase says so). Fill in the placeholders.

```
You are a READ-ONLY reviewer. Do not modify files and do not run git stash, checkout, reset,
switch, commit or anything else that changes the working tree or history — other agents work in
parallel. Use only git diff/log/show and file reads.

Working directory: WORK_DIR (cd there first).
See the change with: DIFF_CMD
Read the full source files around each change; do not review from the diff alone.
What the change should do: CONTEXT
Earlier rounds (if any): PROGRESS_LOG — re-evaluate everything independently; earlier fixes may be
incomplete and dismissed findings may be real.

Output format — one finding per line, nothing else:
SEVERITY: file:line — description — suggested fix
SEVERITY is CRITICAL (crash, data loss, security hole, race), MAJOR (incorrect behavior, missing
error handling, broken contract) or MINOR (style, docs, nits).
If you find nothing, output exactly: NO ISSUES FOUND
This format overrides any other output format in the instructions below.
```

Critical-only addendum:

```
Report ONLY CRITICAL and MAJOR findings: bugs, security vulnerabilities, data loss, broken
functionality, incorrect logic, missing critical error handling. Ignore style and suggestions.
```

Role reviewers are reviewer subagents. The security reviewer is a security reviewer subagent;
the adapter says whether its prompt includes `agents/security.md`. The security reviewer is
always part of the comprehensive round.

## Fan-out

Record `review <round> <role> <role> ...` (*Events* in `exec.md`), then launch all reviewers of the
round in parallel and wait for every result. Roles are the role file names without `.md`; the
reviewer without a role file is `general`.

A reviewer **failed** if its output has neither a `CRITICAL:`/`MAJOR:`/`MINOR:` line nor
`NO ISSUES FOUND`. Re-run a failed reviewer once (sync). If it fails again, note
"reviewer <role> failed" in the report — the round is then not clean.

## Merged findings

Produce exactly this, without prose, and pass it verbatim to the fixer:

```
### CRITICAL
- <role>: <file:line> — <description> — <fix>
### MAJOR
- quality+implementation: <file:line> — <description> — <fix>
### MINOR
- ...
Total: <N> findings (<c> critical, <m> major, <n> minor)
```

Skip empty severity headings, omit reviewers with no findings, and merge identical file:line +
issue from several reviewers into one bullet joined with `+`. Show the merged list to the user.

Record the round, clean or not: `findings <c> <m> <n> <role>=<result> ...`. The three counts are
those of the `Total` line. Each reviewer's result is its own counts before merging, or `failed`:
`findings 0 2 3 quality=0/2/1 testing=0/1/2 security=0/0/0 documentation=failed`.

## Exec phases

Before each phase, record `phase <name>`, which updates the progress log so that a resumed run
continues from there. Rounds are numbered within a phase: in phase 1 the comprehensive round is 1
and the re-checks are 2 to 4. Record `fixer` before every fixer run. After it, show the user its
`FIXES:` section, and warn if `git status --porcelain` in `WORK_DIR` is not clean.

1. **Phase 1 — comprehensive** (`phase: review-1`)
   - Round 1: quality, implementation, testing, simplification, documentation, security. Clean (all `NO ISSUES FOUND`, no failures) → go to phase 2. Otherwise run the
     fixer.
   - Critical re-check, up to 3 rounds: quality and implementation with the critical-only
     addendum. Clean → phase 2. Otherwise fixer, then the next round. After 3 rounds with issues
     left, report "max re-check rounds reached" and continue.
2. **Phase 2 — smells** (`phase: review-2`): one reviewer with `smells.md`. Findings → fixer.
   One pass.
3. **Phase 3 — final** (`phase: review-3`): one reviewer with the preamble only
   (general review). CRITICAL/MAJOR findings → fixer. MINOR findings are reported, not fixed.

Fixer: `SKILL_DIR/references/prompts/fixer.md`, `COMMIT_MODE = commit`, `COMMIT_RULE` and
`PLAN_COMMIT_RULE` and `CARRIED` from `exec.md`, round names like `review-1 round 2`.
