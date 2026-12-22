---
name: drive
description: Drive a piece of work end to end - plan a feature/bugfix/refactor (interview in rounds, plan file in docs/plans/), review the plan interactively, then execute it task by task with subagents and multi-phase code review. Also resumes an existing plan and, when asked through drive, reviews code (branch, PR, uncommitted changes) or investigates an issue. Use when the user says "/drive", "drive …", "let's plan the work on RS-1234", "plan this feature", "plan the fix", "implement the plan", "execute the plan", "resume/continue the plan", "continue drive exec", "drive review …", or "drive investigate …". Not for an ordinary code review or debugging question that does not mention drive.
---

# drive - plan → review → execute

One entry point for planned work. Plans live in the repository at `docs/plans/`; finished plans
move to `docs/plans/completed/`.

## Harness

drive runs in GitHub Copilot CLI, Claude Code and Antigravity CLI. Before anything else, read the adapter for
the harness you are in, chosen by the tools you have:

- an `ask_user` tool → `references/harness/copilot.md`
- an `AskUserQuestion` tool → `references/harness/claude-code.md`
- an `ask_question` tool → `references/harness/antigravity.md`
- none of these → say drive does not support this harness, and stop.

The rest of the skill uses these terms; the adapter says how each one is done:

- **ask** — a form of one or more fields. Each field is an `enum`, a `boolean` or a `string`,
  with a default. The user may answer any field freeform; that is their decision.
- **Subagent kinds** — `worker` (edits files, runs commands), `explorer` (read-only search),
  `critic` (read-only plan critique), `reviewer` (read-only code review with a role prompt),
  `security reviewer`. A subagent runs **sync** (wait for it before doing anything else) or
  **in parallel** (launch all at once, wait for every result).
- **Blocking command** — a shell command that waits, possibly for many minutes, until the user
  finishes in another UI. You need its stdout and exit code.
- **Todo list** — the harness's session todo/task list, if it has one.
- **Unattended run** — nobody answers questions: the adapter says how to recognize one and
  whether the handoff can switch to one.
- **Repo instruction files** — whichever exist of `AGENTS.md`, `CLAUDE.md`, `GEMINI.md`,
  `.github/copilot-instructions.md`, `.github/instructions/*.instructions.md`,
  `.agents/rules/*.md`, plus the README.

## Skill files

`SKILL_DIR` is this skill's base directory as the harness shows it when the skill loads (see the
adapter). Use that literal absolute path for every file below. Do not probe other locations.

Load a reference only when its phase starts:

| File | Used for |
|---|---|
| `references/harness/{copilot,claude-code,antigravity}.md` | how the terms above work in each harness |
| `references/interview.md` | context gathering, ticket lookup, question rounds, approaches |
| `references/plan-format.md` | plan template and file/branch naming |
| `references/plan-review.md` | AI critique, review tool selection, review loop |
| `references/review-tools/{revdiff,plannotator,form}.md` | how to run one review round with each tool |
| `references/handoff.md` | implement now or later, plan commit, git setup, start of exec |
| `references/exec.md` | task loop, progress log, commit policy, completion, draft PR |
| `references/review-phases.md` | reviewer fan-out, findings format, fixer loop |
| `references/backlog.md` | recording unrelated findings as backlog items |
| `references/track-review.md` | code review track |
| `references/track-investigate.md` | investigation track |
| `references/prompts/*.md`, `references/agents/*.md` | subagent prompt templates |
| `scripts/drive-event.sh` | records the transitions of an exec run (*Events* in `exec.md`) |
| `scripts/drive-dash` | the user's live view of exec runs; drive only prints the command for it |

## Route the request

Infer the track from the user's words. **Ask** only when it is genuinely ambiguous.

| Track | Signals | Flow |
|---|---|---|
| **build** | plan / implement / fix / add / refactor / a ticket key with no other verb | interview → plan → plan review → handoff → exec |
| **resume** | a path under `docs/plans/`, "resume", "continue the plan", "continue drive exec of …" | see *Resume* below |
| **review** | "review", "code review", a PR number/URL | `track-review.md` |
| **investigate** | "investigate", "why does…", "find the cause", an error/stack trace | `track-investigate.md` |

### Resume

1. Resolve the plan:
   - A given path that exists → use it. One that does not (a worktree run moves a tracked plan
     out of the main checkout) → find its progress log by file stem; the Setup block's `plan:`
     is the real location.
   - No path → **ask** the user to pick: first the in-flight runs, i.e. progress logs in
     `LOG_DIR` (path rule in `exec.md`) whose `phase:` is not `done`, with their plan and phase;
     then `docs/plans/*.md` (not `completed/`) that have no progress log, with their count of
     unchecked `[ ]` items.
2. Look for the progress log (path rule in `exec.md`).
   - Log with a complete `## Setup` block → go straight to `exec.md`; it continues from the
     `phase:` recorded there.
   - No log, or no complete `## Setup` block:
     - in an unattended run → stop now and tell the user to run `/drive resume <plan>`
       interactively first: the git setup needs their answers.
     - otherwise **ask**: **Review the plan first** (`plan-review.md`) / **Implement now**
       (`handoff.md`) / **Cancel**.

## Global rules

- **Questions** go through **ask**, never plain text. Everything the user must decide is asked
  *before* exec starts: in an unattended run nobody answers, and permission prompts may be
  denied.
- **Facts are your job, decisions are the user's.** Look things up (tools, explorer subagents)
  instead of asking.
- **Conventions come from the repository**: the repo instruction files and the user's own
  instructions. Take test/lint/run commands from there; never invent them.
- **Plan files are tracked or not, per repo.** Check with `git check-ignore -q <plan>`
  (exit 0 = ignored). Ignored → never `git add` it, never offer to commit it; say it stays
  local. Tracked → commit only after the user confirms.
- **Ticket key** (e.g. `RS-1234`): when the work has one, commit messages and the PR title
  start with `<TICKET>: `.
- **Commits are path-scoped**: `git add -- <new files>` (only to make new files known), then
  `git commit -m "<msg>" -- <path> <path> ...`. With paths, git commits only those paths and
  leaves anything else the user had staged untouched. Never `git add -A` / `git add .`, never an
  empty path list, no `Co-authored-by` or other trailers.
- **The harness's own plan mode and plan files are not drive plans** (adapter: *Plan mode*). The
  repo plan file is the only plan.
- **Unrelated findings become backlog items** (`backlog.md`): an issue that is not part of the
  current work is never fixed in passing and never dropped. It goes to the `backlog` skill if it
  is available, else to the plan's `## Backlog items` section.
- **Never edit this skill's own files** while running it.
