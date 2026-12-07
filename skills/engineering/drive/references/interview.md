# Interview: context, questions, approaches

Goal: reach a shared understanding with the user, then write the plan.

## 1. Ticket

If the request contains something shaped like a ticket key (`[A-Z][A-Z0-9]+-\d+`, e.g.
`RS-1234`; note that `UTF-8` or `SHA-256` match too):

- If the `twg` / `twg-jira` skills are available, load them and fetch the ticket: summary,
  description, acceptance criteria, status, linked issues. Use them as context and to seed the
  plan title and slug.
- If the skills are missing or the fetch fails, say so in one line and **ask** (enum):
  `summary` — "It is a ticket; here is its summary" (freeform), `no-details` — "It is a ticket;
  continue without details", `not-a-ticket` — "Not a ticket".
- The key becomes `TICKET` (plan file name, `**Ticket:**` line, commit and PR prefix) only if
  the fetch succeeded or the user confirmed it is a ticket. Otherwise there is no ticket.

## 2. Quick discovery

Use direct searches and file reads, up to about 5 files:

- feature: the feature area, 1-3 relevant files, key directories
- bug fix: grep the error/function, read the file(s), `git log --oneline -5 -- <path>`
- refactor/migration: the area, 2-3 key files, references/dependencies
- generic: `git status`, `git log --oneline -5`, the repo instruction files

Also find the repository's test/lint commands (repo instruction files, README, CI config).

If a question needs a deeper fact (several independent areas, call chains across the codebase),
dispatch an explorer subagent with a complete, self-contained prompt instead of asking the user.
Do not block the round on it: ask the questions that do not depend on that fact now.

Summarize the context for the user in 3-5 bullets. Anything you notice that is unrelated to this
work but needs attention becomes a backlog item (`backlog.md`).

## 3. Question rounds

Map the open decisions as a tree: every decision has the decisions that hang off it. The
**frontier** is every decision whose prerequisites are settled. Each round asks the whole frontier
at once, never a question whose answer depends on another question in the same round.

Typical first-round decisions: goal, scope (in/out), constraints. Later rounds follow from the
answers. Derive the plan title yourself; the plan review is where the user corrects it.
Do not ask about the testing approach: it is always code first, then tests.
Use TDD only when the user explicitly asks for it.

Put a round in ONE **ask** form, one field per question, keyed `Q1`, `Q2`, … in order:

- Write each question in this format (separate questions with `---` where they share one
  message):

  ```
  ❓ **Q1** - **<question title>**: <question body, options if any>

  ➡️ <recommended answer>
  ```

  The title is a topic (`PDF detection`), never a what/which/how question. A boolean's body is
  the concrete proposal and ends in a question that "yes" answers by accepting it
  (`… inline parts included. Go with this?`).
- Use an enum (default = recommendation) when there are concrete alternatives, even if one is
  clearly better: `Type or extension | Type only | Extension only`, not "Type or extension?
  Yes/No". Use a boolean (default `true`) only when the alternative is "something else, the user
  says what". One decision per question: split a proposal that bundles two. Freeform answers
  are the user's decision.

Number questions continuously across rounds (Q1…Q5, then Q6…). After each round, recompute the
frontier and ask the next round. Stop when the frontier is empty: every branch visited, nothing
silently assumed. Do not add a separate "confirm the understanding" round: the plan review is
that confirmation.

## 4. Approaches

When more than one reasonable approach exists, present 2-3 with trade-offs, recommended first and
explained, as a round (enum field). Skip this when the approach is obvious, the user already named
one, or it is a bug fix with a clear solution.

## 5. Write the plan

Follow `plan-format.md` for naming and structure. Write the file (in plan mode, see the adapter's
*Plan mode* first), tell the user the path, then continue with `plan-review.md`.

## Principles

- YAGNI. Prefer duplication over premature abstraction when unsure, and ask.
- Lead with a recommendation and explain why. The user decides.
- Every task delivers tests, and all tests must pass before the next task.
