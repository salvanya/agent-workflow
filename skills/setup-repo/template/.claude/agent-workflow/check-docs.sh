#!/usr/bin/env bash
# check-docs.sh: checks that docs/ still has the shape the rules in CLAUDE.md rely on.
# Run it from anywhere in the repo: bash .claude/agent-workflow/check-docs.sh
#
# Contract:
# - Exit: 0 and one line when nothing is wrong; 1 and one line per problem otherwise. Each
#   problem says where it is (file:line when it has one) and what to write.
# - Writes: nothing. It only reads docs/ and asks git which folders the repo has.
# - Index (docs/README.md): every .md file and folder of docs/ is named in it; every .md it
#   names exists; its table of specification sections matches the "## " titles of
#   docs/especificacion.md; every folder in "Carpetas del código" exists, and every top-level
#   folder git knows about is in that table (not docs/, hidden folders or ignored ones).
# - Tables of docs/decisiones.md and docs/estado.md: a "Código" column holds DEC-nn or A-nn,
#   never repeated; a "Fecha" or "Actualizado" column holds a date written as yyyy-mm-dd.
# - Limits: it checks shape, not truth. A wrong date or a stale description passes. It finds
#   tables and columns by their titles, so renaming those titles turns a check off.
# - Turn off: remove its line from "Herramientas y comandos" and "Mantenimiento del índice"
#   in CLAUDE.md.

root=$(git rev-parse --show-toplevel 2>/dev/null) || root=$PWD
docs="$root/docs"
readme="$docs/README.md"
today=$(date +%F)
problems=0

problem() { echo "$1"; problems=$((problems + 1)); }

if [ ! -f "$readme" ]; then
  echo "docs/README.md: no existe. Es el mapa de la documentación: crealo con las tablas \"Archivos de docs/\", \"Secciones de la especificación\", \"Carpetas del código\" y \"Dónde se define cada código\"."
  exit 1
fi

# first_cells <file> <start of a "## " title>: line number, a tab and the first cell of each
# row of the table under that title.
first_cells() {
  awk -v sec="## $2" '
    BEGIN { FS = "|"; BAR = "\034" }
    { sub(/\r$/, "") }
    /^## / { insec = (index($0, sec) == 1); rows = 0; next }
    !insec || $0 !~ /^\|/ { next }
    { rows++ }
    rows <= 2 { next }
    { gsub(/\\\|/, BAR); t = $2; gsub(/^[ \t]+|[ \t]+$/, "", t); gsub(BAR, "|", t); print NR "\t" t }
  ' "$1"
}

# names <rows from first_cells>: the cells alone, without backticks or a trailing slash.
names() { printf '%s\n' "$1" | cut -f2- | tr -d '`' | sed 's:/*$::'; }

# --- Index: files and folders of docs/ ---
for f in "$docs"/*.md; do
  [ -e "$f" ] || continue
  name=${f##*/}
  [ "$name" = README.md ] && continue
  grep -qF "\`$name\`" "$readme" ||
    problem "docs/README.md: no nombra \`$name\`. Agregá una fila en la tabla \"Archivos de docs/\"."
done
for d in "$docs"/*/; do
  [ -d "$d" ] || continue
  name=$(basename "$d")
  grep -qF "\`$name/" "$readme" ||
    problem "docs/README.md: no nombra la carpeta \`$name/\`. Agregá una fila en la tabla \"Archivos de docs/\"."
done
while IFS=$'\t' read -r line rest; do
  while [[ $rest == *'`'*'`'* ]]; do
    rest=${rest#*\`}; token=${rest%%\`*}; rest=${rest#*\`}
    case "$token" in
      *.md) [ -f "$docs/$token" ] ||
        problem "docs/README.md:$line: nombra \`$token\`, que no existe en docs/. Borrá la fila o corregí el nombre." ;;
    esac
  done
done < <(first_cells "$readme" "Archivos de")

# --- Index: sections of the specification ---
spec="$docs/especificacion.md"
if [ -f "$spec" ]; then
  titles=$(awk '
    { sub(/\r$/, "") }
    /^```/ { fence = !fence; next }
    !fence && /^## / { sub(/^## +/, ""); sub(/[ \t]+$/, ""); print }
  ' "$spec")
  listed=$(first_cells "$readme" "Secciones de la especificaci")
  while IFS= read -r title; do
    [ -n "$title" ] || continue
    names "$listed" | grep -qFx -- "$title" ||
      problem "docs/README.md: no nombra la sección \"$title\" de docs/especificacion.md. Agregá una fila en la tabla \"Secciones de la especificación\"."
  done <<< "$titles"
  while IFS=$'\t' read -r line cell; do
    [ -n "$line" ] || continue
    cell=${cell//\`/}
    printf '%s\n' "$titles" | grep -qFx -- "$cell" ||
      problem "docs/README.md:$line: nombra la sección \"$cell\", que no está en docs/especificacion.md. Borrá la fila o corregí el nombre."
  done <<< "$listed"
fi

# --- Index: code folders ---
listed=$(first_cells "$readme" "Carpetas del c")
while IFS=$'\t' read -r line cell; do
  [ -n "$line" ] || continue
  dir=${cell//\`/}; dir=${dir%/}
  [ -d "$root/$dir" ] ||
    problem "docs/README.md:$line: nombra la carpeta \"$dir\", que no existe. Borrá la fila o corregí el nombre."
done <<< "$listed"
if git -C "$root" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  while IFS= read -r dir; do
    case "$dir" in '' | docs | .*) continue ;; esac
    names "$listed" | grep -qFx -- "$dir" ||
      problem "docs/README.md: no nombra la carpeta \"$dir\". Agregá una fila en la tabla \"Carpetas del código\"."
  done < <(git -C "$root" -c core.quotePath=false ls-files --cached --others --exclude-standard | grep / | cut -d/ -f1 | sort -u)
fi

# --- Tables: codes and dates ---
# check_rows <file> <name to print> <code prefix>: one line per row with a bad code or date.
check_rows() {
  awk -v file="$2" -v prefix="$3" -v today="$today" '
    BEGIN { FS = "|"; BAR = "\034"; DATE = "^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$" }
    function cell(i,   t) { t = $i; gsub(/^[ \t]+|[ \t]+$/, "", t); gsub(BAR, "|", t); return t }
    { sub(/\r$/, "") }
    /^```/ { fence = !fence; next }
    fence { next }
    $0 !~ /^\|/ { rows = 0; next }
    { gsub(/\\\|/, BAR); rows++ }
    rows == 1 {
      code = 0; ndates = 0
      for (i = 2; i < NF; i++) {
        h = cell(i)
        if (h ~ /^C.+digo$/) code = i
        else if (h == "Fecha" || h == "Actualizado") { ndates++; datecol[ndates] = i; datename[ndates] = h }
      }
      next
    }
    rows == 2 { next }
    {
      if (code) {
        c = cell(code)
        if (c ~ ("^" prefix "-[0-9]+$")) {
          n = substr(c, length(prefix) + 2) + 0
          if (n > max) max = n
          if (c in seen) { nerr++; kind[nerr] = "dup"; where[nerr] = NR; what[nerr] = c; first[nerr] = seen[c] }
          else seen[c] = NR
        } else { nerr++; kind[nerr] = "code"; where[nerr] = NR; what[nerr] = c }
      }
      for (d = 1; d <= ndates; d++) {
        v = cell(datecol[d])
        if (v !~ DATE) { nerr++; kind[nerr] = "date"; where[nerr] = NR; what[nerr] = v; col[nerr] = datename[d] }
      }
    }
    END {
      for (e = 1; e <= nerr; e++) {
        if (kind[e] == "date") {
          printf "%s:%d: la columna \"%s\" no tiene una fecha (dice \"%s\"). Escribila como aaaa-mm-dd; hoy es %s.\n", file, where[e], col[e], what[e], today
          continue
        }
        free = sprintf("%s-%02d", prefix, ++max)
        if (kind[e] == "code")
          printf "%s:%d: la columna \"Código\" no tiene un código %s-xx (dice \"%s\"). Escribí el siguiente libre: %s.\n", file, where[e], prefix, what[e], free
        else
          printf "%s:%d: el código %s ya está en la línea %d. Los códigos no se reutilizan: escribí el siguiente libre, %s.\n", file, where[e], what[e], first[e], free
      }
    }
  ' "$1"
}

for pair in "decisiones.md DEC" "estado.md A"; do
  name=${pair% *}
  [ -f "$docs/$name" ] || continue
  found=$(check_rows "$docs/$name" "docs/$name" "${pair#* }")
  if [ -n "$found" ]; then
    printf '%s\n' "$found"
    problems=$((problems + $(printf '%s\n' "$found" | wc -l)))
  fi
done

if [ "$problems" -gt 0 ]; then
  [ "$problems" -eq 1 ] && echo "check-docs: 1 problema en docs/." || echo "check-docs: $problems problemas en docs/."
  exit 1
fi
echo "check-docs: docs/ sin problemas."
