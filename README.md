# skills

Agent skills shared across the team. Each skill is a directory with a `SKILL.md` and its
reference files, grouped by category:

```
skills/<category>/<skill>/SKILL.md
```

| Skill | Category | What it does |
|---|---|---|
| [`drive`](skills/engineering/drive/SKILL.md) | engineering | Plan → plan review → execute with subagents and multi-phase code review. Also resumes a plan, reviews code (branch, PR, uncommitted changes) and investigates issues. |
| [`backlog`](skills/engineering/backlog/SKILL.md) | engineering | Deferred-work items in `docs/backlog/`, one file per item: add, list, triage, fix or drop. drive files its out-of-scope findings here. |
| [`handoff`](skills/engineering/handoff/SKILL.md) | engineering | Writes down what only the current session knows, in `docs/handoffs/`, and prints a prompt that resumes the work in any agent. |

## Supported harnesses

- **GitHub Copilot CLI**
- **Claude Code**
- **Antigravity CLI** (`agy`)
- **Codex CLI** — `handoff` only

drive picks its harness at load time and reads the matching adapter under
`references/harness/`. Anywhere else it says it is unsupported and stops. handoff needs nothing
harness-specific, so it has no adapters.

## Install

Clone once, then symlink each skill into the harnesses you use. Symlinks keep every harness on
the same source, so `git pull` is the whole update.

```sh
git clone https://github.com/nilcolor/skills.git ~/code/skills
cd ~/code/skills

mkdir -p ~/.copilot/skills ~/.claude/skills ~/.gemini/config/skills
for s in drive backlog handoff; do
  ln -s "$PWD/skills/engineering/$s" ~/.copilot/skills/$s          # GitHub Copilot CLI
  ln -s "$PWD/skills/engineering/$s" ~/.claude/skills/$s           # Claude Code
  ln -s "$PWD/skills/engineering/$s" ~/.gemini/config/skills/$s    # Antigravity CLI
done
```

Check they loaded:

- Copilot: `copilot skill list | grep -E '^  (drive|backlog) -'`
- Claude Code: `/drive` and `/backlog` show up in the slash-command list.
- Antigravity: `agy -p 'Do not call tools. Quote your Available skills entries for drive and backlog.'`
  If a plugin also lists a `backlog` (agy shows plugin skills under their bare name), drive
  ignores it and uses the one outside `plugins/`.

If you used older planning skills that cover the same ground, disable them so "plan this
feature" doesn't trigger two skills (Copilot: `copilot skill disable <name>`).

### Codex

```sh
mkdir -p ~/.agents/skills
ln -s "$PWD/skills/engineering/handoff" ~/.agents/skills/handoff
```

## drive

### Requirements

- `git`
- `gh`, authenticated — the review track on PRs, and opening a draft PR after exec
- `jq` — Claude Code only, to find the revdiff launcher in the plugin registry
- `python3` 3.9 or later — only for the dashboard

### Optional integrations

drive uses these when it finds them and falls back quietly when it doesn't:

| Integration | Used for | Without it |
|---|---|---|
| Plannotator | plan review in the browser (first choice) | revdiff, else the built-in form |
| revdiff (skill or plugin; in Antigravity, the skill at `~/.gemini/config/skills/revdiff`) | plan review in a TUI overlay, with rolling rounds | built-in form |
| `twg` / `twg-jira` skills | fetching a ticket's summary and acceptance criteria | asks you for the summary |
| the `backlog` skill (this repo) | recording unrelated findings as `docs/backlog/` files, left uncommitted | they go into the plan's `## Backlog items` section |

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
- **Claude Code** and **Antigravity**: exec runs in the session. Pick a permission mode that
  allows edits and commands (shift+tab), or prompts will pause it.

### Dashboard

`drive-dash` serves a page that shows a run as it happens: the current stage, the tasks, the
subagents at work, review rounds with their findings, decisions, backlog items and commits.

Put it on your `PATH` once, from this repository:

```sh
mkdir -p ~/.local/bin
ln -s "$PWD/skills/engineering/drive/scripts/drive-dash" ~/.local/bin/drive-dash
```

| Command | Shows |
|---|---|
| `drive-dash --open` | the runs of the current repository, in the browser |
| `drive-dash --open ~/code` | the runs of every repository below `~/code`; leave it running, new runs show up |
| `drive-dash --json` | the same data as JSON, without a server |

drive never starts it. The handoff question and the final report both contain the command.

- It only reads, and listens on `127.0.0.1:4711` (`--port` changes that).
- It covers exec. The interview and the plan review are not shown, and neither are the review and
  investigate tracks.
- The reviewers of a round show as running until all of them are back.
- It cannot see a permission prompt. After 10 minutes without a sign of life it says the run may be
  waiting for you.
- Runs from before the dashboard existed show up with less detail: no times per stage, no subagents.

The data comes from the progress log, the plan, git and `<plan>.events.jsonl`, which drive writes
next to the progress log in `.git/drive/`. In a session that asks before running commands, those
writes ask too.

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

## backlog

| You say | What happens |
|---|---|
| `/backlog` | lists the items, `worth: yes` first, and offers to fix or drop one |
| `/backlog <slug>` | briefs one item and asks fix or drop |
| `/backlog --all` | walks every item to a decision, one at a time |
| "add to backlog: …" | writes the item, without asking |

New items are written in the current checkout and never committed: they show up as untracked
files, so you decide where they land. The skill commits only when you ask. A fix deletes its item
in the same commit.

## handoff

| You say | What happens |
|---|---|
| `/handoff` | writes `docs/handoffs/YYYYMMDD-HHMM-<slug>.md` and prints the prompt for the next session |
| `/handoff finish the CSV writer` | the same, with the content chosen for that next step |

In Codex it is `$handoff`. It runs only when you call it by name.

The file is left uncommitted; commit it, ignore it or delete it once the work is picked up. It is
written without secrets and personal data, but read it before you share it.

## Contributing

`main` is protected: branch, open a PR. Keep the skill core harness-neutral; anything specific
to one harness (tool names, agent types, paths) goes in that harness's adapter.

Run `scripts/check-skills.sh` before opening a PR: every `skills/<category>/<skill>/` directory
must have a `SKILL.md` whose frontmatter is opened and closed by `---` lines, has a `name` that
is lowercase letters, digits and single hyphens, ≤64 characters and matches the directory, and a
non-empty `description` of ≤1024 bytes. Its tests are in `scripts/test-check-skills.sh`. The
`check-skills` workflow runs both, plus shellcheck, on every PR.

drive's own scripts have tests too: `bash scripts/test-drive-event.sh` and
`python3 scripts/test-drive-dash.py`. The dashboard has to run on Python 3.9, which macOS ships
(`/usr/bin/python3`), with the standard library only. CI runs both files.

## License

[MIT](LICENSE). Third-party material and its licenses: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
