#!/usr/bin/env bash
# PreToolUse hook (Edit, Write): remind that the test goes first, when code is about to change
# on a branch where no test file has changed yet.
#
# Contract:
# - Blocks: never. It always exits 0 and the edit goes on. What it says reaches Claude as
#   `hookSpecificOutput.additionalContext`.
# - Fails open: if anything goes wrong (no git, an input it cannot read, a state file it cannot
#   write), it says nothing.
# - Speaks: once per session and branch, and only when all of this holds: the file is code and
#   not a test file (see is_code and is_test), git does not ignore it, it is inside the
#   repository, and no test file differs between the working tree and the point where the
#   branch left MAIN (commits of the branch, uncommitted changes and new files).
# - Silent on `exp/` branches (throwaway code) and with a detached HEAD.
# - The branch is the one of the folder that holds the file, so a file in a worktree is
#   judged by that worktree.
# - State: one line per session and branch in agent-workflow/test-reminder, inside the git
#   folder shared by every worktree. Nothing is written in the working tree.
# - Limits: it looks at file names, not at what the edit does: it cannot tell a refactor from
#   new behaviour, and it does not know whether the changed test is about this code.
# - Turn off: remove its entry from hooks.PreToolUse in .claude/settings.json.

MAIN=main
input=$(cat)

# The JSON value of a string field, as written (escapes included).
field() { printf '%s' "$input" | tr -d '\r\n' | sed -nE "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"(([^\"\\\\]|\\\\.)*)\".*/\\1/p"; }

is_test() {
  case "/$1" in
    */test/*|*/tests/*|*/__tests__/*|*/spec/*|*/specs/*|*/testing/*|*/e2e/*) return 0 ;;
  esac
  case "${1##*/}" in
    test_*|*_test.*|*.test.*|*.spec.*|*_spec.*|*Test.*|*Tests.*|*Spec.*|conftest.py) return 0 ;;
  esac
  return 1
}
is_code() {
  case "${1##*/}" in *.*) ;; *) return 1 ;; esac
  case "${1##*.}" in
    js|jsx|mjs|cjs|ts|tsx|py|rb|go|rs|java|kt|kts|cs|c|h|cc|cpp|hpp|php|swift|scala|sh|bash|ps1|sql|vue|svelte|dart|ex|exs|lua|pl|r|R|m|mm|fs|clj|hs|zig) return 0 ;;
  esac
  return 1
}

# Windows paths arrive as C:\\Users\\...: every escaped backslash becomes a slash.
file=$(field file_path | sed -e 's/\\\\/\//g' -e 's/\\//g')
[ -n "$file" ] || exit 0
is_code "$file" || exit 0

# From the nearest folder of the file that exists: the worktree and the branch are the file's.
# `rest` is what follows that folder (folders that do not exist yet, and the file name).
d=$(dirname "$file"); rest=$(basename "$file")
while [ ! -d "$d" ] && [ "$d" != "$(dirname "$d")" ]; do rest="$(basename "$d")/$rest"; d=$(dirname "$d"); done
cd "$d" 2>/dev/null || exit 0
# pwd -W (Git Bash) gives the path as git for Windows writes it; -P, without symbolic links.
abs="$(pwd -W 2>/dev/null || pwd -P)/$rest"
top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$top" 2>/dev/null || exit 0

# The path of the file inside the repository. Letter case is ignored to find where the
# repository's path ends: on Windows the drive letter comes in either case.
lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }
case "$(lower "$abs")" in
  "$(lower "$top")"/*) rel=${abs:$(( ${#top} + 1 ))} ;;
  *) exit 0 ;;
esac
[ -n "$rel" ] || exit 0
is_test "$rel" && exit 0
git check-ignore -q -- "$rel" 2>/dev/null && exit 0

branch=$(git symbolic-ref --short -q HEAD) || exit 0
case "$branch" in ""|exp/*) exit 0 ;; esac

session=$(field session_id)
key="${session:-sin-sesion}	$branch"
state="$(git rev-parse --git-common-dir 2>/dev/null)/agent-workflow/test-reminder"
[ -f "$state" ] && grep -Fxq -- "$key" "$state" && exit 0

base=$(git merge-base "$MAIN" HEAD 2>/dev/null) || base=$(git merge-base "origin/$MAIN" HEAD 2>/dev/null) ||
  base=$(git rev-parse -q --verify HEAD 2>/dev/null) || base=""
while IFS= read -r -d '' f; do
  is_test "$f" && exit 0
done < <({ [ -z "$base" ] || git diff --name-only -z "$base" 2>/dev/null; git ls-files -z -o --exclude-standard 2>/dev/null; })

mkdir -p "${state%/*}" 2>/dev/null && printf '%s\n' "$key" >> "$state" 2>/dev/null || exit 0

# Quotes, backslashes and control characters would break the JSON: they are left out.
clean() { printf '%s' "$1" | tr -d '"\\\000-\037'; }
printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":"Recordatorio de test-reminder.sh (no bloquea): vas a cambiar código (%s) y la rama %s todavía no tiene ningún archivo de test cambiado. Si este cambio suma o cambia un comportamiento que se puede probar, primero va el test, y se lo ve fallar antes de escribir el código; con el plugin agent-workflow, eso lo guía la skill agent-workflow:test-first. Si no cambia ningún comportamiento (configuración, un renombre, código descartable), seguí. Este aviso sale una sola vez por sesión en cada rama."}}\n' "$(clean "$rel")" "$(clean "$branch")"
exit 0
