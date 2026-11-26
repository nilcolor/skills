# Review track

Review code without a plan, then let the user choose what happens to the findings.

## 1. Target

Infer it from the request. Ask only if unclear.

| Target | How reviewers see it | `CONTEXT` |
|---|---|---|
| **branch** (default) — current branch vs the default branch, including uncommitted changes | `git diff $(git merge-base BASE_REF HEAD)` (commits plus working tree) plus untracked files from `git status --porcelain` (`BASE_REF` as in `exec.md`; default branch detection as in `handoff.md`) | `git log --oneline BASE_REF..HEAD`, plus the ticket when the branch name or commits contain a key |
| **PR** — a number or URL | `gh pr diff <n>` (correct base, works for forks; no checkout). For full files at the PR head: `git fetch origin pull/<n>/head:refs/drive/pr-<n>`, then `git show refs/drive/pr-<n>:<path>`. If that fetch fails, reviewers use the diff only — never local files — and the report says the review was diff-only. | `gh pr view <n> --json title,body,baseRefName,headRefName,url` |
| **uncommitted** — only the local changes: "my changes", "what I have locally" | `git diff HEAD` plus untracked files from `git status --porcelain` | the user's description |

Untracked files under `docs/backlog/` are backlog items left uncommitted on purpose, not part of the
change: leave them out of the review.

If the request has a ticket key, fetch it as described in `interview.md` and add it to `CONTEXT`.

## 2. Review

Run phase 1's comprehensive round from `review-phases.md` (role reviewers + security), with `PROGRESS_LOG = none`, a single pass. Show the merged findings. If they are
clean, say so and stop. Findings about code the change neither touches nor needs are backlog
items (`backlog.md`), not part of the fix or the PR comments.

## 3. What next

**Ask** (enum):
- `fix` — "Fix them locally"
- `post` — "Post as PR review comments" (only for PR targets)
- `nothing` — "Nothing, the report is enough" (default)

### Fix locally

- **uncommitted**: run the fixer in place with `COMMIT_MODE = no-commit`, `CARRIED = none`.
- **branch**: run the fixer in place with `CARRIED = none`; the reviewed change includes the
  uncommitted files, so the fixer may edit them too.
  - Working tree clean → `COMMIT_MODE = commit`. Commit rule: the ticket prefix, or the
    repository's style.
  - Working tree dirty → `COMMIT_MODE = no-commit`: the fixes stay uncommitted next to the
    user's own changes, and nothing of theirs ends up in a drive commit. Say so.
- **PR**:
  - Already on the PR's branch (`headRefName` = current branch) → fix in place, as for
    **branch**; skip the form below.
  - Otherwise ask in one form: worktree at `.worktrees/pr-<n>` (boolean, default `false`) and,
    only when `git status --porcelain` is not empty, uncommitted changes `carry` / `stash` /
    `abort`. Apply the answers before touching any checkout:
  - `abort` → stop. `stash` → `git stash push -u -m "drive: pr-<n>"` and report it.
    `carry` → forces in-place (say so).
  - In place: `gh pr checkout <n>` (handles fork PRs and push settings).
  - Worktree: ignore `.worktrees/` as in `handoff.md`, then
    `git worktree add --detach .worktrees/pr-<n> HEAD` and run `gh pr checkout <n>` inside it.
  - If checkout fails, stop and report.

  Run the fixer there with `COMMIT_MODE = commit` (`CARRIED` = the dirty paths when `carry`),
  then ask (boolean, default `true`) whether to
  push (`git push`; never force).

After the fixer, show its `FIXES:` section. Do not run another review round unless the user asks.

### Post as PR review comments

1. Map each finding onto `gh pr diff <n>`: a finding on an added or context line becomes an
   inline comment with `side: "RIGHT"` and the new-file line number; one on a removed line uses
   `side: "LEFT"` and the old-file line number. Anything that cannot be mapped to a diff line goes
   into the review body (GitHub rejects the whole review on a bad line).
2. Show what will be posted and confirm with one boolean **ask**.
3. Post one review with `event: "COMMENT"` (never approve or request changes):
   `gh api repos/{owner}/{repo}/pulls/<n>/reviews --input <json>` with
   `{"event":"COMMENT","body":"…","comments":[{"path":"…","line":N,"side":"RIGHT","body":"SEVERITY: …"}]}`
   (`{owner}/{repo}` = the PR's repository from its URL).
   Write the JSON to a temporary file with the file-write tool (not a shell heredoc).
4. Report the review URL.

## Cleanup

Delete `refs/drive/pr-<n>` when done: `git update-ref -d refs/drive/pr-<n>`.
