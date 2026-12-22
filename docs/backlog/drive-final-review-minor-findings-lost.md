---
worth: later
added: 2026-12-22
---
# minor findings of the final review are not saved

`review-phases.md` phase 3 reports MINOR findings without fixing them, and nothing writes them down: they are only in
the terminal. The dashboard shows their count (the `findings` event), not their text.

Fix: let the orchestrator append them to the progress log, e.g. as `- [minor] <finding>` lines under
`### review-3`, and show that tag in `drive-dash`.
