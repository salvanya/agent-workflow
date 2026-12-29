#!/usr/bin/env bash
# PreToolUse hook (Bash and PowerShell): block what skips the project's git checks.
# - `git commit` while the current branch is main. Finishing a merge (MERGE_HEAD present)
#   is allowed, so conflicts can be resolved on main.
# - On any branch: `--no-verify` on commit or push, `-n` on commit (on push it is a dry run),
#   and setting `core.hooksPath` with `-c` or `git config`.
#
# Contract:
# - Blocks: yes. Exit code 2 stops the tool call and shows stderr to Claude.
# - Fails closed: .claude/settings.json sets `"onFailure": "block"`, so if this script is
#   missing or runs past its timeout, the git command is blocked instead of let through.
#   Needs Claude Code 2.1.295 or later; older versions ignore the field and fail open.
# - Runs: only for commands with a `git ...` part (`"if": "Bash(git *)"` and the same for
#   PowerShell), so a broken guard stops git and nothing else. It speaks only when it blocks.
# - Limits: it guards against a careless agent, not a hostile one. It checks the branch of the
#   hook's working directory, not of a `cd` or `git -C` inside the command. It does not see git
#   run by something else (`bash -c "git ..."`, `xargs git`, a script).
# - Turn off: remove its two entries from hooks.PreToolUse in .claude/settings.json.

MAIN=main
input=$(cat)

# Git with optional global options (`-c key=value`, `-C dir`, `--no-pager`) before the subcommand.
GIT='git( +-[^ ]+( +[^- ][^ ]*)?)* +'

# The command as written: the JSON value of "command", or the whole input if it can't be found.
cmd=$(printf '%s' "$input" | sed -nE 's/.*"command"[[:space:]]*:[[:space:]]*"(([^"\\]|\\.)*)".*/\1/p')
[ -n "$cmd" ] || cmd=$input
# Quoted text (a commit message, an echo) becomes Q: what it mentions is not an option.
# Line breaks (\n in the JSON) separate commands, like `;`.
bare=$(printf '%s' "$cmd" | sed -E -e 's/\\"/"/g' -e 's/"[^"]*"/Q/g' -e "s/'[^']*'/Q/g" -e 's/\\n/;/g')
[ -n "$bare" ] || bare=$cmd

block() {
  echo "Bloqueado: $1 (ver CLAUDE.md, Git)." >&2
  exit 2
}

printf '%s' "$bare" | grep -Eq "${GIT}(commit|push)\b[^;&|]* --no-verify\b" &&
  block "--no-verify saltea los hooks de git del proyecto"
printf '%s' "$bare" | grep -Eq "${GIT}commit\b[^;&|]* -[A-Za-z]*n[A-Za-z]*( |;|$)" &&
  block "-n en git commit es --no-verify: saltea los hooks de git del proyecto"
printf '%s' "$bare" | grep -Eiq "git( +[^ ;&|]+)* +-c +core\.hookspath=" &&
  block "cambiar core.hooksPath desactiva los hooks de git del proyecto"
printf '%s' "$bare" | grep -Eiq "${GIT}config\b[^;&|]* core\.hookspath( *=| +[^ ;&|-])" &&
  block "cambiar core.hooksPath desactiva los hooks de git del proyecto"

# Only act on commands that run `git commit` (with or without global options before it). It looks at
# the command as written, quotes included: a stray quote could hide a real commit from $bare.
printf '%s' "$cmd" | grep -Eq "${GIT}commit\b" || exit 0

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
# symbolic-ref and not `rev-parse --abbrev-ref`: in a repo with no commits yet, rev-parse
# returns "HEAD" and the first commit on main would slip through. Detached HEAD gives "".
branch=$(git symbolic-ref --short -q HEAD)
[ "$branch" = "$MAIN" ] || exit 0
git rev-parse --verify --quiet MERGE_HEAD >/dev/null && exit 0

echo "Bloqueado: no se hacen commits directos en $MAIN. Creá una rama (feat/, fix/, docs/, chore/, exp/) y commiteá ahí (ver CLAUDE.md, Git)." >&2
exit 2
