#!/usr/bin/env bash
# Stop hook: in a cloud session, the turn does not end while scripts/check.sh fails.
#
# Contract:
# - Does nothing unless CLAUDE_CODE_REMOTE is "true": with a person present, the checks run when
#   they are asked for.
# - Exit 0: the checks pass, or they failed three times in a row and Claude may stop (the person
#   gets a message). Exit 2: they fail, and Claude goes on with the end of their output, the number
#   of the try and, if they were cut, the time limit: a limit Claude can't see ends work early.
# - Writes /tmp/check.log and /tmp/check.tries (the count of failed tries).
# - Limits: Claude Code cancels a hook after ten minutes, and then the turn ends unchecked. So the
#   checks are cut at nine (ON_STOP_LIMIT, in seconds) and that counts as a failure. Keep check.sh
#   short, or raise both that and "timeout" in the hook's entry of settings.json. Cloud threads of a
#   Project do not load the hooks of the repo: there, only CI checks.
# - Turn off: remove its entry from "Stop" in .claude/settings.json.
# From "Rethinking Claude Code best practices" (claude.dev, 2026-12-16).
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0
cd "$CLAUDE_PROJECT_DIR" || exit 2
limit=${ON_STOP_LIMIT:-540}
if command -v timeout > /dev/null; then set -- timeout -k 10 "$limit"; else set --; fi
"$@" bash scripts/check.sh > /tmp/check.log 2>&1 < /dev/null; code=$?
[ "$code" -eq 0 ] && { rm -f /tmp/check.tries; exit 0; }
echo try >> /tmp/check.tries
try=$(($(wc -l < /tmp/check.tries)))
if [ "$try" -gt 3 ]; then
  rm -f /tmp/check.tries
  echo '{"systemMessage": "scripts/check.sh is still failing after three tries"}'
  exit 0
fi
case "$code" in
  124|137) echo "scripts/check.sh did not finish in $limit seconds and was cut" >&2 ;;
  *) echo "scripts/check.sh failed" >&2 ;;
esac
echo "(try $try of 3; after the third, the turn ends as it is and the person is told). End of its output:" >&2
tail -n 80 /tmp/check.log | tail -c 8000 >&2
echo "If a check is wrong or you can't reach something, don't work around it. Say what's blocking you." >&2
# Something on stdout, always: with it empty and "no such file" on stderr (a test can print that),
# Claude Code takes the script for missing.
echo "Checks failed"
exit 2
