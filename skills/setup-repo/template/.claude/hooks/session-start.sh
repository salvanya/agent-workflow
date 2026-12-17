#!/usr/bin/env bash
# SessionStart hook: fetch origin and report where the clone stands.
# Whatever this prints goes into Claude's context. It never pulls.

MAIN=main

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "No es un repositorio git: no se hizo fetch."
  exit 0
fi

# symbolic-ref: rev-parse --abbrev-ref says "HEAD" in a repo with no commits yet.
branch=$(git symbolic-ref --short -q HEAD || echo "HEAD desacoplado")
dirty=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
worktrees=$(git worktree list 2>/dev/null | wc -l | tr -d ' ')
others=$((worktrees - 1))

if ! git remote get-url origin >/dev/null 2>&1; then
  echo "Sin remoto origin: no se hizo fetch. Rama $branch, $dirty archivos con cambios sin commitear, $others worktrees además de este."
  exit 0
fi

if GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git fetch origin --quiet >/dev/null 2>&1; then
  if git rev-parse --verify --quiet "origin/$MAIN" >/dev/null; then
    behind="$(git rev-list --count "HEAD..origin/$MAIN") commits detrás de origin/$MAIN"
  else
    behind="origin/$MAIN no existe todavía"
  fi
  echo "git fetch hecho: rama $branch, $behind, $dirty archivos con cambios sin commitear, $others worktrees además de este."
else
  echo "git fetch falló (sin red o sin credenciales): el clon puede estar desactualizado. Rama $branch, $dirty archivos con cambios sin commitear, $others worktrees además de este."
fi

signals=()
[ "$branch" != "$MAIN" ] && signals+=("el clon no está en $MAIN")
[ "$dirty" -gt 0 ] && signals+=("hay cambios sin commitear")
[ "$others" -gt 0 ] && signals+=("hay otros worktrees")
if [ ${#signals[@]} -gt 0 ]; then
  joined=$(IFS=';'; echo "${signals[*]}" | sed 's/;/, /g')
  echo "Posibles señales de otra sesión: $joined. Para trabajar, usar un worktree nuevo con su rama (ver CLAUDE.md, Inicio de sesión)."
fi
exit 0
