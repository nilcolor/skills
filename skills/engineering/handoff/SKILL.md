---
name: handoff
description: Save what only this session knows - state, decisions, dead ends, next steps - to a file in docs/handoffs/, and print a prompt that resumes the work in a new session of any coding agent. Use only when the user invokes it by name, e.g. "/handoff" or "$handoff".
argument-hint: "[what to do next]"
disable-model-invocation: true
---

# Handoff

Someone else is taking over: an agent that may run in a different harness and sees none of this session,
only the file you leave, the repository, and whatever that file points to.

So the file's job is to carry what exists *only* in this session: why things are the way they are, what
was tried and dropped, what the user asked for along the way. The rest can be looked up.

Text after the skill name says what comes next. Let it decide what goes in and in what order, and give
other unfinished work one line each so it isn't lost.

Don't ask questions; put what is unclear under open questions.

## Gather

Check the current state instead of recalling it: the date and time, the branch, uncommitted and unpushed
changes, open PRs this session touched, and anything still running that it started. If this session itself
started from a handoff, carry over what still holds, so the next agent has one document to read, not a chain.

## Write

Save to `docs/handoffs/YYYYMMDD-HHMM-<slug>.md` at the root of the current checkout, where the slug names
the work. Outside a repository, use the current directory as the root. Don't stage or commit the file: whether
it belongs in history is the user's call.

Use these sections, leaving out any with nothing to say:

```markdown
# Handoff: <the work>

Written <YYYY-MM-DD HH:MM timezone>, on branch `<branch>` at `<short sha>`.
This is a snapshot. Compare it with the repository and any linked PR or ticket first, and trust those
where they differ.

## Goal
What the user wants in the end, and what the next session is for.

## State
Done, in progress, not started. For finished work, how it was checked, or that it wasn't.
Uncommitted changes, stashes and running processes.

## Decisions
What was chosen and why, including what was rejected. Mark the user's own decisions and preferences:
the next agent must not reopen those on its own.

## Dead ends
What was tried, how it failed, and why, so nobody repeats it.

## Open questions
What is unresolved, and who or what can settle it.

## Next steps
In order. The first one is concrete enough to start on right away.

## References
Paths and URLs, each with a few words on what it is for.

## Useful skills
Which ones help, and at which step.
```

- **Link to what is already written down.** If a file, commit or ticket says it, one line saying where is
  enough. The exception is anything the next agent can't reach, such as a file in a temporary directory or
  this harness's private storage: put the part that matters into the document.
- **Separate facts from guesses.** The next agent can't tell what you verified from what you assumed unless
  you say so.
- **Leave out secrets and personal data**: keys, tokens, passwords, names and contact details of people,
  customer data. Say where a credential comes from (`STRIPE_KEY` in `.env`), never its value.
- **Name only skills you can see in this session**, by plain name. The next harness may not have them, so
  say what each one is for.
- **Keep it short.** One or two pages is usually plenty; a long handoff gets skimmed. Cut the story of how
  the session went and keep what changes the next agent's actions.

Then reread it as someone who has seen nothing else. Fix any "as discussed", unexplained shorthand, or step
that needs context the document lacks.

## Finish

Reply with the document's path, a note that it is uncommitted, and a prompt in a code block for the user to
paste into the next session. Plain words only, with no slash commands or tool names, since any agent may
receive it. For example:

```text
Read /abs/path/docs/handoffs/20260314-1720-export-row-limit.md and continue the work it describes.
Check that its state still holds before relying on it. Start with: <first next step>.
```
