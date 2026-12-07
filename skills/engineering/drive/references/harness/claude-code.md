# Harness: Claude Code

## Ask

`AskUserQuestion` takes 1-4 questions per call and 2-4 options per question. The user can
always pick "Other" and type an answer; that is their decision. Map each field to one question:

- `question`: the field's full question, standing on its own (for an interview round, the
  `Q<n>` text including the recommendation). `header`: at most 12 characters, e.g. `Q3 scope`
  or the field name.
- `enum` → one option per value, the default first with ` (Recommended)` appended to its label.
- `boolean` → options `Yes` and `No`, the default first with ` (Recommended)`. Each option's
  `description` says what that answer does in a few words: `Yes` restates the proposal, `No`
  says what happens instead, or "Pick Other to say what instead" when nothing specific does.
- `string` → the default as the first option with ` (Recommended)`, plus the most likely
  alternative (e.g. the current branch); other values come in through "Other". A free-text
  field with no default (e.g. comments) is not a question of its own: the user types it as
  "Other" in the question it belongs to, and the question says so.
- A form with more than 4 fields → consecutive calls in field order, up to 4 fields each. Leave
  out fields that an earlier answer made irrelevant.

## Subagents

Spawn with the `Agent` tool. Do not pass `model`: subagents use the session's model.

| Kind | `subagent_type` |
|---|---|
| worker | `general-purpose` |
| explorer | `Explore` |
| critic | `general-purpose` |
| reviewer | `general-purpose`, prompt = preamble + role file |
| security reviewer | `general-purpose`, prompt = preamble + `agents/security.md` |

- Sync: one `Agent` call; wait for its result before doing anything else.
- In parallel: all `Agent` calls in ONE response; wait until every result has arrived.
- Agents may run in the background and report through completion notifications. Wait for them;
  never assume or predict a result.

## Blocking command

Run it with the Bash tool, `run_in_background: true` and `timeout: 7200000` (a review can
outlast the default limit for background commands), appending `; echo "DRIVE_EXIT=$?"` so
the output records the exit code. Wait for the completion notification (do not poll or sleep),
then read the output file named in the tool result: stdout, then the `DRIVE_EXIT=` line. Never
start a second instance while one runs.

## Todo list

The session task list (`TaskCreate` / `TaskUpdate`, or `TodoWrite`), when one of those tools
is available. Otherwise skip it.

## Unattended runs

A headless run (`claude -p`) has nobody to answer questions; treat it as unattended. An
interactive session has no autopilot switch, so exec runs in the session.

Handoff `mode` field: `here` — "Implement now, in this session (recommended)", `later` — "Keep
the plan for later". Default `here`.

Before exec starts, unless the session's permission mode already allows edits and commands
(auto, bypass permissions), say in one line that exec asks nothing, and permission prompts will
still pause it (shift+tab cycles the modes).

## Plan mode

Claude Code's plan mode blocks file writes, and its plan file is not a drive plan. Discovery and
question rounds can run in plan mode. Before the first file write (the plan file), call
`ExitPlanMode` with a short note naming the file drive is about to write; if the user does not
approve, stop. Never put the drive plan itself into `ExitPlanMode`.

## Skill files

- `SKILL_DIR`: the "Base directory for this skill" path shown when the skill loads.
- revdiff launcher, the first that exists:
  - `~/.claude/skills/revdiff/scripts/launch-revdiff.sh`
  - the installed plugin's copy, `<installPath>/.claude-plugin/skills/revdiff/scripts/launch-revdiff.sh`,
    with `installPath` from the plugin registry (empty output = not installed):
    `jq -r '[.plugins | to_entries[] | select(.key | startswith("revdiff@")) | .value[0].installPath] | first // empty' ~/.claude/plugins/installed_plugins.json 2>/dev/null`
    Do not scan `~/.claude/plugins/cache`: it keeps stale versions, and other plugins can carry
    their own copies.
- Plannotator integration: a `plannotator` skill is available in this session, or
  `claude plugin list 2>/dev/null | grep -qi plannotator` succeeds. With neither, suggest
  installing Plannotator.
