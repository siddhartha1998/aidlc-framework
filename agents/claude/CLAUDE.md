@AGENTS.md

<!-- Claude Code reads this file; every other agent reads AGENTS.md. Keep the shared rules in
     AGENTS.md and only Claude-specific notes here, so the two never disagree. -->

## Claude Code specifics

- **Guardrails** run as hooks from `.claude/settings.json` (`sh .aidlc/hooks/aidlc-hook.sh
  claude <event>`). A hook denial is final: explain it to the person rather than
  looking for another route to the same action.
- **Workflows** are slash commands: `/start-work`, `/write-story`, `/test-plan`,
  `/story-complete`, … They are generated into `.claude/commands/`. Each one
  follows `.aidlc/workflows/<name>.md`.
- **Reviewer subagents**: `code-reviewer` and `security-reviewer` are read-only. Use them in
  `review-code` (any time) and `story-complete`. The security reviewer is mandatory for
  `high_risk_paths` (see `aidlc.yaml`).
- Use plan mode for any change spanning more than one feature area, and write the plan down
  before editing.

<!-- Add Claude-only notes below (nested CLAUDE.md files next to code are also loaded on demand). -->
