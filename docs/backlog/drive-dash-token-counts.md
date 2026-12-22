---
worth: later
added: 2026-12-22
---
# show tokens per stage in drive-dash

Asked for while building the dashboard and postponed: it needs a reader per harness, for undocumented formats that
can change with any update.

What is on disk, with a timestamp per model call, so it can be matched to the stage times in `<plan>.events.jsonl`:

- Claude Code: `~/.claude/projects/<project>/<session>.jsonl` and `<session>/subagents/agent-*.jsonl`. `message.usage`
  has uncached input, cache read, cache write and output. One message can span several lines, so count by message id.
- Copilot: `~/.copilot/session-state/<session>/events.jsonl`, `session.usage_record`: input, cache read, cache write,
  output, and AI credits. Subagent records carry an `agentId`.
- Antigravity: `~/.gemini/antigravity-cli/brain/<conversation>/.system_generated/logs/transcript.jsonl`: input, cache
  read, output.

Unknown: how to tie a run to its session. Claude Code sets `CLAUDE_CODE_SESSION_ID` for commands, so `drive-event.sh`
could record it. Not checked for Antigravity (`ANTIGRAVITY_CONVERSATION_ID` is in the binary) and not found for
Copilot. Also open: how Antigravity links a subagent's conversation to its parent.

Start with Claude Code only, if a few real runs show it is missed.
