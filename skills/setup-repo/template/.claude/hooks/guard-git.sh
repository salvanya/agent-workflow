#!/usr/bin/env bash
# PreToolUse hook (Bash): block `git commit` while the current branch is main.
# Finishing a merge (MERGE_HEAD present) is allowed, so conflicts can be resolved on main.
# Exit code 2 blocks the tool call and shows stderr to Claude.
# Limit: it checks the branch of the hook's working directory, not of a `cd` or `git -C`
# inside the command.

MAIN=main
input=$(cat)

# Only act on commands that run `git commit` (with or without global options before it).
echo "$input" | grep -Eq 'git( +-[^ ]+( +[^- ][^ ]*)?)* +commit\b' || exit 0

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
# symbolic-ref and not `rev-parse --abbrev-ref`: in a repo with no commits yet, rev-parse
# returns "HEAD" and the first commit on main would slip through. Detached HEAD gives "".
branch=$(git symbolic-ref --short -q HEAD)
[ "$branch" = "$MAIN" ] || exit 0
git rev-parse --verify --quiet MERGE_HEAD >/dev/null && exit 0

echo "Bloqueado: no se hacen commits directos en $MAIN. Creá una rama (feat/, fix/, docs/, chore/, exp/) y commiteá ahí (ver CLAUDE.md, Git)." >&2
exit 2
