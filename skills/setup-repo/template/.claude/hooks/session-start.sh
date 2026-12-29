#!/usr/bin/env bash
# SessionStart hook: fetch origin, report where the clone stands and list what is in progress.
# Whatever this prints goes into Claude's context.
#
# Contract:
# - Blocks: never. It always exits 0, so a failure here cannot stop a session (it fails open).
# - Speaks: once per session start (startup, resume, clear). With --indice (after compacting),
#   it prints only the index, or nothing if nothing is in progress.
# - Network: one `git fetch origin`. It never pulls. With --indice, no network at all.
# - Size: Claude Code replaces hook output over 10,000 characters with a short preview, so
#   the index is cut at LIMIT and says so.
# - Limits: the index is the "en curso" rows of the Pasos table in docs/estado.md and the last
#   5 rows of docs/decisiones.md that are not "superada". It finds the columns by their header.
# - Signs of another session (a branch other than MAIN, uncommitted changes, other worktrees)
#   are reported on a person's machine only: a cloud session has its own. When HANDOFF.md was
#   written on the current branch, the signs are what it left: the work goes on in this folder.
# - Handoff: if HANDOFF.md is at the root, it says so and shows the file's "Escrito el" line, cut
#   at 200 characters. Nothing else of the file is printed: the agent reads it, the hook does not
#   inject it. Not with --indice.
# - Turn off: remove its entries from hooks.SessionStart in .claude/settings.json.

MAIN=main
LIMIT=9000

out=""
dropped=0
emit() {
  if [ "$dropped" -eq 0 ] && [ $((${#out} + ${#1} + 1)) -le "$LIMIT" ]; then
    out+="$1"$'\n'
  else
    dropped=$((dropped + 1))
  fi
}

# Rows of the Pasos table whose Estado starts with "en curso": paso, branch, who, date.
in_progress() {
  awk '
    BEGIN { FS = "|"; BAR = "\034" }
    function cell(i,   t) { t = (i > 0) ? $i : ""; gsub(/^[ \t]+|[ \t\r]+$/, "", t); gsub(BAR, "|", t); return t }
    /^## / { insec = ($0 ~ /^## Pasos[ \t\r]*$/); est = 0; next }
    !insec || $0 !~ /^\|/ { next }
    { gsub(/\\\|/, BAR) }
    est == 0 {
      for (i = 1; i <= NF; i++) {
        h = cell(i)
        if (h == "Paso") paso = i
        else if (h == "Estado") est = i
        else if (h ~ /^Rama/) rama = i
        else if (h ~ /^Qui/) quien = i
        else if (h == "Actualizado") act = i
      }
      next
    }
    tolower(cell(est)) ~ /^en curso/ {
      line = "- " cell(paso)
      if (cell(rama) != "") line = line " | " cell(rama)
      if (cell(quien) != "") line = line " | " cell(quien)
      if (cell(act) != "") line = line " | " cell(act)
      print line
    }
  ' "$1"
}

# Code and title of the last 5 decisions that are still in force.
last_decisions() {
  awk '
    BEGIN { FS = "|"; BAR = "\034" }
    function cell(i,   t) { t = (i > 0) ? $i : ""; gsub(/^[ \t]+|[ \t\r]+$/, "", t); gsub(BAR, "|", t); return t }
    $0 !~ /^\|/ { next }
    { gsub(/\\\|/, BAR) }
    dec == 0 {
      for (i = 1; i <= NF; i++) {
        h = cell(i)
        if (h ~ /^Decisi/) dec = i
        else if (h == "Estado") est = i
      }
      next
    }
    cell(2) ~ /^DEC-/ && tolower(cell(est)) !~ /^superada/ { rows[++n] = "- " cell(2) ": " cell(dec) }
    END { for (i = (n > 5 ? n - 4 : 1); i <= n; i++) print rows[i] }
  ' "$1"
}

index() {
  local root lines
  root=$(git rev-parse --show-toplevel 2>/dev/null) || return 0
  if [ -f "$root/docs/estado.md" ]; then
    lines=$(in_progress "$root/docs/estado.md")
    if [ -n "$lines" ]; then
      emit "En curso (docs/estado.md):"
      while IFS= read -r line; do emit "$line"; done <<< "$lines"
    fi
  fi
  if [ -f "$root/docs/decisiones.md" ]; then
    lines=$(last_decisions "$root/docs/decisiones.md")
    if [ -n "$lines" ]; then
      emit "Últimas decisiones vigentes (docs/decisiones.md):"
      while IFS= read -r line; do emit "$line"; done <<< "$lines"
    fi
  fi
}

# A handoff left by an earlier session and not picked up yet.
handoff() {
  local root line
  root=$(git rev-parse --show-toplevel 2>/dev/null) || return 0
  [ -f "$root/HANDOFF.md" ] || return 0
  line=$(tr -d '\r' < "$root/HANDOFF.md" | grep -m1 '^Escrito el ')
  line=${line:0:200}
  emit "Hay un traspaso sin retomar: HANDOFF.md. ${line:+$line }Leerlo antes de trabajar y comprobar que siga siendo cierto (ver CLAUDE.md, Inicio de sesión)."
}

finish() {
  printf '%s' "$out"
  if [ "$dropped" -gt 0 ]; then
    echo "Índice recortado: $dropped líneas no entran en el límite de 10.000 caracteres de este hook. Leer docs/estado.md y docs/decisiones.md."
  fi
  exit 0
}

if [ "${1:-}" = "--indice" ]; then
  index
  finish
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "No es un repositorio git: no se hizo fetch."
  exit 0
fi

# symbolic-ref: rev-parse --abbrev-ref says "HEAD" in a repo with no commits yet.
branch=$(git symbolic-ref --short -q HEAD || echo "HEAD desacoplado")
dirty=$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')
worktrees=$(git worktree list 2>/dev/null | wc -l | tr -d ' ')
others=$((worktrees - 1))
state="Rama $branch, $dirty archivos con cambios sin commitear, $others worktrees además de este."

if ! git remote get-url origin >/dev/null 2>&1; then
  emit "Sin remoto origin: no se hizo fetch. $state"
elif GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git fetch origin --quiet >/dev/null 2>&1; then
  if git rev-parse --verify --quiet "origin/$MAIN" >/dev/null; then
    behind="$(git rev-list --count "HEAD..origin/$MAIN") commits detrás de origin/$MAIN"
  else
    behind="origin/$MAIN no existe todavía"
  fi
  emit "git fetch hecho: $behind. $state"
else
  emit "git fetch falló (sin red o sin credenciales): el clon puede estar desactualizado. $state"
fi

# In a cloud session (CLAUDE_CODE_REMOTE=true) the machine is this session's alone.
signals=()
if [ "${CLAUDE_CODE_REMOTE:-}" != "true" ]; then
  [ "$branch" != "$MAIN" ] && signals+=("el clon no está en $MAIN")
  [ "$dirty" -gt 0 ] && signals+=("hay cambios sin commitear")
  [ "$others" -gt 0 ] && signals+=("hay otros worktrees")
fi
if [ ${#signals[@]} -gt 0 ]; then
  joined=$(IFS=';'; echo "${signals[*]}" | sed 's/;/, /g')
  left=""
  top=$(git rev-parse --show-toplevel)/HANDOFF.md
  [ -f "$top" ] && left=$(tr -d '\r' < "$top" | sed -nE 's/^Escrito el .* en la rama `([^`]+)`.*/\1/p' | head -1)
  if [ -n "$left" ] && [ "$left" = "$branch" ]; then
    emit "El clon quedó como lo dejó el traspaso de esta rama: $joined. Ese trabajo se retoma en esta carpeta; otro trabajo va en un worktree nuevo con su rama."
  else
    emit "Posibles señales de otra sesión: $joined. Para trabajar, usar un worktree nuevo con su rama (ver CLAUDE.md, Inicio de sesión)."
  fi
fi

handoff
index
finish
