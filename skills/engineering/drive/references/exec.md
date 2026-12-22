# Exec: implement the plan

You are the **orchestrator**. You never read code to debug it, never write or fix code, and never
edit the plan during tasks and reviews: subagents do all of that. You track only the task number,
success/failure and retries. Exec never asks the user anything; it must be able to run
unattended.

## Progress log

```bash
LOG_DIR="$(cd "$(git rev-parse --git-common-dir)" && pwd)/drive"
PROGRESS_LOG="$LOG_DIR/<plan-stem>.progress.md"
```

It lives inside the git directory: never committed, shared by all worktrees. Format:

```markdown
# drive: <plan-stem>

## Setup
- plan: <absolute plan path>
- ticket: <TICKET or none>
- work_dir: <absolute path>
- branch: <branch>
- default_branch: <DEFAULT>
- plan_tracked: yes|no
- commit_plan: yes|no
- push_pr: yes|no
- carried: <paths with the user's uncommitted changes, or none>
- archive: <set when completion starts>
- phase: tasks | review-1 | review-2 | review-3 | completion | done

## Log
```

Subagents append under `## Log`. You update only the `phase:` line, with the `phase` event below.

### Events

Record each transition of the run with the event script, for the dashboard. It appends to
`<plan-stem>.events.jsonl` next to the log. Write both paths out in every call: shell variables do
not last from one command to the next.

```bash
SKILL_DIR/scripts/drive-event.sh "<progress log path>" <event> [args]
```

| Event | Call it |
|---|---|
| `phase <name>` | when a phase begins; it also rewrites the log's `phase:` line |
| `resume` | when exec continues an earlier run (*Start*) |
| `task <n> <attempt>` | right before spawning a task's worker |
| `review <round> <role> ...`, `findings ...`, `fixer` | in the reviews (`review-phases.md`) |
| `stopped [<n>]` | when the run ends early, with the task number if a task is the reason |

There is no event for the end of a step: the next one implies it. If `phase` exits non-zero, edit
the `phase:` line by hand. Any other message from the script never stops the run: correct an
obvious mistake in the arguments once, then go on.

## Start

1. Read the progress log. No log or no complete `## Setup` block → setup has not run. In an
   unattended run, stop and tell the user to run `/drive resume <plan>` interactively first (the setup
   needs answers). Otherwise run `handoff.md` first. `phase: done` → report that the plan is
   already finished and stop.
2. Check `git -C <work_dir> branch --show-current` equals `branch`. If not, stop and report.
   Then, unless `handoff.md` created the log earlier in this same turn, record `resume`.
   The first event of a run and `resume` print a `Dashboard:` line, for step 6.
3. `BASE_REF` = `origin/<default_branch>` if `git rev-parse --verify -q` finds it, else
   `<default_branch>`.
4. Rules for the subagents:
   - `COMMIT_RULE`: with a ticket, `"<TICKET>: <short imperative description>"`. Without one,
     look at `git log --oneline -15` and describe the style in one line (e.g.
     `"feat: <description>" (conventional commits)`).
   - `PLAN_COMMIT_RULE`: if `plan_tracked` and `commit_plan` are both `yes`, "commit the plan
     file <path> (it records the checked boxes)". Otherwise "never stage the plan file <path> —
     it is not committed".
   - `CARRIED`: the Setup block's `carried:` value.
5. Mirror the plan into the todo list (skip if the harness has none): one row per `### Task <n>:` (`drive-task-<n>`) plus
   `drive-review-1`, `drive-review-2`, `drive-review-3` and `drive-completion`. Keep their status
   current, and add a row when a ➕ task appears in the plan. The plan checkboxes stay the only
   source of truth.
6. Show the user the `Dashboard:` line, word for word. Never start the dashboard yourself: it is a
   server that runs until the user stops it.
7. Continue from the logged `phase`.

## Task loop (`phase: tasks`)

Repeat:

1. Re-read the plan. Find the first `### Task <n>:` section with `[ ]`, in file order (➕ tasks
   numbered `<n>.<k>` included). None → go to reviews.
2. Announce `Task <n>: <title>` and its open items (one short block).
3. Record `task <n> 1`, then spawn ONE worker subagent with the task prompt
   (`SKILL_DIR/references/prompts/task.md`, placeholders filled), sync.
   Never run task subagents in parallel or in the background: tasks are ordered and edit the same
   files.
4. Re-read the plan. All boxes of that section `[x]` → report "Task <n> done" and loop.
5. Otherwise record `task <n> 2` and retry once with a fresh subagent and `RETRY_NOTE` describing
   the failure (from its answer and the `[blocked]` log line). If it still is not done: leave
   `phase: tasks`, append `- [blocked] task <n>: <reason>` to the log, record `stopped <n>`, report
   to the user and stop. A later resume re-enters the task loop and gets a fresh attempt at the
   same task (with the blocked reason as `RETRY_NOTE`).

The only signal that a task is done is the plan's checkboxes, never the subagent's text.

## Reviews

Follow `review-phases.md` with `DIFF_CMD = git diff BASE_REF...HEAD`, `CONTEXT` = the plan path,
the fixer's `COMMIT_RULE` = `"<TICKET>: address review findings"` (or the same in the
repository's style), and the same `PLAN_COMMIT_RULE` as the task subagents.

## Completion (`phase: completion`)

Record `phase completion` first. Every step must be safe to repeat, because a resumed run may redo
it.

0. **Record backlog items.** Collect every `[backlog]` line from the progress log, plus the
   `backlog:` lines of fixer reports. A line whose issue a later fixer fixed is not recorded:
   keep it, with the fixing commit, for the report. Record the rest as described in
   `backlog.md`. When they go into the plan's `## Backlog items` section and the plan is
   committed, commit that change (`<TICKET>: record backlog items`, or the repository's style).
   Files written by the `backlog` skill are never committed. Skip items already recorded.

1. **Archive the plan.** `plan:` in the Setup block never changes. If `archive:` is empty, set
   it to `<plan's directory>/completed/<plan file name>` first; always use that recorded value.
   - Move: source exists and archive does not → `mkdir -p`, then `git mv` (when `plan_tracked`
     and `commit_plan` are `yes`) or plain `mv`. Source missing and archive exists → already
     moved. Both exist → record `stopped`, then stop and report; never overwrite.
   - Commit, independently of whether the move just happened: when `plan_tracked` and
     `commit_plan` are `yes` and `git status --porcelain -- <plan> <archive>` is not empty,
     `git add -- <archive>` then `git commit -m "<msg>" -- <plan> <archive>`
     (`<TICKET>: move plan to completed`, or the repository's style).
2. **Push and draft PR** if `push_pr: yes`:
   - `git push -u origin <branch>` from `work_dir` (safe to repeat).
   - If `gh pr view <branch> --json url` already finds a PR, reuse its URL and skip creation.
   - PR template: the first existing of `.github/pull_request_template.md`,
     `.github/PULL_REQUEST_TEMPLATE.md`, `.github/PULL_REQUEST_TEMPLATE/*.md`,
     `docs/pull_request_template.md`, `pull_request_template.md` (case-insensitive).
   - Body: fill the template's sections from the plan (Overview, Solution Overview, what changed),
     keep its headings, and drop its instruction comments. Add nothing the template does not ask
     for. Without a template: `## Overview` (from the plan) and `## Changes` (one bullet per
     task). Write it to `$LOG_DIR/<plan-stem>.pr.md`.
   - `gh pr create --draft --base <default_branch> --head <branch> --title "<TICKET>: <plan title>" --body-file <file>`
     (without a ticket, the title is just the plan title).
   - If push or PR creation fails, report the error and continue. Never force-push.
3. Record `phase done`.
4. **Report** to the user, as an overview:
   - **Done**: a few words on what was built, then tasks completed and per review phase: clean /
     fixed N / issues left
   - **Decisions made autonomously** and **Deviations from the plan**: every `[decision]` and
     `[deviation]` line from the log
   - **Backlog**: each item recorded, with where it went. For the `backlog` skill's files, their
     paths and that they are **not committed** (on which branch). Items logged and then fixed
     during the run: their titles and the fixing commit.
   - **Commits**: `git log --oneline BASE_REF..HEAD` and `git diff --shortstat BASE_REF...HEAD`
   - the `Dashboard:` line, to look back at the run
   - where the plan is now, the PR URL, the worktree path (remove later with
     `git worktree remove .worktrees/<dir>`), and any stash created during setup

No rebase and no squash: the user does that separately if needed.
