# Harness: Antigravity CLI

## Ask

`ask_question` takes a list of questions, each with a `question` and at least 2 string
`options`. There are no field types, defaults or headers: the recommended option comes first,
and the UI adds "Other" for a typed answer, which is the user's decision. One form = ONE call,
one question per field, in field order:

- `question`: the field's full question, standing on its own (for an interview round, the
  `Q<n>` text including the recommendation).
- `enum` → one option per value, the default first, prefixed with `(Recommended) `.
- `boolean` → options `Yes — <what yes does>` and `No — <what no does>`, a few words each, the
  default first, prefixed with `(Recommended) `. `No` with no specific alternative becomes
  `No — I'll say what instead`.
- `string` → the default as the first option, prefixed with `(Recommended) `, plus the most
  likely alternative (e.g. the current branch); other values come in through "Other". A free-text
  field with no default (e.g. comments) is not a question of its own: the user types it as
  "Other" in the question it belongs to, and the question says so.
- Leave out fields that an earlier answer made irrelevant.

The tool's own advice to ask yes/no questions in plain text does not apply: every drive question
goes through `ask_question`.

## Subagents

Spawn with `invoke_subagent`: `TypeName`, `Role` (2-5 words, e.g. `task 3 worker`), `Prompt`.
Do not pass `Model` or `Workspace`: the defaults keep the session's model and the same checkout,
so workers' commits land on the branch exec is on.

| Kind | `TypeName` |
|---|---|
| worker | `self` |
| explorer | `research` |
| critic | `research` |
| reviewer | `research`, prompt = preamble + role file |
| security reviewer | `research`, prompt = preamble + `agents/security.md` |

`research` runs in a read-only sandbox that still runs shell commands (`git diff`, `git log`)
but has no network.

- Every subagent runs in the background, and its final reply arrives on its own as a message
  with the full text. There is nothing to poll or read.
- Sync: one `invoke_subagent` call, then stop calling tools until its reply arrives.
- In parallel: all `invoke_subagent` calls in ONE turn, then stop calling tools until every
  reply has arrived. Never assume or predict a result.
- A subagent that messages for guidance gets its answer through `send_message`, from the plan
  and the rules its prompt already has. Never pass the question on to the user during exec.

## Blocking command

`OUT="$(mktemp "${TMPDIR:-/tmp}/drive-out-XXXXXX")"`, then run
`<command> > "$OUT" 2> "$OUT.err"; echo "DRIVE_EXIT=$?" >> "$OUT"` with `run_command`,
`WaitMsBeforeAsync` 10000 and `BypassSandbox: true`. Always bypass the sandbox here, despite the
general preference for it: inside it a review tool cannot open the browser, write its own state
under `~`, or reach the terminal's socket, and the round half-works. It moves to the background
as a task; `$OUT.err` already holds its stderr. Stop calling tools until its completion
notification, then read `$OUT` (stdout, then the `DRIVE_EXIT=` line) and `$OUT.err`.
Never start a second instance while one runs; `manage_task` with `status` says whether it still
does. Delete both files afterwards.

## Todo list

None outside plan mode, and exec never runs in plan mode: skip it.

## Unattended runs

Print mode (`agy -p`) has nobody to answer questions; treat it as unattended. An interactive
session has no autopilot switch, so exec runs in the session.

Handoff `mode` field: `here` — "Implement now, in this session (recommended)", `later` — "Keep
the plan for later". Default `here`.

Before exec starts, unless the session already runs in `auto` mode or with
`--dangerously-skip-permissions`, say in one line that exec asks nothing, and permission prompts
will still pause it (shift+tab cycles the modes).

## Plan mode

Antigravity's plan mode (`/plan`, `--mode plan`) allows research and its own plan artifact until
the user approves, and has no tool to leave it. That artifact is not a drive plan: never create
one for drive. Discovery and question rounds can run in plan mode. Before the first file write
(the plan file), **ask** one boolean, default `true`: "Write the plan to `<plan path>`? Plan mode
needs your approval before drive writes files." If the user says no, stop.

## Skill files

- `SKILL_DIR`: the directory of this skill's `SKILL.md`, from its exact path in the "Available
  skills" list. Do not resolve symlinks.
- Backlog skill: plugin skills are listed under their bare name, so `backlog` can appear more
  than once. The `backlog` skill is the entry whose path is not inside a `plugins/` directory;
  with no such entry it is not available.
- revdiff launcher: `~/.gemini/config/skills/revdiff/scripts/launch-revdiff.sh`. revdiff has no
  Antigravity plugin.
- Plannotator integration: a `plannotator` skill is available in this session, or
  `agy plugin list 2>/dev/null | grep -qi plannotator` succeeds. With neither, suggest
  installing Plannotator.
