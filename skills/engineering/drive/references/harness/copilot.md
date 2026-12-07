# Harness: GitHub Copilot CLI

## Ask

One form = ONE `ask_user` call:

- `message`: the question text (for an interview round, all numbered questions).
- `requestedSchema`: one property per field, in order. `enum` → `enum` + `default`;
  `boolean` → `type: boolean` + `default`; `string` → `type: string` + `default`. Every property
  gets a `title` (for an interview round, `Q<n> <topic>`); a boolean also gets a `description`
  saying what `true` does in a few words.

## Subagents

Spawn with the `task` tool.

| Kind | `agent_type` |
|---|---|
| worker | `general-purpose` |
| explorer | `explore` |
| critic | `rubber-duck`; if it fails because no complementary model is available, rerun the same prompt with `general-purpose` and say so in one line |
| reviewer | `code-review`, prompt = preamble + role file |
| security reviewer | `security-review`, prompt = preamble only (the agent has its own security instructions) |

- Sync: a `task` call without `mode`.
- In parallel: emit all `task` calls together in ONE response with `mode: "background"`, wait for
  the completion notifications, then read each result with `read_agent`.

## Blocking command

Run it with `initial_wait` 600 and wait for the completion notification. If it outlasts the
wait, it is still running and nothing is lost: do not relaunch. Read stdout and the exit code
with `read_bash` on the same shellId once it completes.

## Todo list

The session `todos` table through the `sql` tool (`INSERT INTO todos (id, title, description)`,
then update the status as work moves).

## Unattended runs

Autopilot (`/autopilot`, or `copilot -p … --autopilot`): questions are auto-answered and any
permission prompt is denied. Treat an autopilot session as unattended.

Handoff `mode` field: `autopilot` — "Implement now, then hand off to autopilot (recommended)",
`here` — "Implement now, in this session", `later` — "Keep the plan for later". Default
`autopilot`.

Handing off (handoff step 5, `mode = autopilot`):

- If the session is in plan mode, call `exit_plan_mode` with a short summary of the exec run and
  `recommendedAction: "autopilot"`, then proceed per the user's choice.
- Otherwise end your turn with exactly these steps for the user:
  1. `/allow-all` — approve tools, paths and URLs for this session; in autopilot, any permission
     prompt is denied.
  2. `/autopilot Continue drive exec of <plan path from the Setup block>`

## Plan mode

Copilot's plan mode and its session `plan.md` are not used for drive plans.

## Skill files

- `SKILL_DIR`: the base directory named in the skill context header.
- revdiff launcher, the first that exists:
  - `~/.copilot/skills/revdiff/scripts/launch-revdiff.sh`
  - the installed plugin's copy. Its directory is `installed-plugins/<marketplace>/revdiff`
    (empty output = not installed):
    `find -L ~/.copilot/installed-plugins -mindepth 2 -maxdepth 2 -type d -name revdiff 2>/dev/null | sort | head -1`
    In it, the first existing of `skills/revdiff/scripts/launch-revdiff.sh` and
    `.claude-plugin/skills/revdiff/scripts/launch-revdiff.sh`. Never search deeper: the package
    also ships a copy for another harness under `plugins/`. Not a shell glob: zsh aborts on a
    glob with no match.
- Plannotator integration: a `plannotator` skill is available in this session, or
  `copilot plugin list 2>/dev/null | grep -qi plannotator` succeeds. With neither, suggest
  installing Plannotator.
