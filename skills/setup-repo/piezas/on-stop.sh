#!/usr/bin/env bash
# Stop hook: in a cloud session, the turn does not end while scripts/check.sh fails.
#
# Contract:
# - Does nothing unless CLAUDE_CODE_REMOTE is "true": with a person present, the checks run when
#   they are asked for.
# - Exit 0: the checks pass, or they failed three times in a row and Claude may stop (the person
#   gets a message). Exit 2: they fail, and Claude goes on with the end of their output.
# - Writes /tmp/check.log and /tmp/check.tries (the count of failed tries).
# - Limits: Claude Code cancels a hook after ten minutes, and then the turn ends unchecked. Keep
#   check.sh short, or raise "timeout" in its entry of settings.json. Cloud threads of a Project
#   do not load the hooks of the repo: there, only CI checks.
# - Turn off: remove its entry from "Stop" in .claude/settings.json.
# From "Rethinking Claude Code best practices" (claude.dev, 2026-12-16).
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0
cd "$CLAUDE_PROJECT_DIR" || exit 2
if bash scripts/check.sh > /tmp/check.log 2>&1 < /dev/null; then
  rm -f /tmp/check.tries; exit 0
fi
echo try >> /tmp/check.tries
if [ "$(wc -l < /tmp/check.tries)" -gt 3 ]; then
  rm -f /tmp/check.tries
  echo '{"systemMessage": "scripts/check.sh is still failing after three tries"}'
  exit 0
fi
echo "scripts/check.sh failed:" >&2
tail -n 80 /tmp/check.log | tail -c 8000 >&2
echo "If a check is wrong or you can't reach something, don't work around it. Say what's blocking you." >&2
# Something on stdout, always: with it empty and "no such file" on stderr (a test can print that),
# Claude Code takes the script for missing.
echo "Checks failed"
exit 2
