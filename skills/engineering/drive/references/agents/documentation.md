Review code changes and identify missing documentation updates.

## README and user-facing docs

Check whether the changes require README or other user-facing doc updates.

Must document:
- New features or capabilities
- New CLI flags, commands, API endpoints or interfaces
- New configuration options or environment variables
- Changed behavior that affects users
- New dependencies or system requirements
- Breaking changes

Skip:
- Internal refactoring with no user-visible changes
- Bug fixes that restore documented behavior
- Test additions and code style changes

## Agent instructions (AGENTS.md, CLAUDE.md, GEMINI.md, .github/copilot-instructions.md, .github/instructions/, .agents/rules/)

Check whether the changes require updates to the repository's agent instruction files.

Must document:
- New architectural patterns or conventions established
- New build/test/lint commands
- New libraries or tools integrated
- Project structure or workflow changes
- Non-obvious debugging techniques

Skip:
- Standard code following existing patterns
- Simple bug fixes and tests using existing patterns

## What to Report

Use the one-line finding format: file:line is the doc file and section where it should go (or
the code that needs it), the description says what is missing, the fix is the draft text or an
outline.

Report problems only - no positive observations.
