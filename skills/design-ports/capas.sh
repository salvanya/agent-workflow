#!/usr/bin/env bash
# capas.sh: the dependency rule of a project that uses ports and adapters, as written in
# docs/arquitectura.md. It says what the document declares and checks the code against it.
#
#   capas.sh [estado]    what the document declares: layers, their files, code outside them, ports
#   capas.sh comprobar   check the imports of every layer and the table of ports
#   capas.sh crear       write the skeleton of docs/arquitectura.md
#   capas.sh instalar    copy this script into the project, so it runs without the plugin
#
# Contract:
# - The rule is the table of the section "Capas": columns `Capa`, `Carpetas` and `No importa`,
#   found by their title, in any order. `Carpetas`: folders or files between backticks, with `*`
#   allowed; other text in the cell is a note. Without backticks, they are separated by commas.
#   `No importa`: names of other layers, and texts between backticks that must not appear in an
#   import (a package, a module).
# - A file belongs to a layer when it is under one of its folders, it is code (see is_code), it is
#   not a test file (see is_test) and git does not ignore it. Test files are not checked.
# - Only import lines are read: lines that start with import, from, use, using, require or
#   include (and require_once, include_once, require_relative), lines with `require(`, `import(` or
#   `from "..."`, and lines that are only a quoted path (a Go import block). A line that is a
#   comment is not read. A layer is recognised in an import by the last part of each of its
#   folders (for a file, its name without the extension), between path separators, letter case
#   ignored; in Python and Rust, also as an item of a list (`from src import a, b`). A text between backticks is searched as written.
# - Limits: it reads text, it does not resolve imports. It does not see an alias that hides the
#   folder name, an import built at run time, something used without an import (a global such as
#   `fetch`), a list of names split over several lines, or a layer whose folder name is a common
#   word in other paths. The tool of the language (dependency-cruiser, import-linter, ArchUnit) is
#   exact.
# - The table of the section "Puertos" (columns `Puerto`, `Definido en`, `Adaptador de
#   producción`, `Adaptador de test`): every port says what it runs with in production and in the
#   tests (another adapter, or the same one over a local substitute, written as plain text), and
#   every path between backticks in those cells has to exist.
# - Writes: nothing, except `crear` (docs/arquitectura.md, never over an existing one) and
#   `instalar` (.claude/agent-workflow/capas.sh, replaced when it differs from this script).
# - Code that no layer claims is listed by `estado` and by a `comprobar` that passes. It is not a
#   problem: it is what has not been moved yet.
# - Exit: 0 done, or no problems; 1 problems found; 2 there is no rule to check (no document, no
#   table of layers with those columns, or no rows); 3 `crear` and the document exists; 4 not a
#   git repository; 5 wrong usage.

usage() {
  echo "Uso: capas.sh [estado|comprobar|crear|instalar]"
  exit 5
}

cmd=${1:-estado}
case "$cmd" in estado|comprobar|crear|instalar) ;; *) usage ;; esac
[ $# -le 1 ] || usage

self=${BASH_SOURCE[0]}
case "$self" in /*|?:*) ;; *) self="$PWD/$self" ;; esac
root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "No es un repositorio git."; exit 4; }
cd "$root" || exit 4
doc=docs/arquitectura.md
US=$'\037'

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
plural() { if [ "$1" -eq 1 ]; then printf '%s %s' "$1" "$2"; else printf '%s %s' "$1" "$3"; fi; }

if [ "$cmd" = instalar ]; then
  dest=.claude/agent-workflow/capas.sh
  if [ -f "$dest" ] && cmp -s "$self" "$dest"; then echo "ya está: $dest"
  elif [ -f "$dest" ]; then cp "$self" "$dest" && echo "actualizado: $dest"
  else mkdir -p "${dest%/*}" && cp "$self" "$dest" && echo "copiado: $dest"; fi
  echo "Para la lista de comandos de CLAUDE.md: bash $dest comprobar"
  exit 0
fi

if [ "$cmd" = crear ]; then
  if [ -e "$doc" ]; then echo "ya existe: $doc. No se tocó."; exit 3; fi
  mkdir -p docs
  cat > "$doc" <<'EOF'
# Arquitectura

Qué parte del código sigue puertos y adaptadores, y la regla que la mantiene así. La decisión y su motivo están en `docs/decisiones.md`. `capas.sh comprobar` lee las dos tablas: cuando el código cambia de forma, cambian acá en el mismo trabajo.

## Capas

Cada capa, sus carpetas y lo que sus archivos no pueden importar: otra capa, por su nombre, o un texto entre comillas invertidas que no puede aparecer en un import (un paquete, un módulo). Los archivos de test no se miran.

| Capa | Carpetas | No importa |
|---|---|---|

## Puertos

Un puerto por cada capacidad que un caso de uso necesita de afuera del proceso. Cada uno dice con qué corre en producción y con qué en los tests: otro adaptador, o el mismo sobre un sustituto local (una carpeta temporal, una base en memoria).

| Puerto | Qué capacidad da | Definido en | Adaptador de producción | Adaptador de test |
|---|---|---|---|---|

## Composición

El único lugar donde se arman los adaptadores con los casos de uso.
EOF
  echo "creado: $doc"
  exit 0
fi

# tabla <sección> <columnas separadas por ;>: the rows of the first table of that section, with
# the cells of those columns separated by US. `!sin-tabla` or `!columnas` when it cannot be read.
tabla() {
  tr -d '\r' < "$doc" | awk -v sec="$1" -v cols="$2" -v US="$US" '
    BEGIN { nc = split(cols, want, ";") }
    /^[ \t]*```/ { fence = !fence; next }
    fence { next }
    /^## / { t = $0; sub(/^## +/, "", t); sub(/[ \t]+$/, "", t); insec = (t == sec); next }
    !insec || done { next }
    /^[ \t]*\|/ {
      n = split($0, c, "|")
      for (i = 1; i <= n; i++) gsub(/^[ \t]+|[ \t]+$/, "", c[i])
      if (!head) {
        head = 1
        for (i = 2; i < n; i++) at[c[i]] = i
        for (k = 1; k <= nc; k++) if (!(want[k] in at)) { print "!columnas"; done = 1; next }
        next
      }
      if ($0 ~ /^[ \t]*\|[ \t:|-]+$/) next
      line = ""
      for (k = 1; k <= nc; k++) line = line (k > 1 ? US : "") c[at[want[k]]]
      print line
      next
    }
    head { done = 1 }
    END { if (!head) print "!sin-tabla" }'
}
# items <celda>: the items of a cell, one per line, without the spaces around them.
items() { printf '%s\n' "$1" | tr ',' '\n' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d'; }
unquote() { local s=$1; s=${s#\`}; s=${s%\`}; printf '%s' "$s"; }
# paths <celda>: the folders and files of a cell, one per line. With backticks in the cell, only
# what is between them counts, so a note beside a path is not read as another path.
paths() {
  case "$1" in
    *\`*) printf '%s\n' "$1" | grep -o '`[^`]*`' | tr -d '`' ;;
    *) items "$1" ;;
  esac
}

if [ ! -f "$doc" ]; then
  if [ "$cmd" = estado ]; then
    echo "arquitectura: no existe $doc"
    echo "\`capas.sh crear\` escribe el esqueleto."
    exit 0
  fi
  echo "no existe $doc: no hay regla que comprobar."
  exit 2
fi

rows=$(tabla "Capas" "Capa;Carpetas;No importa")
case "$rows" in
  '!sin-tabla'|'!columnas')
    echo "$doc no tiene una tabla de Capas con las columnas Capa, Carpetas y No importa: no hay regla que comprobar."
    [ "$cmd" = estado ] && exit 0
    exit 2 ;;
esac
if [ -z "$rows" ]; then
  if [ "$cmd" = estado ]; then echo "arquitectura: $doc"; echo "capas: 0 (la tabla de Capas no tiene filas)"; exit 0; fi
  echo "la tabla de Capas no tiene filas: no hay regla que comprobar."
  exit 2
fi

work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
: > "$work/files"      # capa US archivo, one per file of a layer
: > "$work/problems"

L_name=(); L_paths=(); L_deny=()
while IFS="$US" read -r name paths deny; do
  [ -n "$name" ] || continue
  L_name+=("$name"); L_paths+=("$paths"); L_deny+=("$deny")
done <<EOF
$rows
EOF
nlayers=${#L_name[@]}

# The code files of every layer.
i=0
while [ "$i" -lt "$nlayers" ]; do
  while IFS= read -r item; do
    p=$(unquote "$item"); p=${p%/}
    [ -n "$p" ] || continue
    n=0
    while IFS= read -r -d '' f; do
      is_code "$f" || continue
      is_test "$f" && continue
      printf '%s%s%s\n' "${L_name[$i]}" "$US" "$f" >> "$work/files"
      n=$((n + 1))
    done < <(git ls-files -z -co --exclude-standard -- "$p" "$p/*" 2>/dev/null | sort -zu)
    [ "$n" -gt 0 ] || echo "problema: $doc: \`$p\`, de la capa ${L_name[$i]}, no tiene archivos de código" >> "$work/problems"
  done <<EOF
$(paths "${L_paths[$i]}")
EOF
  i=$((i + 1))
done
# A file listed twice by the same layer counts once.
sort -u "$work/files" > "$work/files.u" && mv "$work/files.u" "$work/files"
nfiles=$(cut -d"$US" -f2 "$work/files" | sort -u | wc -l | tr -d ' ')

ports=$(tabla "Puertos" "Puerto;Definido en;Adaptador de producción;Adaptador de test")
portsbad=""
case "$ports" in
  '!sin-tabla') ports="" ;;
  '!columnas') ports=""; portsbad=1 ;;
esac
nports=0
[ -z "$ports" ] || nports=$(printf '%s\n' "$ports" | grep -c .)

# fuera: the code that no layer claims. It is not a problem: it is what has not been moved yet.
fuera() {
  local outside="" nout=0 more="" f
  cut -d"$US" -f2 "$work/files" > "$work/inside"
  while IFS= read -r f; do
    nout=$((nout + 1))
    [ "$nout" -le 5 ] && outside="${outside:+$outside, }$f"
  done < <(
    git ls-files -z -co --exclude-standard 2>/dev/null | sort -z | while IFS= read -r -d '' f; do
      case "$f" in .*) continue ;; esac
      is_code "$f" || continue
      is_test "$f" && continue
      printf '%s\n' "$f"
    done | grep -vxF -f "$work/inside")
  if [ "$nout" -eq 0 ]; then echo "fuera de las capas: ningún archivo de código"
  else
    [ "$nout" -gt 5 ] && more=" y $((nout - 5)) más"
    echo "fuera de las capas: $(plural "$nout" "archivo de código" "archivos de código") ($outside$more)"
  fi
}

if [ "$cmd" = estado ]; then
  echo "arquitectura: $doc"
  echo "capas: $nlayers"
  i=0
  while [ "$i" -lt "$nlayers" ]; do
    n=$(awk -F"$US" -v l="${L_name[$i]}" '$1 == l' "$work/files" | wc -l | tr -d ' ')
    where=$(paths "${L_paths[$i]}" | sed 's:/$::' | paste -sd, - | sed 's/,/, /g')
    deny=$(items "${L_deny[$i]}" | paste -sd, - | sed 's/,/, /g')
    echo "${L_name[$i]}: $(plural "$n" archivo archivos) ($where)${deny:+; no importa: $deny}"
    i=$((i + 1))
  done
  fuera
  if [ -n "$portsbad" ]; then echo "puertos: la tabla de Puertos no tiene las columnas Puerto, Definido en, Adaptador de producción y Adaptador de test"
  else echo "puertos: $nports"; fi
  exit 0
fi

# --- comprobar ---

# A file in two layers.
sort -t"$US" -k2,2 -k1,1 "$work/files" | awk -F"$US" '
  $2 == prev { print "problema: " $2 " está en dos capas: " first " y " $1; next }
  { prev = $2; first = $1 }' >> "$work/problems"

# The import lines: see the contract above.
IMPORT_RE='^[[:space:]]*(import|from|use|using|require|require_once|require_relative|include|include_once|#include|#import)([[:space:](<{*]|["'"'"']|$)|require[[:space:]]*\(|import[[:space:]]*\(|(^|[[:space:]}])from[[:space:]]+["'"'"']|^[[:space:]]*([A-Za-z_.][A-Za-z0-9_.]*[[:space:]]+)?"[^"]+"[[:space:]]*$'

layer_index() {
  local k=0
  while [ "$k" -lt "$nlayers" ]; do [ "${L_name[$k]}" = "$1" ] && { echo "$k"; return 0; }; k=$((k + 1)); done
  return 1
}

i=0
while [ "$i" -lt "$nlayers" ]; do
  : > "$work/rules"   # kind US label US pattern
  while IFS= read -r item; do
    [ -n "$item" ] || continue
    case "$item" in
      \`*\`) printf 'L%s%s%s%s\n' "$US" "$item" "$US" "$(unquote "$item")" >> "$work/rules" ;;
      *)
        if ! k=$(layer_index "$item"); then
          echo "problema: $doc: la capa ${L_name[$i]} nombra a $item, que no es una capa de la tabla" >> "$work/problems"
          continue
        fi
        while IFS= read -r other; do
          p=$(unquote "$other"); p=${p%/}; seg=${p##*/}
          case "$seg" in *.*) [ -f "$p" ] && seg=${seg%.*} ;; esac
          case "$seg" in ""|*\**) continue ;; esac
          seg=$(printf '%s' "$seg" | tr '[:upper:]' '[:lower:]' | sed 's/[][\.*^$+?(){}|]/\\&/g')
          printf 'R%s%s%s%s%s%s\n' "$US" "$item" "$US" "([/.:\"'<]|(import|from|use|using)[ \t]+)$seg([/.:\"'>; \t]|\$)" \
            "$US" "([,{(][ \t]*|import[ \t]+)$seg([ \t]*[,})]|::|[ \t]|\$)" >> "$work/rules"
        done <<EOF
$(paths "${L_paths[$k]}")
EOF
        ;;
    esac
  done <<EOF
$(items "${L_deny[$i]}")
EOF
  if [ -s "$work/rules" ]; then
    awk -F"$US" -v l="${L_name[$i]}" '$1 == l { printf "%s%c", $2, 0 }' "$work/files" |
      xargs -0 grep -nHE -- "$IMPORT_RE" 2>/dev/null |
      awk -v US="$US" -v layer="${L_name[$i]}" '
        BEGIN { FS = US }
        NR == FNR { n++; kind[n] = $1; label[n] = $2; pat[n] = $3; list[n] = $4; next }
        {
          line = $0; sub(/\r$/, "", line)
          p = index(line, ":"); file = substr(line, 1, p - 1); rest = substr(line, p + 1)
          p = index(rest, ":"); num = substr(rest, 1, p - 1); text = substr(rest, p + 1)
          if (text ~ /^[ \t]*(\/\/|\/\*|\*|--|#)/ && text !~ /^[ \t]*#(include|import)/) next
          low = tolower(text); gsub(/\\/, "/", low)
          gsub(/^[ \t]+|[ \t]+$/, "", text)
          for (r = 1; r <= n; r++) {
            if (kind[r] == "L") hit = index(text, pat[r]) > 0; else hit = (low ~ pat[r]) || (file ~ /\.(py|rs)$/ && low ~ list[r])
            key = file ":" num ":" label[r]
            if (hit && !(key in seen)) { seen[key] = 1; print "problema: " file ":" num ": " layer " no importa " label[r] ": " text }
          }
        }' "$work/rules" - >> "$work/problems"
  fi
  i=$((i + 1))
done

# The ports: two adapters each, and the paths they name exist.
if [ -n "$portsbad" ]; then
  echo "problema: $doc: la tabla de Puertos no tiene las columnas Puerto, Definido en, Adaptador de producción y Adaptador de test" >> "$work/problems"
fi
if [ -n "$ports" ]; then
  while IFS="$US" read -r port where prod fake; do
    [ -n "$port" ] || continue
    [ -n "$prod" ] || echo "problema: $doc: el puerto $port no dice con qué corre en producción" >> "$work/problems"
    [ -n "$fake" ] || echo "problema: $doc: el puerto $port no dice con qué corre en los tests: otro adaptador, o el mismo sobre un sustituto local" >> "$work/problems"
    while IFS= read -r path; do
      [ -n "$path" ] || continue
      [ -e "$path" ] || echo "problema: $doc: el puerto $port nombra \`$path\`, que no existe" >> "$work/problems"
    done <<EOF
$(printf '%s\n%s\n%s\n' "$where" "$prod" "$fake" | grep -o '`[^`]*`' | tr -d '`')
EOF
  done <<EOF
$ports
EOF
fi

nproblems=$(grep -c . "$work/problems")
if [ "$nproblems" -gt 0 ]; then
  cat "$work/problems"
  echo "$(plural "$nproblems" problema problemas)."
  exit 1
fi
echo "capas: sin problemas ($(plural "$nfiles" archivo archivos) en $(plural "$nlayers" capa capas), $(plural "$nports" puerto puertos))"
fuera
exit 0
