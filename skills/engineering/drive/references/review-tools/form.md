# Review tool: built-in form

Always available: the user reads the plan file, edits it directly if they want, and answers a
form (**ask**).

## One round

1. Snapshot the plan so later edits can be diffed:
   `SNAP="$(mktemp "${TMPDIR:-/tmp}/plan-rev-XXXXXX").md"` and `cp <plan> "$SNAP"`.
2. Tell the user the plan path and that they may edit the file directly.
3. **Ask** with two fields:
   - `decision` (enum, default `approve`): `approve` — "Approve the plan", `edited` — "I edited
     the file"
   - `comments` (string, no default, optional): comments or questions
4. Result:
   - `edited` → run `diff -u "$SNAP" <plan>`. The diff is the user's intended change: keep it and
     reconcile the rest of the plan with it. Any comments count as **annotations**.
   - comments given → **annotations**.
   - `approve` with no comments → **approved**.

## Cleanup

Delete this review's snapshots.
