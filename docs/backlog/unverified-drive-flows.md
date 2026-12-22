---
worth: yes
added: 2026-11-27
---
# drive flows that have never run

Verified so far: the Claude Code build flow end to end (3 scratch runs, 2026-11-26), the Claude Code review track
on a PR, and Copilot headless exec. These ship to the team without ever having run:

- Copilot interactive: `ask_user` interview rounds and the handoff form (enum/boolean defaults), the `autopilot`
  handoff (`/allow-all` + `/autopilot Continue drive exec of …`), and the `backlog` skill filing under autopilot
  with no questions. Autopilot auto-answers, so a stray question picks its default silently.
- Antigravity CLI: the build flow ran end to end in plain `agy` on scratch repos (2026-11-27), Plannotator
  rounds included once blocking commands bypassed the sandbox. Still unrun: plan mode's write approval, and
  revdiff through `run_command` (no revdiff skill for agy yet).
- worktree mode (`.worktrees/<dir>`, the plan copied into the worktree)
- investigate track
- review track `fix` / `post`
- ➕ task insertion during exec
- the dashboard events (`drive-event.sh`) in Copilot, and in any harness for a run that ends in `stopped`, a reviewer
  that fails twice and worktree mode. Verified in Claude Code and Antigravity on a scratch plan with one retry
  (2026-12-22)
- the dashboard command in the real handoff dialog: only checked by having Claude Code print the form

The first real-ticket run in Copilot covers the first group. Delete each bullet once it has run cleanly.
