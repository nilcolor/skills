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

1. If the `backlog` skill is available in this session (a skill named exactly `backlog`; a
   plugin's `<plugin>:backlog` is a different skill and is never used; where the harness lists
   plugin skills under their bare name, the adapter's *Skill files* says which entry it is), hand it the items (the
   text above). It writes them to `docs/backlog/` in the current checkout without asking, never
   commits them, and reports the files. Keep that list for the final report.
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
  the progress log. At completion the orchestrator records every open `[backlog]` line as
  described above, before archiving the plan (see `exec.md`). A line whose issue a later fixer
  fixed is not recorded; it goes into the final report as fixed.
