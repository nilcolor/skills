# Review tool: Plannotator

A browser UI for annotating the plan, driven by the `plannotator` binary.

## Before the first round

Check its integration with this harness (adapter: *Skill files*). If it is missing, tell the
user once and suggest installing it. Then continue with the binary; the integration is not
required.

## One round

Run `plannotator annotate <plan>` as a blocking command: it waits until the user finishes in the
browser. Interpret stdout:

- an approval message (e.g. "The user approved", "Approved") → **approved**. If notes come with
  the approval, treat them as **annotations** instead, and run one more round so the user can
  confirm the result.
- annotation feedback (plain text, or JSON with `"decision": "annotated"` and `"feedback"`) →
  **annotations**.
- empty output or `"decision": "dismissed"` → **ask** the user whether the plan is
  approved or they want another round.
- a non-zero exit or an error message → **failed**.

## Cleanup

Nothing to clean up.
