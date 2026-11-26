# skills

Agent skills shared across the team. Each skill is a directory with a `SKILL.md` and its
reference files, grouped by category:

```
skills/<category>/<skill>/SKILL.md
```

| Skill | Category | What it does |
|---|---|---|
| [`drive`](skills/engineering/drive/SKILL.md) | engineering | Plan → plan review → execute with subagents and multi-phase code review. Also resumes a plan, reviews code (branch, PR, uncommitted changes) and investigates issues. |

## Supported harnesses

- **GitHub Copilot CLI**
- **Claude Code**

A skill picks its harness at load time and reads the matching adapter under
`references/harness/`. Anywhere else it says it is unsupported and stops.

## Install

Clone once, then symlink each skill into the harnesses you use. Symlinks keep every harness on
the same source, so `git pull` is the whole update.

```sh
git clone https://github.com/nilcolor/skills.git ~/code/skills
cd ~/code/skills

# GitHub Copilot CLI
mkdir -p ~/.copilot/skills
ln -s "$PWD/skills/engineering/drive" ~/.copilot/skills/drive

# Claude Code
mkdir -p ~/.claude/skills
ln -s "$PWD/skills/engineering/drive" ~/.claude/skills/drive
```

Check it loaded:

- Copilot: `copilot skill list | grep '^  drive -'`
- Claude Code: `/drive` shows up in the slash-command list.

If you used older planning skills that cover the same ground, disable them so "plan this
feature" doesn't trigger two skills (Copilot: `copilot skill disable <name>`).

## drive

### Requirements

- `git`
- `gh`, authenticated — the review track on PRs, and opening a draft PR after exec
- `jq` — Claude Code only, to find the revdiff launcher in the plugin registry

### Optional integrations

drive uses these when it finds them and falls back quietly when it doesn't:

| Integration | Used for | Without it |
|---|---|---|
| revdiff (skill or plugin) | plan review in a TUI overlay, with rolling rounds | next tool in line |
| Plannotator | plan review in the browser | built-in form |
| `twg` / `twg-jira` skills | fetching a ticket's summary and acceptance criteria | asks you for the summary |
| a `backlog` skill | recording unrelated findings | they go into the plan's `## Backlog items` section |

### Usage

| You say | Track |
|---|---|
| `/drive plan RS-1234`, `/drive add CSV export to reports` | build: interview → plan → plan review → handoff → exec |
| `/drive resume docs/plans/20261124-rs-1234-export-row-limit.md` | resume an in-flight or saved plan |
| `/drive review`, `/drive review PR 42` | code review of the branch, a PR, or uncommitted changes |
| `/drive investigate why exports time out` | evidence-first investigation, no code changes |

All questions are asked before exec starts; exec itself asks nothing.

- **Copilot**: the handoff can switch to autopilot. Run `/allow-all` first, because autopilot
  denies every permission prompt.
- **Claude Code**: exec runs in the session. Pick a permission mode that allows edits and
  commands (shift+tab), or prompts will pause it.

### Plans and branches

- Plans are written to `docs/plans/YYYYMMDD-[<ticket>-]<slug>.md` and moved to
  `docs/plans/completed/` when done.
- The branch is the file name minus the date and `.md`: `rs-1234-export-row-limit`.
- With a ticket key, commits and the PR title start with `RS-1234: `.
- drive checks `git check-ignore` before touching the plan. A plan the repo ignores (in its own
  `.gitignore` or your global one) stays local and is never committed. A tracked plan is
  committed only after you confirm.

### Cost

Exec fans out to many subagents: task workers, six parallel reviewers, fixers, re-checks. A
small change (four tasks, ~30 lines) ran about 6½ minutes and ~300 AI credits in Copilot. Expect
real tickets to cost more.

## Contributing

`main` is protected: branch, open a PR. Keep the skill core harness-neutral; anything specific
to one harness (tool names, agent types, paths) goes in that harness's adapter.
