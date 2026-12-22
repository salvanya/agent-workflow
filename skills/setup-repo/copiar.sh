#!/usr/bin/env bash
# copiar.sh: shows which files of the template the repo lacks and, with --copiar, copies them.
# Run it from inside the target repo: bash "<skill folder>/copiar.sh" [--copiar]
#
# Contract:
# - Without --copiar it only looks: one line per destination, "falta" or "existe". It writes
#   nothing, so it is safe to run before asking the user anything.
# - With --copiar it copies what is missing ("copiado") and never overwrites ("existe").
# - CLAUDE.md comes from CLAUDE.md.template. The untouched copy CLAUDE.md.base is written even
#   when the repo already had a CLAUDE.md: a later version of the template is merged against it.
# - Exit: 0; 1 outside a git repo; 3 when the repo already has .claude/agent-workflow/version
#   (the template is installed: nothing is listed or copied).
# - Limits: it copies files, it does not combine them. What "existe" is merged by hand.

here=$(cd "$(dirname "$0")" && pwd)
template="$here/template"
root=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "No es un repositorio git: preguntar al usuario antes de correr git init."
  exit 1
}
cd "$root" || exit 1

installed=.claude/agent-workflow/version
if [ -f "$installed" ]; then
  echo "Ya instalado: este repo tiene la versión $(tr -d '\r\n' < "$installed") de la plantilla y el plugin trae la $(tr -d '\r\n' < "$template/$installed"). No se copió nada."
  exit 3
fi

copy=0
[ "${1:-}" = "--copiar" ] && copy=1

# Destination in the repo | source in the template. The version goes last: it is the mark of
# a finished copy, so a copy cut short can be run again.
pairs="CLAUDE.md|CLAUDE.md.template
.claude/settings.json|.claude/settings.json
.claude/hooks/session-start.sh|.claude/hooks/session-start.sh
.claude/hooks/guard-git.sh|.claude/hooks/guard-git.sh
.claude/hooks/test-reminder.sh|.claude/hooks/test-reminder.sh
.claude/agent-workflow/check-docs.sh|.claude/agent-workflow/check-docs.sh
.claude/agent-workflow/CLAUDE.md.base|CLAUDE.md.template
.gitattributes|.gitattributes
.gitignore|.gitignore
docs/README.md|docs/README.md
docs/especificacion.md|docs/especificacion.md
docs/estado.md|docs/estado.md
docs/decisiones.md|docs/decisiones.md
.claude/agent-workflow/version|.claude/agent-workflow/version"

while IFS='|' read -r dest src; do
  if [ -e "$dest" ]; then
    echo "existe   $dest   (no se pisa: se combina a mano)"
  elif [ "$copy" -eq 1 ]; then
    mkdir -p "$(dirname "$dest")" && cp "$template/$src" "$dest" && echo "copiado  $dest"
  else
    echo "falta    $dest"
  fi
done <<< "$pairs"
