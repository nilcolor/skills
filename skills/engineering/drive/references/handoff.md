# Handoff: implement now or later

Runs after the plan is approved, or from *Resume* when there is no progress log yet.

## 1. Facts first

Gather these without asking:

- `PLAN`: absolute plan path. `STEM`: file name without `.md`. `TICKET`: from the plan's
  `**Ticket:**` line, else `none`.
- `PLAN_TRACKED`: `git check-ignore -q "$PLAN"` exits 0 → `no` (ignored), else `yes`.
- `DEFAULT`: `git symbolic-ref --quiet --short refs/remotes/origin/HEAD` minus `origin/`; else
  `gh repo view --json defaultBranchRef -q .defaultBranchRef.name`; else ask.
- `CURRENT`: `git branch --show-current`.
- `DIRTY`: `git status --porcelain`, ignoring the plan file itself and `docs/backlog/` (backlog
  items stay uncommitted on purpose, and drive never stages them).
- `CAN_PR`: `gh repo view --json url` succeeds. It fails when `gh` is not logged in and when
  `origin` is not a repository `gh` can reach (e.g. a local path), where a PR cannot be opened.
- `PLAN_MSG`: `<TICKET>: add <topic> implementation plan` with a ticket, otherwise the same in
  the repository's commit style (`git log --oneline -10`).

## 2. The handoff form

ONE **ask** form. Only include fields that apply. In the question text, say that every field
except `mode` and `commit_plan` matters only when implementing now.

The `mode` question ends with this line, with the real absolute paths filled in. Messages between
steps can get lost during exec, so the form is where the user learns how to watch the run:

`To watch the run, in another terminal: SKILL_DIR/scripts/drive-dash --open "<repository root>"`

| Field | Type | Default | Shown when |
|---|---|---|---|
| `mode` | enum: the values the adapter lists (*Unattended runs*) — always `here` and `later`, plus the unattended handoff where the harness has one | the adapter's default | always |
| `branch` | string | `CURRENT` if it is not `DEFAULT`, else the plan-derived name (`plan-format.md`) | always |
| `fresh_base` | boolean — "Create the branch from the latest `origin/DEFAULT`" | `true` | branch would be new |
| `worktree` | boolean — "Work in an isolated worktree at `.worktrees/<branch>`" | `false` | always |
| `dirty` | enum `carry` / `stash` / `abort` — "Uncommitted changes" | `carry` | `DIRTY` non-empty |
| `commit_plan` | boolean — "Commit the plan (on the feature branch; with `later`, on `CURRENT`)" | `true` | `PLAN_TRACKED = yes` |
| `push_pr` | boolean — "Push and open a draft PR when done" | `true` | `CAN_PR` |

Resolve conflicts and say so: `carry` forces `worktree = false`; a worktree cannot use the branch
that is currently checked out (stay in place instead); `abort` stops here.

## 3. Later

- `PLAN_TRACKED = no`: do not commit. Say the plan stays local (ignored by git).
- `PLAN_TRACKED = yes` and `commit_plan`:
  - `CURRENT` is `DEFAULT` → do not commit; say the plan stays uncommitted because it would land
    directly on `DEFAULT`.
  - otherwise commit only the plan on `CURRENT`: `git add -- "$PLAN"` then
    `git commit -m "$PLAN_MSG" -- "$PLAN"`.
- Tell the user how to pick it up: `/drive resume docs/plans/<file>.md`. Stop.

## 4. Implement now: apply the setup

1. Save a copy of the plan: `cp "$PLAN" "$LOG_DIR/$STEM.plan.md"` (`LOG_DIR` is defined in
   `exec.md`; `mkdir -p` it).
2. `dirty = stash` → from the repository root,
   `git stash push -u -m "drive: $STEM" -- . ':(exclude)<plan path relative to the root>' ':(exclude)docs/backlog'`.
   The plan stays out of the stash: otherwise a later `git stash pop` collides with the restored
   plan and only half-applies. Backlog items stay out too, so they remain visible. Tell the user
   the stash name.
3. Branch, with `<dir>` = branch name with `/` replaced by `-`. For a fresh base, run
   `git fetch origin DEFAULT` first; `BASE` = `origin/DEFAULT`, or `DEFAULT` (say so) if there
   is no `origin` or the fetch fails.

   | Situation | In place | Worktree |
   |---|---|---|
   | `branch` = `CURRENT` | stay | — (stay in place) |
   | `branch` exists locally | `git switch <branch>` | `git worktree add .worktrees/<dir> <branch>` |
   | new, `fresh_base` | `git switch --no-track -c <branch> BASE` | `git worktree add --no-track -b <branch> .worktrees/<dir> BASE` |
   | new, not fresh | `git switch -c <branch>` | `git worktree add -b <branch> .worktrees/<dir> HEAD` |

   Before the first worktree, make sure `.worktrees/` is ignored locally: append it to
   `$(git rev-parse --git-common-dir)/info/exclude` unless `git check-ignore -q .worktrees/x`
   already succeeds. After creating a worktree, verify the main checkout is still on `CURRENT`.
   If any git step fails, stop and report — do not improvise destructive fixes.
4. `WORK_DIR` = the worktree's absolute path, or the repository root in place.
5. Plan location — the approved version must be what exec runs. A worktree, or a switch to a
   branch from another commit, can leave an older version or none, so always write the saved
   copy back:
   - `PLAN_TRACKED = no` → the plan stays where it is (absolute path in the main checkout).
     Overwrite it with the saved copy if they differ.
   - `PLAN_TRACKED = yes` → the plan must be at the same relative path inside `WORK_DIR`. Copy
     the saved copy there (overwrite). If it was an untracked file in the main checkout and you
     used a worktree, delete the original so there is one copy. If `commit_plan` and
     `git status --porcelain -- <plan>` is not empty, commit it now (`git add -- <plan>` then
     `git commit -m "$PLAN_MSG" -- <plan>`).
6. Create the progress log with its `## Setup` block (format in `exec.md`), `phase: tasks`.
   `carried:` = the paths from `DIRTY` when `dirty = carry`, else `none`. Then record the start of
   the run: `SKILL_DIR/scripts/drive-event.sh "$LOG_DIR/$STEM.progress.md" phase tasks`. It prints a
   `Dashboard:` line, for `exec.md`.

## 5. Start exec

- `mode = here` → when the adapter's *Unattended runs* has a line to say before exec, say it now,
  before reading `exec.md`; it is the user's last chance to change permissions. Then continue
  with `exec.md`.
- the unattended handoff → follow the adapter's handoff steps. Exec runs best unattended; the
  switch happens only now because setup needed this session.
