#!/usr/bin/env bash
# contrato.sh: the boundaries of a project that have a contract, as written in docs/contratos.md.
# It says what the document declares, checks it, and looks at whether a branch changed the
# contract before the code that uses it.
#
#   contrato.sh [estado]             what the document declares, what the contracts mark to be
#                                    removed, and files that look like contracts
#   contrato.sh comprobar            check the table of boundaries
#   contrato.sh rama [--base <rama>] in this branch: the order of the changes, and the lines of the
#                                    contract that were removed or changed (against the base, or against
#                                    its first version when the contract is new in the branch)
#   contrato.sh crear                write the skeleton of docs/contratos.md
#   contrato.sh instalar             copy this script into the project, so it runs without the plugin
#
# Contract:
# - The boundaries are the first table of the section "Fronteras": columns `Frontera`, `Contrato`,
#   `Proveedor`, `Consumidores`, `Verificación del proveedor` and `Verificación del consumidor`,
#   found by their title, in any order. A path is what is between backticks; other text in a cell
#   is a note, and it is how something outside this repository is written.
# - comprobar: every boundary names one contract, and it exists; it says who provides and who
#   consumes; it says how each side is verified; every path exists; and when a verification is
#   given as paths, at least one of those files names the file of the contract (its name without
#   folders, searched as text; a folder is searched inside). When another contract of the table has
#   that same file name, they also name the folder that tells them apart. A contract belongs to one
#   boundary.
# - estado: what stays in a contract only until its consumers move is marked in the contract
#   itself with the word `deprecated`; estado lists those lines.
# - rama: the commits of the branch that the base does not have, without merges, and then what
#   is not committed, as one more step. For every boundary whose contract changed: a step before
#   the first change of the contract must not touch code of its two sides, unless it is a commit
#   whose subject starts with refactor, test, docs, style, chore, build or ci (with or without a
#   scope); and a step that changes the contract must not touch code of its two sides. Code of the
#   two sides: a code file (see is_code) under a path of `Proveedor` or `Consumidores`, that is
#   not the contract. Then it lists every line of the contract that the branch removed or changed,
#   with its number in the base: it is text, so it does not know which ones break a consumer.
# - The base of `rama`: --base, else MAIN= in .claude/hooks/guard-git.sh, else the only branch
#   main or master of this clone, else the main branch of origin.
# - Limits: it reads text and the history of git. It does not understand the format of a contract,
#   it does not validate data against it, and it does not know whether a commit that came before
#   the contract was about it.
# - Writes: nothing, except `crear` (docs/contratos.md, never over an existing one) and `instalar`
#   (.claude/agent-workflow/contrato.sh, replaced when it differs from this script).
# - Exit: 0 done, or no problems; 1 problems found; 2 there is nothing to check (no document, no
#   table of boundaries with those columns, no rows, or `rama` outside a branch or on the base);
#   3 `crear` and the document exists; 4 not a git repository; 5 wrong usage; 6 `rama` and the
#   base cannot be resolved.

usage() {
  echo "Uso: contrato.sh [estado|comprobar|crear|instalar|rama [--base <rama>]]"
  exit 5
}

cmd=${1:-estado}
case "$cmd" in estado|comprobar|crear|instalar|rama) ;; *) usage ;; esac
base=""; from=""
if [ "$cmd" = rama ]; then
  shift
  while [ $# -gt 0 ]; do
    case $1 in
      --base) [ $# -ge 2 ] || usage; base=$2; from="--base"; shift 2 ;;
      *) usage ;;
    esac
  done
else
  [ $# -le 1 ] || usage
fi

self=${BASH_SOURCE[0]}
case "$self" in /*|?:*) ;; *) self="$PWD/$self" ;; esac
root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "No es un repositorio git."; exit 4; }
cd "$root" || exit 4
doc=docs/contratos.md
US=$'\037'
COLS="Frontera, Contrato, Proveedor, Consumidores, Verificación del proveedor y Verificación del consumidor"

is_code() {
  case "${1##*/}" in *.*) ;; *) return 1 ;; esac
  case "${1##*.}" in
    js|jsx|mjs|cjs|ts|tsx|py|rb|go|rs|java|kt|kts|cs|c|h|cc|cpp|hpp|php|swift|scala|sh|bash|ps1|sql|vue|svelte|dart|ex|exs|lua|pl|r|R|m|mm|fs|clj|hs|zig) return 0 ;;
  esac
  return 1
}
# looks_contract <archivo>: a file whose name is the usual one of a machine-checkable contract.
looks_contract() {
  local b
  b=$(printf '%s' "${1##*/}" | tr '[:upper:]' '[:lower:]')
  case "$b" in
    openapi*.yaml|openapi*.yml|openapi*.json|swagger*.yaml|swagger*.yml|swagger*.json) return 0 ;;
    asyncapi*.yaml|asyncapi*.yml|asyncapi*.json|*.proto|*.schema.json|schema.graphql|*.graphqls|*.avsc) return 0 ;;
  esac
  return 1
}
plural() { if [ "$1" -eq 1 ]; then printf '%s %s' "$1" "$2"; else printf '%s %s' "$1" "$3"; fi; }
# bt <celda>: what is between backticks in a cell, one per line, written as git writes a path.
bt() { printf '%s\n' "$1" | grep -o '`[^`]*`' | tr -d '`' | sed -e 's:^\./\(.\):\1:' -e 's:/$::' -e '/^$/d'; }
joined() { paste -sd, - | sed 's/,/, /g'; }

if [ "$cmd" = instalar ]; then
  dest=.claude/agent-workflow/contrato.sh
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
# Contratos

Qué fronteras del proyecto tienen un contrato: el archivo que dice, de una forma que una máquina puede comprobar, qué datos se pasan un proveedor y sus consumidores. El contrato manda: primero cambia ese archivo, solo, y después el código de cada lado. `contrato.sh comprobar` lee la tabla.

## Fronteras

Una fila por frontera, con un solo archivo de contrato. Las rutas van entre comillas invertidas. Lo que está afuera de este repo (un consumidor en otro repo, una verificación que corre otro equipo) va en texto, sin comillas invertidas. La verificación de cada lado es el test que compara datos reales de ese lado con el archivo del contrato.

| Frontera | Contrato | Proveedor | Consumidores | Verificación del proveedor | Verificación del consumidor |
|---|---|---|---|---|---|

## Compatibilidad

Un cambio es incompatible cuando deja sin andar a un consumidor que no se actualizó. No se hace de una vez: se agrega lo nuevo al lado de lo viejo, los consumidores se pasan, y lo viejo se quita después, en un trabajo aparte. Mientras tanto, lo viejo queda marcado `deprecated` en el contrato, con cuándo se quita en su descripción: `contrato.sh` lista esas líneas.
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

# candidatos: the files that look like contracts, one per line.
candidatos() {
  local f
  while IFS= read -r -d '' f; do
    looks_contract "$f" && printf '%s\n' "$f"
  done < <(git ls-files -z -co --exclude-standard 2>/dev/null | sort -zu)
}

if [ ! -f "$doc" ]; then
  if [ "$cmd" = estado ]; then
    echo "contratos: no existe $doc"
    found=$(candidatos | joined)
    [ -z "$found" ] || echo "parecen contratos: $found"
    echo "\`contrato.sh crear\` escribe el esqueleto."
    exit 0
  fi
  echo "no existe $doc: no hay nada que comprobar."
  exit 2
fi

rows=$(tabla "Fronteras" "Frontera;Contrato;Proveedor;Consumidores;Verificación del proveedor;Verificación del consumidor")
case "$rows" in
  '!sin-tabla'|'!columnas')
    echo "$doc no tiene una tabla de Fronteras con las columnas $COLS: no hay nada que comprobar."
    [ "$cmd" = estado ] && exit 0
    exit 2 ;;
esac

F_name=(); F_contract=(); F_prov=(); F_cons=(); F_vp=(); F_vc=()
while IFS="$US" read -r name contract prov cons vp vc; do
  [ -n "$name" ] || continue
  F_name+=("$name"); F_contract+=("$contract"); F_prov+=("$prov"); F_cons+=("$cons"); F_vp+=("$vp"); F_vc+=("$vc")
done <<EOF
$rows
EOF
nb=${#F_name[@]}

if [ "$nb" -eq 0 ] && [ "$cmd" != estado ]; then
  echo "la tabla de Fronteras no tiene filas: no hay nada que comprobar."
  exit 2
fi

# contract_of <i>: the path of the contract of that boundary, when its cell names exactly one.
contract_of() {
  local c
  c=$(bt "${F_contract[$1]}")
  [ "$(printf '%s\n' "$c" | grep -c .)" -eq 1 ] && printf '%s' "$c"
}

if [ "$cmd" = estado ]; then
  echo "contratos: $doc"
  echo "fronteras: $nb"
  named=""
  i=0
  while [ "$i" -lt "$nb" ]; do
    c=$(contract_of "$i")
    if [ -z "$c" ]; then what="sin un contrato nombrado"
    elif [ -f "$c" ]; then what="\`$c\` ($(plural "$(tr -d '\r' < "$c" | wc -l | tr -d ' ')" línea líneas))"
    else what="\`$c\` (no existe)"; fi
    named="$named$c"$'\n'
    echo "${F_name[$i]}: $what; proveedor: ${F_prov[$i]:-sin decir}; consumidores: ${F_cons[$i]:-sin decir}"
    if [ -n "$c" ] && [ -f "$c" ]; then
      old=$(grep -ni 'deprecated' "$c" | cut -d: -f1 | sed "s|^|$c:|" | joined)
      [ -z "$old" ] || echo "${F_name[$i]}: $(plural "$(printf '%s\n' "$old" | tr ',' '\n' | grep -c .)" "línea marcada" "líneas marcadas") \`deprecated\`, por quitar ($old)"
    fi
    i=$((i + 1))
  done
  loose=$(candidatos | grep -vxF -f <(printf '%s' "$named" | grep .) | joined)
  [ -z "$loose" ] || echo "parecen contratos y ninguna frontera los nombra: $loose"
  exit 0
fi

work=$(mktemp -d) || exit 1
trap 'rm -rf "$work"' EXIT
: > "$work/problems"
p() { printf 'problema: %s\n' "$1" >> "$work/problems"; }

finish() {  # finish <línea si no hay problemas>
  local n
  n=$(grep -c . "$work/problems")
  if [ "$n" -gt 0 ]; then
    cat "$work/problems"
    echo "$(plural "$n" problema problemas)."
    exit 1
  fi
  echo "$1"
  exit 0
}

if [ "$cmd" = comprobar ]; then
  : > "$work/owners"   # contrato US frontera
  # exist <i> <celda>: every path of the cell exists.
  exist() {
    local path bad=0
    while IFS= read -r path; do
      [ -n "$path" ] || continue
      [ -e "$path" ] || { p "$doc: la frontera ${F_name[$1]} nombra \`$path\`, que no existe (lo que está afuera de este repo va sin comillas invertidas)"; bad=1; }
    done <<EOF
$(bt "$2")
EOF
    return $bad
  }
  # names <rutas> <texto>: some of those files, or a file under those folders, holds that text.
  names() { printf '%s\n' "$1" | tr '\n' '\0' | xargs -0 grep -rqF -- "$2" 2>/dev/null; }
  # folder_of <contrato>: the folder that tells it apart from another contract of the table with the
  # same file name; nothing when the name is enough.
  folder_of() {
    local k=0 other mine theirs
    while [ "$k" -lt "$nb" ]; do
      other=$(contract_of "$k"); k=$((k + 1))
      [ "$other" != "$1" ] && [ "${other##*/}" = "${1##*/}" ] || continue
      mine=$1; theirs=$other
      while [ "${mine##*/}" = "${theirs##*/}" ]; do
        case "$mine" in */*) mine=${mine%/*} ;; *) return ;; esac
        case "$theirs" in */*) theirs=${theirs%/*} ;; *) break ;; esac
      done
      printf '%s' "${mine##*/}"
      return
    done
  }
  # verified <i> <celda> <lado>: the verification of that side is said, exists and names the contract.
  verified() {
    local paths c dir
    [ -n "$2" ] || { p "$doc: la frontera ${F_name[$1]} no dice cómo se verifica el $3"; return; }
    exist "$1" "$2" || return
    paths=$(bt "$2")
    c=$(contract_of "$1")
    [ -n "$paths" ] && [ -n "$c" ] || return
    dir=$(folder_of "$c")
    if [ -n "$dir" ] && names "$paths" "${c##*/}" && ! names "$paths" "$dir"; then
      p "$doc: la verificación del $3 de la frontera ${F_name[$1]} nombra \`${c##*/}\`, que es el nombre de más de un contrato, y no su carpeta (\`$dir\`)"
      return
    fi
    names "$paths" "${c##*/}" ||
      p "$doc: la verificación del $3 de la frontera ${F_name[$1]} no nombra el archivo del contrato (\`${c##*/}\`) en $(printf '%s\n' "$paths" | sed 's/.*/`&`/' | joined): tiene que comparar contra ese archivo"
  }
  i=0
  while [ "$i" -lt "$nb" ]; do
    n=$(bt "${F_contract[$i]}" | grep -c .)
    c=$(contract_of "$i")
    if [ "$n" -eq 0 ]; then p "$doc: la frontera ${F_name[$i]} no nombra su contrato: una ruta entre comillas invertidas"
    elif [ "$n" -gt 1 ]; then p "$doc: la frontera ${F_name[$i]} nombra más de un contrato: va uno solo, el que manda"
    else
      [ -f "$c" ] || p "$doc: el contrato de la frontera ${F_name[$i]}, \`$c\`, no existe"
      other=$(awk -F"$US" -v c="$c" '$1 == c { print $2; exit }' "$work/owners")
      if [ -n "$other" ]; then p "$doc: \`$c\` es el contrato de dos fronteras: $other y ${F_name[$i]}"
      else printf '%s%s%s\n' "$c" "$US" "${F_name[$i]}" >> "$work/owners"; fi
    fi
    if [ -z "${F_prov[$i]}" ]; then p "$doc: la frontera ${F_name[$i]} no dice quién provee"; else exist "$i" "${F_prov[$i]}"; fi
    if [ -z "${F_cons[$i]}" ]; then p "$doc: la frontera ${F_name[$i]} no dice quién consume"; else exist "$i" "${F_cons[$i]}"; fi
    verified "$i" "${F_vp[$i]}" proveedor
    verified "$i" "${F_vc[$i]}" consumidor
    i=$((i + 1))
  done
  finish "contratos: sin problemas ($(plural "$nb" frontera fronteras))"
fi

# --- rama ---

# resolve_base: sets base (and from, where it came from) unless --base already did. It never guesses:
# 1 when nothing says which one it is, 2 when it is not in this clone. A clone with no local copy of
# the base uses the one of origin. The same function is in revision.sh, merge.sh, contrato.sh and
# retro.sh, because each skill works on its own; tests/plantilla.test.sh fails if one differs.
resolve_base() {
  local b found=""
  if [ -z "$base" ] && [ -f .claude/hooks/guard-git.sh ]; then
    base=$(sed -n 's/^MAIN=//p' .claude/hooks/guard-git.sh | head -1 | tr -d '\r"'"'")
    [ -n "$base" ] && from="MAIN= de .claude/hooks/guard-git.sh"
  fi
  if [ -z "$base" ]; then
    for b in main master; do
      git show-ref --verify -q "refs/heads/$b" && found="$found $b"
    done
    set -- $found
    if [ $# -eq 1 ]; then
      base=$1; from="la única rama main o master de este clon"
    elif [ $# -eq 0 ]; then
      base=$(git symbolic-ref -q --short refs/remotes/origin/HEAD)
      from="la rama principal de origin"
    fi
  fi
  [ -n "$base" ] || return 1
  git rev-parse --verify -q "$base^{commit}" >/dev/null && return 0
  git rev-parse --verify -q "origin/$base^{commit}" >/dev/null || return 2
  base="origin/$base"
}
# branch_start: sets since, the commit where this branch leaves the base, and ahead, the remote branch
# it was measured from when the local base is behind it (no fetch is done here): what was brought in
# from the base is not of this branch. The same function is in revision.sh, contrato.sh and retro.sh:
# a test fails if they differ.
branch_start() {
  local up later
  ahead=""
  since=$(git merge-base "$base" HEAD 2>/dev/null) || { since=""; return 1; }
  up=$(git rev-parse --abbrev-ref "$base@{upstream}" 2>/dev/null) || up=""
  if [ -z "$up" ] && git show-ref --verify -q "refs/remotes/origin/$base"; then up="origin/$base"; fi
  [ -n "$up" ] && [ "$(git rev-parse "$up")" != "$(git rev-parse "$base")" ] || return 0
  git merge-base --is-ancestor "$base" "$up" || return 0
  later=$(git merge-base "$up" HEAD)
  if [ -n "$later" ] && [ "$later" != "$since" ]; then since=$later; ahead=$up; fi
  return 0
}

branch=$(git symbolic-ref --short -q HEAD) || { echo "HEAD no está en una rama: no hay rama que mirar."; exit 2; }
resolve_base
case $? in
  1) echo "No se pudo resolver la rama base. Pasala con: contrato.sh rama --base <rama>"; exit 6 ;;
  2) echo "La rama base '$base' ($from) no existe en este clon. Pasala con: contrato.sh rama --base <rama>"; exit 6 ;;
esac
if [ "$branch" = "$base" ]; then echo "Estás en la rama base ($base): no hay rama que mirar."; exit 2; fi
branch_start || { echo "'$branch' y '$base' no tienen un commit en común."; exit 6; }

# The steps of the branch: its commits, oldest first, and then what is not committed.
ids=(); subjects=()
n=0
while IFS= read -r c; do
  [ -n "$c" ] || continue
  git -c core.quotepath=false diff-tree --no-commit-id --name-only -r "$c" > "$work/step.$n"
  ids+=("$(git rev-parse --short "$c")"); subjects+=("$(git log -1 --format=%s "$c")")
  n=$((n + 1))
done < <(git rev-list --reverse --no-merges "$since..HEAD")
ncommits=$n
{ git -c core.quotepath=false diff --name-only HEAD; git -c core.quotepath=false ls-files -o --exclude-standard; } 2>/dev/null | sort -u > "$work/step.$n"
if [ -s "$work/step.$n" ]; then ids+=("sin commitear"); subjects+=(""); n=$((n + 1)); fi
nsteps=$n

echo "rama: $branch contra $base ($(plural "$ncommits" commit commits)${ahead:+; se mide desde $ahead, que está más adelante})"

EXEMPT='^(refactor|test|docs|style|chore|build|ci)(\([^)]*\))?:'

i=0
while [ "$i" -lt "$nb" ]; do
  name=${F_name[$i]}
  cpath=$(contract_of "$i")
  if [ -z "$cpath" ]; then echo "aviso: $name: no nombra un contrato, así que no se mira"; i=$((i + 1)); continue; fi
  sides=$(bt "${F_prov[$i]}"; bt "${F_cons[$i]}")
  # side_of <paso>: the code of the two sides of this boundary that the step touches.
  side_of() {
    local f s
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      [ "$f" = "$cpath" ] && continue
      is_code "$f" || continue
      while IFS= read -r s; do
        [ -n "$s" ] || continue
        case "$f" in "$s"|"$s"/*) printf '%s\n' "$f"; break ;; esac
      done <<EOF
$sides
EOF
    done < "$work/step.$1"
  }
  first=-1
  k=0
  while [ "$k" -lt "$nsteps" ]; do
    if grep -qxF -- "$cpath" "$work/step.$k"; then first=$k; break; fi
    k=$((k + 1))
  done

  if [ "$first" -lt 0 ]; then
    touched=$(k=0; while [ "$k" -lt "$nsteps" ]; do side_of "$k"; k=$((k + 1)); done | sort -u)
    if [ -z "$touched" ]; then echo "$name: el contrato no cambió en esta rama."
    else
      nt=$(printf '%s\n' "$touched" | grep -c .)
      echo "$name: el contrato no cambió en esta rama; $(plural "$nt" "archivo de código" "archivos de código") de sus dos lados sí ($(printf '%s\n' "$touched" | joined)). Si cambia algo que un consumidor puede ver, el contrato va primero."
    fi
    i=$((i + 1)); continue
  fi

  before=$(grep -c . "$work/problems")
  k=0
  while [ "$k" -lt "$first" ]; do
    files=$(side_of "$k" | joined)
    if [ -n "$files" ] && ! printf '%s' "${subjects[$k]}" | grep -qE "$EXEMPT"; then
      p "$name: el commit ${ids[$k]} (${subjects[$k]}) cambió código de la frontera antes que el contrato (${ids[$first]}): $files"
    fi
    k=$((k + 1))
  done
  after=0; afterwork=""; contractwork=""; changes=0
  k=$first
  while [ "$k" -lt "$nsteps" ]; do
    files=$(side_of "$k" | joined)
    if grep -qxF -- "$cpath" "$work/step.$k"; then
      changes=$((changes + 1))
      [ "${ids[$k]}" = "sin commitear" ] && contractwork=1
      if [ -n "$files" ]; then
        if [ "${ids[$k]}" = "sin commitear" ]; then p "$name: el contrato y código de la frontera ($files) están cambiados sin commitear: el contrato se commitea solo, antes"
        else p "$name: el commit ${ids[$k]} cambia el contrato junto con código de la frontera ($files): el contrato va solo, antes"; fi
      fi
    elif [ -n "$files" ]; then
      if [ "${ids[$k]}" = "sin commitear" ]; then afterwork=1; else after=$((after + 1)); fi
    fi
    k=$((k + 1))
  done
  if [ "$(grep -c . "$work/problems")" -eq "$before" ]; then
    if [ "${ids[$first]}" = "sin commitear" ]; then :
    elif [ "$after" -gt 0 ]; then echo "$name: el contrato cambió primero (${ids[$first]}), con $(plural "$after" commit commits) de código de la frontera después${afterwork:+ y código sin commitear}"
    elif [ -n "$afterwork" ]; then echo "$name: el contrato cambió primero (${ids[$first]}), con código de la frontera sin commitear después"
    else echo "$name: el contrato cambió en ${ids[$first]} y ningún commit posterior toca código de la frontera"; fi
  fi
  [ -z "$contractwork" ] || echo "aviso: $name: el contrato tiene cambios sin commitear"

  # A contract born in the branch is compared with its first committed version: on a boundary
  # that already worked, that first version is what the provider sends today.
  from=$since; label=${ahead:-$base}
  if ! git cat-file -e "$since:$cpath" 2>/dev/null; then
    echo "$name: el contrato es nuevo en esta rama"
    from=""
    # More than one change means the first one is a commit: what is not committed is the last step.
    if [ "$changes" -gt 1 ]; then from=${ids[$first]}; label="su primera versión (${ids[$first]})"; fi
  fi
  if [ -n "$from" ]; then
    git -c core.quotepath=false diff --unified=0 "$from" -- "$cpath" | tr -d '\r' | awk -v f="$cpath" '
      /^@@ / { split($2, a, ","); old = substr(a[1], 2) + 0; hunk = 1; next }
      !hunk { next }
      /^-/ { text = substr($0, 2); if (text ~ /[^ \t]/) print f ":" old ": " text; old++ }' > "$work/removed"
    nr=$(grep -c . "$work/removed")
    if [ "$nr" -eq 0 ]; then echo "$name: ninguna línea del contrato quitada ni cambiada desde $label"
    else
      if [ "$nr" -eq 1 ]; then echo "$name: 1 línea del contrato quitada o cambiada desde $label: es compatible o incompatible, y el informe dice cuál"
      else echo "$name: $nr líneas del contrato quitadas o cambiadas desde $label: cada una es compatible o incompatible, y el informe dice cuál"; fi
      head -40 "$work/removed" | sed 's/^/  /'
      [ "$nr" -le 40 ] || echo "  ... y $((nr - 40)) más"
    fi
  fi
  i=$((i + 1))
done

finish "rama: sin problemas de orden"
