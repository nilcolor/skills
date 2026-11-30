# Review tool: Plannotator

A browser UI for annotating the plan, driven by the `plannotator` binary.

## Before the first round

Check its integration with this harness (adapter: *Skill files*). If it is missing, tell the
user once and suggest installing it. Then continue with the binary; the integration is not
required.

## One round

Run `plannotator annotate <plan> --gate --json` as a blocking command: it waits until the user
finishes in the browser. `--gate` adds the Approve button (plain `annotate` only takes feedback or
a close).

Once it is running, read its output so far and give the user the URL from its
`Plannotator session ready: <url>` line: the browser does not always open. Skip this where the
harness cannot read the output before the command ends.

The result is one JSON record on stdout. Other lines (stderr, where the harness mixes it in) are
not part of it. Go by the record's `decision`:

- `approved` → **approved**. If it carries `feedback` (approved with notes), treat the notes as
  **annotations** instead, and run one more round so the user can confirm the result.
- `annotated` → **annotations**, from `feedback`.
- `dismissed`, or empty output → **ask** the user whether the plan is approved or they want
  another round.
- a non-zero exit, or no such record in the output → **failed**.

## Cleanup

Nothing to clean up.
