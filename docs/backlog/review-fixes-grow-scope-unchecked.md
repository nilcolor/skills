---
worth: later
added: 2026-11-27
---
# review fixers grow scope with no brake

Three scratch runs of the same 4-task plan (add `upper` and `trim` to a shell strutil) ended with 15, 22 and 35
checks. In run 3 the review loop swapped `trim`'s parameter expansion for an anchored regex, forced
`LC_ALL=C` in both helpers, and added a 2 s timing test that could be flaky on slow CI. Each fix was defensible.
Together they took the diff well past what the plan asked for, and nothing in `review-phases.md` or
`prompts/fixer.md` pushes back.

Unknown that settles it: whether this happens on real code too (first real-ticket run). If it does, decide where
the brake goes: the reviewer prompts (scope findings to the plan) or the fixer (an out-of-plan hardening becomes a
`[backlog]` line instead of a fix).
