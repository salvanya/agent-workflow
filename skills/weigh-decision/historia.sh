#!/usr/bin/env bash
# historia.sh: what the project already decided, discarded and measured, row by row, each with
# its file and line, so that a new decision is checked against all of it and not against what a
# keyword search happens to find.
# Run it from inside the project. It takes no arguments and writes nothing.
#
# Contract:
# - It reads docs/decisiones.md and docs/estado.md at the root of the repo (or of the current
#   folder outside git) and prints three groups, each with a count line and then one line per row
#   as `file:line: row`, copied as it is in the file:
#     decisiones    the DEC-xx rows, in force and superseded ("superada por")
#     descartado    the rows of the "Descartado" table of estado.md
#     experimentos  the rows of its "Resultados de experimentos" table
#   and a last line, `total: N filas`.
# - Table headers, separators and example rows with placeholders (`<...>`) are not rows.
# - A missing file or section is said in the count line of its group.
# - Exit: 0 always, except 5 for wrong usage.

if [ $# -gt 0 ]; then
  echo "Uso: historia.sh (sin argumentos, desde adentro del proyecto)"
  exit 5
fi

root=$(git rev-parse --show-toplevel 2>/dev/null) || root=$(pwd)
cd "$root" || exit 1
total=0

plural() { if [ "$1" -eq 1 ]; then printf '%s' "$2"; else printf '%s' "$3"; fi; }

# rows <file> <section heading, or empty for the whole file> <pattern of the first cell>
# Prints `file:line: row` for each data row.
rows() {
  tr -d '\r' < "$1" | awk -v file="$1" -v section="$2" -v first="$3" '
    BEGIN { inside = (section == "") }
    /^## / { if (section != "") { inside = ($0 ~ "^## " section "[ \t]*$"); seen = 0 } next }
    !inside { next }
    !/^\|/ { seen = 0; next }
    { seen++ }
    seen <= 2 && first == "" { next }                      # header and separator of the table
    /\|[ \t]*<[^|]*>[ \t]*\|/ { next }                     # an example row with placeholders
    first != "" && $0 !~ ("^\\|[ \t]*" first "[ \t]*\\|") { next }
    { print file ":" NR ": " $0 }'
}

if [ -f docs/decisiones.md ]; then
  found=$(rows docs/decisiones.md "" "DEC-[0-9]+")
  n=$(printf '%s\n' "$found" | grep -c .)
  old=$(printf '%s\n' "$found" | grep -ci 'superada por')
  cur=$((n - old))
  echo "decisiones: docs/decisiones.md, $cur $(plural "$cur" vigente vigentes) y $old $(plural "$old" superada superadas)"
  [ -n "$found" ] && printf '%s\n' "$found"
  total=$((total + n))
else
  echo "decisiones: no hay docs/decisiones.md"
fi

group() {  # group <label> <section heading>
  if [ ! -f docs/estado.md ]; then
    echo "$1: no hay docs/estado.md"
    return
  fi
  if ! tr -d '\r' < docs/estado.md | grep -Eq "^## $2[[:space:]]*$"; then
    echo "$1: docs/estado.md no tiene la sección \"$2\""
    return
  fi
  found=$(rows docs/estado.md "$2" "")
  n=$(printf '%s\n' "$found" | grep -c .)
  echo "$1: docs/estado.md, $n $(plural "$n" fila filas)"
  [ -n "$found" ] && printf '%s\n' "$found"
  total=$((total + n))
}
group descartado "Descartado"
group experimentos "Resultados de experimentos"

echo "total: $total $(plural "$total" fila filas)"
exit 0
