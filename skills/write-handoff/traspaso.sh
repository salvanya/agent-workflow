#!/usr/bin/env bash
# traspaso.sh: where HANDOFF.md goes and the facts of this moment that go in it.
# Run it from inside the project. It takes no arguments.
#
# Contract:
# - It prints: the path of HANDOFF.md (the root of this worktree, or the current folder outside
#   git), whether git ignores it, the "Escrito el" line of a handoff that is already there, the
#   date, the branch, the commit, the uncommitted changes, the stashes, and "encabezado": the
#   line to copy as is under the title of the new handoff.
# - It makes sure git ignores HANDOFF.md: if no ignore rule covers it, it adds `/HANDOFF.md` to
#   info/exclude inside the git folder (shared by every worktree, never committed). That is the
#   only thing it writes: it does not create HANDOFF.md and it touches nothing in the work tree.
# - Exit: 0 done; 2 git already tracks HANDOFF.md, so ignoring it has no effect (the rest is
#   still printed); 5 wrong usage.

if [ $# -gt 0 ]; then
  echo "Uso: traspaso.sh (sin argumentos, desde adentro del proyecto)"
  exit 5
fi

now=$(date '+%Y-%m-%d %H:%M')
code=0

if ! root=$(git rev-parse --show-toplevel 2>/dev/null); then
  file="$(pwd)/HANDOFF.md"
  echo "archivo: $file"
  echo "ignorado: no aplica: no es un repo git"
  where=", fuera de un repo git"
else
  cd "$root" || exit 1
  file="$root/HANDOFF.md"
  echo "archivo: $file"
  if git ls-files --error-unmatch HANDOFF.md >/dev/null 2>&1; then
    echo "ignorado: no: git ya sigue este archivo. Lo que se escriba ahí aparece como un cambio para commitear."
    code=2
  elif git check-ignore -q HANDOFF.md; then
    echo "ignorado: sí (git ya lo ignoraba)"
  else
    exclude=$(git rev-parse --git-path info/exclude)
    mkdir -p "$(dirname "$exclude")"
    # A file that does not end in a newline would glue the new rule to its last line.
    [ -s "$exclude" ] && [ -n "$(tail -c 1 "$exclude")" ] && echo >> "$exclude"
    echo "/HANDOFF.md" >> "$exclude"
    echo "ignorado: sí (agregado a .git/info/exclude)"
  fi
fi

if [ ! -f "$file" ]; then
  echo "anterior: no hay"
else
  prev=$(tr -d '\r' < "$file" | grep -m1 '^Escrito el ')
  if [ -n "$prev" ]; then echo "anterior: $prev"
  else echo "anterior: hay un HANDOFF.md sin la línea 'Escrito el'"; fi
fi

echo "fecha: $now"

if [ -n "${root:-}" ]; then
  branch=$(git symbolic-ref --short -q HEAD)
  if short=$(git rev-parse --short -q --verify HEAD 2>/dev/null); then
    commit="commit \`$short\`"
    subject="$short $(git log -1 --format=%s)"
  else
    commit="sin commits"; subject="sin commits"
  fi
  if [ -n "$branch" ]; then
    echo "rama: $branch"
    where=" en la rama \`$branch\`, $commit"
  else
    echo "rama: HEAD suelto"
    where=" con HEAD suelto, $commit"
  fi
  echo "commit: $subject"
  loose=$(git status --short)
  echo "sin commitear: $(printf '%s\n' "$loose" | grep -c .)"
  [ -n "$loose" ] && printf '%s\n' "$loose" | sed 's/^/  /'
  stashes=$(git stash list 2>/dev/null)
  echo "stash: $(printf '%s\n' "$stashes" | grep -c .)"
  [ -n "$stashes" ] && printf '%s\n' "$stashes" | sed 's/^/  /'
fi

echo "encabezado: Escrito el $now$where."
exit "$code"
