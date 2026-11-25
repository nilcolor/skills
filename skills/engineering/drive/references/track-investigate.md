# Investigate track

Find out what is going on, with evidence, before anyone plans a fix.

## 1. Frame

- Restate the question in one line: the symptom, where it shows up, and what "explained" means.
- Ticket key in the request → fetch it as described in `interview.md`.
- If something only the user knows is missing (environment, how to reproduce, when it started),
  ask it as a question round (`interview.md` format). Look everything else up yourself.

## 2. Gather evidence

- Use direct tools for a single line of inquiry. Use explorer subagents for several independent
  threads, in parallel, each with a complete self-contained prompt and a clear stop condition.
- Reproduce when possible: run the failing test or command and capture the exact output. Use
  only read-only commands and test runs — no code changes, commits or data mutations.
- Use `git log -S` / `git log -L` / `git blame` to find when and why the behavior was introduced.
- Form hypotheses and check each one against the evidence. Drop those it contradicts.

## 3. Report in chat

```
## Findings: <question>
**Summary**: <2-3 sentences>
**Root cause** (confidence: high/medium/low): <explanation>
**Evidence**:
- <file:line or command output> — <what it shows>
**Ruled out**: <hypotheses and why>
**Options**:
1. <fix or next step> — <trade-off>   (recommended first)
**Open questions**: <anything unresolved>
**Backlog items**: <unrelated issues noticed along the way (`backlog.md`)>
```

## 4. What next

**Ask** (enum, default `plan`):
- `plan` — "Turn this into a build plan": start `interview.md`. The findings are the discovery
  context, so skip discovery already done and start the question rounds.
- `save` — "Save the findings": write them to `docs/designs/YYYYMMDD-<slug>.md`. If git tracks
  that path (`git check-ignore -q`), ask (boolean) whether to commit it. If it is ignored, just
  say it stays local.
- `nothing` — "Nothing, the report is enough".
