# Backlog items

Something found along the way that needs attention but is **not part of the current work** (a
bug in nearby code, tech debt, a missing test elsewhere, a doc gap, a risky pattern) must not be
fixed in passing and must not be lost. Record it as a backlog item.

Not backlog: anything the current plan or change needs. That stays in scope (a plan task, a
fixer fix, a ➕ task added to the plan).

## Item format

Compact, but enough to pick up later without this session:

```markdown
- **<short title>** — found <YYYY-MM-DD> during <planning | task <n> | review-<n> | review | investigation> of `<plan stem or target>`
  - where: `path/to/file:line` (or the component)
  - what: <1-2 sentences: the problem as observed, with the evidence>
  - why it matters: <impact or risk>
  - next step: <suggested fix or what to check first>
```

## Where it goes

1. If a backlog skill is available in this session (adapter: *Skill files* gives its name), use
   it to create each item (pass the item text above), and note the created reference.
2. Otherwise, add the item to the plan's `## Backlog items` section (create the section at the end
   of the plan, after Post-Completion). Use bullets only, no checkboxes and no `### ` headings, so
   exec never mistakes an item for a task.
3. With no plan (review/investigate tracks) and no `backlog` skill: list the items under
   **Backlog items** in the final report and offer to save them with the findings.

Skip an item that is already recorded (same place, same problem).

## When

- **Planning** (discovery, question rounds, AI critique, user review): record items as you find
  them. If the plan file does not exist yet, keep them and add them when you write it.
- **Exec**: subagents never record items themselves. They append `- [backlog] <item text>` lines to
  the progress log. At completion the orchestrator records every `[backlog]` line (see `exec.md`).
  A backlog skill may ask questions, and exec asks nothing until it has reported: in an
  unattended run the items go into the plan's `## Backlog items` section, never to the skill; in
  an interactive session they go to the skill only after the final report.
