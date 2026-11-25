# Plan format and naming

## File name

```
docs/plans/YYYYMMDD-[<ticket-lowercase>-]<slug>.md
```

- `YYYYMMDD` is today's date (`date +%Y%m%d`).
- Add the ticket key, lowercased, when there is one: `20261124-rs-1234-export-row-limit.md`.
- `<slug>` is a short, descriptive kebab-case name for what the plan builds or changes, not a
  vague label. Never use a `plan-` prefix.
- Create `docs/plans/` at the repository root if it is missing. If a file with the same name
  already exists, pick a more specific slug.

## Branch name

The branch is the plan file name minus `.md` and minus the leading date prefix
(`YYYYMMDD-` or `YYYY-MM-DD-`):
`20261124-rs-1234-export-row-limit.md` → `rs-1234-export-row-limit`.

## Template

Keep the structure exactly. The `**Ticket:**` line is present only when there is a ticket;
exec reads it to prefix commits and the PR title.

```markdown
# [Plan Title]

**Ticket:** RS-1234

## Overview
- clear description of the feature/change being implemented
- problem it solves and key benefits
- how it integrates with the existing system

## Context (from discovery)
- files/components involved: [list]
- related patterns found: [patterns]
- dependencies identified: [dependencies]

## Development Approach
- testing: regular

## Validation Commands
- test: `<project test command>`
- lint: `<project lint command>`
- e2e (if any): `<project e2e command>`

## Solution Overview
- high-level approach/architecture, key design decisions and rationale

## Technical Details
- data structures and changes; parameters and formats; processing flow

## Implementation Steps

### Task 1: [specific name — what this task accomplishes]

**Files:**
- Create: `exact/path/to/new_file`
- Modify: `exact/path/to/existing`

- [ ] [specific action with file reference — code implementation]
- [ ] [specific action with file reference — code implementation]
- [ ] write tests for new/changed functionality (success cases)
- [ ] write tests for error/edge cases
- [ ] run tests — must pass before next task

### Task N-1: Verify acceptance criteria
- [ ] verify all requirements from Overview are implemented
- [ ] verify edge cases are handled
- [ ] run full test suite: `<project test command>`
- [ ] run e2e tests if present: `<project e2e command>`

### Task N: [Final] Update documentation
- [ ] update README.md if needed
- [ ] update the repository's agent instruction files (AGENTS.md, CLAUDE.md, .github/copilot-instructions.md — whichever exist) if new patterns were established

## Post-Completion
*Items requiring manual intervention or external systems — no checkboxes, informational only*

**Manual verification** (if applicable): manual UI/UX testing, performance/load testing.
**External system updates** (if applicable): consuming projects, deployment configs, integrations.

## Backlog items
*Unrelated findings, recorded for later — no checkboxes (only when there are items and no `backlog` skill; format in `backlog.md`)*
```

## Rules

- `testing:` is `regular` (code first, then tests). Write `tdd` only when the user explicitly
  asked for TDD.
- Take the Validation Commands from the repository's instructions/README/CI config. If none can
  be found, ask the user in the interview; never guess.
- Each task is ONE logical unit with a specific name, a `**Files:**` block, about 5 checkboxes,
  and tests as SEPARATE checklist items ending the task. Tests cover success and error cases.
- Every task leaves the test suite green. Order the tasks so that no test has to wait for a
  later task; if two pieces cannot pass on their own, they belong in one task.
- If the project has e2e tests, add or update them in the same task as the related code.
- Checkbox items are lowercase imperative sentences.
- Only `Implementation Steps` has checkboxes. `Post-Completion` holds what needs external action;
  `Backlog items` holds unrelated findings. Neither has checkboxes.
- **Number all tasks with real sequential integers.** "Task N-1" / "Task N" above are
  placeholders: with 4 implementation tasks they become "Task 5: Verify acceptance criteria" and
  "Task 6: [Final] Update documentation". Never write the literal "Task N".
- Task headers must be `### Task <number>: <title>` — exec finds work by these headers, in file
  order. A task discovered during exec is inserted right after the task that found it, numbered
  `<n>.<k>` and marked ➕: `### Task 3.1: ➕ <title>`.
