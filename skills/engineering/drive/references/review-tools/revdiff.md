# Review tool: revdiff

A terminal UI opened in an overlay pane. Rounds are rolling: after the first round, each round
shows only what changed since the previous one.

## Launcher

drive ships no launcher; it uses the one from the `revdiff` skill. `LAUNCHER` is the first
existing path from the adapter's *Skill files* list. None exists → revdiff is not available; use
the next tool. The launcher passes its
arguments through to `revdiff`.

## One round

1. Snapshot the current plan: `NEW_SNAP="$(mktemp "${TMPDIR:-/tmp}/plan-rev-XXXXXX").md"` and
   `cp <plan> "$NEW_SNAP"`.
2. Launch it as a blocking command: it waits until the user closes revdiff. Never start a second
   instance.
   - first round: `"$LAUNCHER" --only="$NEW_SNAP" --wrap`
   - later rounds:
     `"$LAUNCHER" --compare-old="$OLD_SNAP" --compare-new="$NEW_SNAP" --collapsed --wrap`
3. Result, by exit code:
   - `0` → **approved**.
   - `10` → **annotations** on stdout. Each starts with `## <snapshot path>:12 ( )` followed by
     the comment. Line numbers refer to the snapshot, which matches the plan at that revision.
     `( )` is an unchanged line, `(+)`/`(-)` mark added/removed lines in compare mode, and
     `(file-level)` is a whole-file note.
   - anything else → **failed** (report the code and stderr; keep `OLD_SNAP`).
4. Before the next round: `OLD_SNAP="$NEW_SNAP"`.

If the round's output is lost, tell the user that its annotations could not be read and relaunch
the same round.

## Cleanup

Delete this chain's `plan-rev-*` snapshots.
