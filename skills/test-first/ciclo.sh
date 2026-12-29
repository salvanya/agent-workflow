#!/usr/bin/env bash
# ciclo.sh: runs each step of a test-first cycle and keeps the evidence of it.
# Run it from inside the project. Commands run from the root of the project.
#
#   ciclo.sh [estado]                                 the criteria of the specification and their tests
#   ciclo.sh rojo [CA-xx ...] --espera <texto> -- <comando>
#                                                     runs the command: it has to fail, and name <texto>
#   ciclo.sh verde                                    runs the command of the open red: it has to pass
#   ciclo.sh fija [CA-xx ...] -- <comando>            a new test that passes with no code changed
#   ciclo.sh refactor [-- <comando>]                  the whole suite passes with the tests untouched
#   ciclo.sh canario [-- <comando>]                   with one line broken on purpose, a test has to fail
#   ciclo.sh evidencia                                the table of cycles of this branch
#
# Contract:
# - A test file is a file inside a folder called test, tests, __tests__, spec, specs, testing or
#   e2e, or whose name looks like test_x, x_test.y, x.test.y, x.spec.y, x_spec.y, XTest.y, XTests.y,
#   XSpec.y or conftest.py. Code is a file with a programming-language extension that is not a
#   test file. Documentation and configuration are neither.
# - Each step takes a picture of the working tree (a git tree object; nothing in the working tree
#   or the index changes) and compares it with the previous one:
#     rojo      refuses if code changed since the last verde, refactor or fija of this branch (or since
#               HEAD when there is none): before a red, only tests change.
#     verde     refuses if a test file changed since the red.
#     fija      needs a test file changed, and no code changed, since that same point; the
#               command has to pass. It records a test nobody saw fail (it pins down what the
#               code already does) and counts from then on as that point.
#     refactor  refuses if a test file changed since the last verde or refactor.
#     canario   needs code changed, and no test file changed, since the last verde, refactor or fija.
# - rojo is valid when the command fails and its output contains <texto> (case ignored, literal).
#   A second rojo while one is open replaces it. Cycles are numbered per branch.
# - estado prints `rama:`, `especificación:`, `criterios: N`, one line per criterion of
#   docs/especificacion.md (`CA-xx (paso N): file:line [y N más]` or `sin test`), `sin test:` and
#   `ciclos: N`. A criterion is a table row whose first cell is CA-xx, outside code blocks.
# - refactor is how code changed outside a red and its green is accepted: after tidying up, or
#   after fixing what a green broke elsewhere. Its command is the whole suite.
# - evidencia prints a markdown table (`| Ciclo | Criterio | Comando | Rojo | Verde |`), then
#   `cierre:`, one `pasó de entrada:` per fija, `canario:`, `sin test:` and an
#   `aviso:` when code differs from the last verde or refactor. It closes with two `informe:`
#   lines that name the parts of the report.
# - The record lives in agent-workflow/ciclos inside the git folder shared by every worktree.
# - Exit: 0 done; 1 not a git repo; 2 the tests did not do what the step needs (rojo: they pass;
#   verde, refactor, fija: they fail; canario: they pass); 3 the red failed for another reason, or the
#   command could not run; 4 the working tree is not what the step needs (see above; canario: no
#   code changed); 5 wrong usage; 6 no red is open (verde), a red is open (fija), or no cycle is
#   closed or a red is open (refactor, canario; for canario a fija also counts, so a test that
#   was fixed before the first cycle can have its canary); 7 a test file changed when it must not.

usage() {
  echo "Uso: ciclo.sh [estado] | rojo [CA-xx ...] --espera <texto> -- <comando> | verde | fija [CA-xx ...] -- <comando> | refactor [-- <comando>] | canario [-- <comando>] | evidencia"
  exit 5
}

cmd=${1:-estado}
[ $# -gt 0 ] && shift
codes=""; espera=""; cmdv=()
case "$cmd" in
  estado|verde|evidencia) [ $# -eq 0 ] || usage ;;
  rojo)
    while [ $# -gt 0 ]; do
      case "$1" in
        --) shift; cmdv=("$@"); break ;;
        --espera) [ $# -ge 2 ] || usage; espera=$2; shift 2 ;;
        *) printf '%s' "$1" | grep -Eq '^CA-[0-9]+$' || usage; codes="${codes:+$codes }$1"; shift ;;
      esac
    done
    [ -n "$espera" ] && [ ${#cmdv[@]} -gt 0 ] || usage ;;
  fija)
    while [ $# -gt 0 ]; do
      case "$1" in
        --) shift; cmdv=("$@"); break ;;
        *) printf '%s' "$1" | grep -Eq '^CA-[0-9]+$' || usage; codes="${codes:+$codes }$1"; shift ;;
      esac
    done
    [ ${#cmdv[@]} -gt 0 ] || usage ;;
  refactor|canario)
    if [ $# -gt 0 ]; then
      [ "$1" = "--" ] && [ $# -ge 2 ] || usage
      shift; cmdv=("$@")
    fi ;;
  *) usage ;;
esac

git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "No es un repositorio git."; exit 1; }
cd "$(git rev-parse --show-toplevel)" || exit 1
branch=$(git branch --show-current)
[ -n "$branch" ] || branch="(sin rama)"
# pwd -W (Git Bash): a path that git for Windows understands even with MSYS_NO_PATHCONV=1.
dir="$(cd "$(git rev-parse --git-common-dir)" && { pwd -W 2>/dev/null || pwd; })/agent-workflow/ciclos"
log="$dir/registro"
slug=$(printf '%s' "$branch" | cksum | cut -d' ' -f1)
salida="$dir/$slug.salida.txt"
spec=docs/especificacion.md
TAB=$(printf '\t')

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

# snap: the tree object of the working tree as it is now (tracked and new files, not the ignored).
snap() {
  local idx="$dir/indice.$$" t=""
  mkdir -p "$dir"
  cp "$(git rev-parse --git-path index)" "$idx" 2>/dev/null
  GIT_INDEX_FILE="$idx" git add -A >/dev/null 2>&1 && t=$(GIT_INDEX_FILE="$idx" git write-tree 2>/dev/null)
  rm -f "$idx"
  [ -n "$t" ] && printf '%s\n' "$t"
}
nosnap() { echo "No se pudo leer el estado del árbol de trabajo (\`git add -A\` o \`git write-tree\` fallaron): no se registró nada."; exit 1; }
# mine <fase>: the lines of the record of this branch with that step (all the steps if empty).
mine() {
  [ -f "$log" ] || return 0
  awk -F'\t' -v b="$branch" -v f="$1" '$1 == b && (f == "" || $3 == f)' "$log"
}
field() { printf '%s\n' "$1" | cut -d"$TAB" -f"$2"; }
record() {  # record <n> <fase> <tree> <codes> <extra> <command shown>
  mkdir -p "$dir"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$branch" "$1" "$2" "$(date +%F)" "$3" "$4" "$5" "$6" >> "$log"
}
one_line() { printf '%s' "$1" | tr '\t' ' ' | sed 's/^ *//; s/ *$//' | cut -c1-160; }

# The state of this branch: how many cycles, whether the last one is open, and the tree to
# compare with (the last verde or refactor, else HEAD).
last_red=$(mine rojo | tail -1)
ncycles=$(field "$last_red" 2); ncycles=${ncycles:-0}
last_ok=$(mine "" | awk -F'\t' '$3 == "verde" || $3 == "refactor" || $3 == "fija"' | tail -1)
nclosed=$(mine verde | wc -l | tr -d ' ')
nfixed=$(mine fija | wc -l | tr -d ' ')
open=0
if [ "$ncycles" -gt 0 ] && ! mine verde | awk -F'\t' -v n="$ncycles" '$2 == n { found = 1 } END { exit !found }'; then open=1; fi
base=$(field "$last_ok" 5)
frombase="desde el último verde"
if [ -z "$base" ] || ! git cat-file -e "$base^{tree}" 2>/dev/null; then
  base=$(git rev-parse -q --verify "HEAD^{tree}" 2>/dev/null || git hash-object -t tree /dev/null)
  frombase=""
fi

# changed <tree a> <tree b>: sets tests_changed and code_changed (comma separated) and code_files.
changed() {
  tests_changed=""; code_changed=""; code_files=()
  local f
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    if is_test "$f"; then tests_changed="${tests_changed:+$tests_changed, }$f"
    elif is_code "$f"; then code_changed="${code_changed:+$code_changed, }$f"; code_files+=("$f"); fi
  done <<EOF
$(git -c core.quotepath=false diff-tree -r --name-only --no-renames "$1" "$2")
EOF
}
# summary <tree a> <tree b>: "file (+a -d), file (+a -d)" for the code files set by changed.
summary() {
  [ ${#code_files[@]} -gt 0 ] || return 0
  git -c core.quotepath=false diff --numstat --no-renames "$1" "$2" -- "${code_files[@]}" \
    | awk -F'\t' '{ printf "%s%s (+%s -%s)", (NR > 1 ? ", " : ""), $3, $1, $2 }'
}
shown() { printf '%s' "$*"; }
run_cmd() {  # run_cmd <args...>: runs them, keeps the output in $salida and the exit code in $code.
  mkdir -p "$dir"
  "$@" > "$salida" 2>&1
  code=$?
}
load_cmd() {  # the command of the last red of this branch, into cmdv.
  cmdv=()
  local a
  [ -f "$dir/$slug.cmd" ] || return 1
  while IFS= read -r -d '' a; do cmdv+=("$a"); done < "$dir/$slug.cmd"
  [ ${#cmdv[@]} -gt 0 ]
}
tail_out() { echo "salida:"; tail -15 "$salida" | sed 's/^/  /'; echo "salida completa: $salida"; }

# criteria: prints one line per criterion ("CA-xx<TAB>paso<TAB>where") and sets untested.
criteria() {
  untested=""; ncriteria=0; lines=""
  [ -f "$spec" ] || return 0
  local list found tests=() f code step where n
  list=$(tr -d '\r' < "$spec" | awk '
    /^[ \t]*```/ { fence = !fence; next }
    fence { next }
    /^### Paso [0-9]+/ { step = $3; sub(/[^0-9].*$/, "", step); next }
    /^\| *CA-[0-9]+ *\|/ { code = $0; sub(/^\| */, "", code); sub(/ *\|.*$/, "", code); if (!(code in seen)) { seen[code] = 1; print code "\t" step } }')
  while IFS= read -r -d '' f; do is_test "$f" && [ -f "$f" ] && tests+=("$f"); done < <(git ls-files -z -co --exclude-standard | sort -z)
  found=""
  [ ${#tests[@]} -gt 0 ] && found=$(grep -nHoE 'CA-[0-9]+' "${tests[@]}" 2>/dev/null | awk '!seen[$0]++')
  while IFS="$TAB" read -r code step; do
    [ -n "$code" ] || continue
    ncriteria=$((ncriteria + 1))
    where=$(printf '%s\n' "$found" | awk -v c="$code" '{ k = $0; sub(/^.*:/, "", k) } k == c { n++; if (n == 1) { first = $0; sub(/:[^:]*$/, "", first) } } END { if (n) print first (n > 1 ? " y " (n - 1) " más" : "") }')
    if [ -z "$where" ]; then where="sin test"; untested="${untested:+$untested, }$code"; fi
    lines="$lines$code${step:+ (paso $step)}: $where
"
  done <<EOF
$list
EOF
}

case "$cmd" in
  estado)
    echo "rama: $branch"
    if [ -f "$spec" ]; then echo "especificación: $spec"; else echo "especificación: no hay $spec"; fi
    criteria
    echo "criterios: $ncriteria"
    printf '%s' "$lines"
    [ "$ncriteria" -gt 0 ] && echo "sin test: ${untested:-ninguno}"
    if [ "$open" -eq 1 ]; then echo "ciclos: $ncycles (el $ncycles está en rojo)"; else echo "ciclos: $ncycles"; fi
    exit 0 ;;

  rojo)
    tree=$(snap) || nosnap
    changed "$base" "$tree"
    if [ -n "$code_changed" ]; then
      if [ -n "$frombase" ]; then echo "antes del rojo solo cambian tests. Cambió código $frombase: $code_changed"
      else echo "antes del rojo solo cambian tests. Hay código modificado: $code_changed"; fi
      echo "Si es la implementación, deshacela: primero va el test. Si es un cambio de estructura, corré \`ciclo.sh refactor\`."
      exit 4
    fi
    run_cmd "${cmdv[@]}"
    if [ "$code" -eq 0 ]; then
      echo "no hay rojo: el comando pasó. O el test no prueba el comportamiento, o el comportamiento ya existe."
      echo "Si ya existe y el test sirve, \`ciclo.sh fija\` lo registra como un test que pasó de entrada."
      exit 2
    fi
    if [ "$code" -eq 126 ] || [ "$code" -eq 127 ]; then
      echo "el comando no se pudo correr (salió con $code): $(shown "${cmdv[@]}")"
      tail_out; exit 3
    fi
    failure=$(grep -iF -m1 -- "$espera" "$salida")
    if [ -z "$failure" ]; then
      echo "falló, pero la salida no nombra \"$espera\". Puede ser un rojo por otro motivo: un import, la sintaxis, cero tests."
      tail_out; exit 3
    fi
    n=$ncycles; [ "$open" -eq 1 ] || n=$((ncycles + 1))
    record "$n" rojo "$tree" "$codes" "$(one_line "$failure")" "$(shown "${cmdv[@]}" | tr '\t\n' '  ')"
    printf '%s\0' "${cmdv[@]}" > "$dir/$slug.cmd"
    echo "rojo: ciclo $n, ${codes:-sin criterio}"
    echo "comando: $(shown "${cmdv[@]}")"
    echo "el comando salió con: $code"
    echo "falla: $(one_line "$failure")"
    if [ -n "$tests_changed" ]; then echo "tests que cambiaron: $tests_changed"
    else echo "aviso: ningún archivo de test cambió ${frombase:-desde el último commit}. ¿El test ya estaba?"; fi
    echo "salida completa: $salida"
    exit 0 ;;

  verde)
    [ "$open" -eq 1 ] || { echo "no hay un rojo abierto: primero \`ciclo.sh rojo\`."; exit 6; }
    red=$(field "$last_red" 5); codes=$(field "$last_red" 6)
    tree=$(snap) || nosnap
    changed "$red" "$tree"
    if [ -n "$tests_changed" ]; then
      echo "el test cambió después del rojo: $tests_changed"
      echo "Un test se cambia antes del rojo: el rojo se corre de nuevo, y recién después el verde."
      exit 7
    fi
    load_cmd || { echo "no se encuentra el comando del rojo: corré \`ciclo.sh rojo\` de nuevo."; exit 6; }
    run_cmd "${cmdv[@]}"
    if [ "$code" -ne 0 ]; then
      echo "todavía en rojo (salió con $code): $(shown "${cmdv[@]}")"
      tail_out; exit 2
    fi
    what=$(summary "$red" "$tree")
    record "$ncycles" verde "$tree" "$codes" "$what" "$(shown "${cmdv[@]}" | tr '\t\n' '  ')"
    echo "verde: ciclo $ncycles, ${codes:-sin criterio}"
    echo "comando: $(shown "${cmdv[@]}")"
    if [ -n "$what" ]; then echo "cambió: $what"
    else echo "aviso: no cambió ningún archivo de código entre el rojo y el verde."; fi
    exit 0 ;;

  fija)
    [ "$open" -eq 0 ] || { echo "hay un rojo abierto (ciclo $ncycles): primero \`ciclo.sh verde\`."; exit 6; }
    tree=$(snap) || nosnap
    changed "$base" "$tree"
    [ -z "$code_changed" ] || { echo "un test que pasa de entrada no trae código. Cambió: $code_changed"; exit 4; }
    [ -n "$tests_changed" ] || { echo "ningún archivo de test cambió ${frombase:-desde el último commit}: no hay nada que fijar."; exit 4; }
    run_cmd "${cmdv[@]}"
    if [ "$code" -ne 0 ]; then
      echo "el comando falla (salió con $code): no es un test que ya pasa. Si es el test de lo que falta, va con \`ciclo.sh rojo\`."
      tail_out; exit 2
    fi
    record - fija "$tree" "$codes" "$tests_changed" "$(shown "${cmdv[@]}" | tr '\t\n' '  ')"
    # Without a red on this branch, this is the command the canary of this test runs.
    [ -f "$dir/$slug.cmd" ] || printf '%s\0' "${cmdv[@]}" > "$dir/$slug.cmd"
    echo "fija: ${codes:-sin criterio}"
    echo "comando: $(shown "${cmdv[@]}")"
    echo "tests que cambiaron: $tests_changed"
    echo "Pasó sin cambiar código: nunca se vio fallar. Un canario tiene que ponerlo en rojo antes de darlo por bueno."
    exit 0 ;;

  refactor|canario)
    [ "$open" -eq 0 ] || { echo "hay un rojo abierto (ciclo $ncycles): primero \`ciclo.sh verde\`."; exit 6; }
    if [ "$cmd" = canario ]; then
      [ "$nclosed" -gt 0 ] || [ "$nfixed" -gt 0 ] || { echo "no hay ningún ciclo cerrado ni un test fijado en esta rama: primero un rojo y su verde, o \`ciclo.sh fija\`."; exit 6; }
    else
      [ "$nclosed" -gt 0 ] || { echo "no hay ningún ciclo cerrado en esta rama: primero un rojo y su verde."; exit 6; }
    fi
    tree=$(snap) || nosnap
    changed "$base" "$tree"
    if [ "$cmd" = refactor ] && [ -n "$tests_changed" ]; then
      echo "un refactor no cambia tests: $tests_changed"
      echo "Si hace falta otro test, es un ciclo nuevo: \`ciclo.sh rojo\`."
      exit 7
    fi
    if [ "$cmd" = canario ]; then
      [ -z "$tests_changed" ] || { echo "el canario no toca los tests: $tests_changed"; exit 4; }
      [ -n "$code_changed" ] || { echo "no hay ningún cambio de código puesto: rompé una línea del código nuevo y corré \`ciclo.sh canario\`."; exit 4; }
    fi
    if [ ${#cmdv[@]} -eq 0 ]; then
      load_cmd || { echo "no se encuentra el comando del último rojo: pasalo con \`-- <comando>\`."; exit 6; }
    fi
    run_cmd "${cmdv[@]}"
    if [ "$cmd" = refactor ]; then
      if [ "$code" -ne 0 ]; then
        echo "el refactor rompió algo (salió con $code): $(shown "${cmdv[@]}")"
        tail_out; exit 2
      fi
      what=$(summary "$base" "$tree")
      record - refactor "$tree" "" "$what" "$(shown "${cmdv[@]}" | tr '\t\n' '  ')"
      echo "refactor: pasa"
      echo "comando: $(shown "${cmdv[@]}")"
      echo "cambió: ${what:-nada}"
      exit 0
    fi
    at=$(git -c core.quotepath=false diff -U0 --no-renames "$base" "$tree" -- "${code_files[0]}" | awk '/^@@/ { n = $3; sub(/^\+/, "", n); sub(/,.*$/, "", n); print n; exit }')
    at="${code_files[0]}:${at:-1}"
    echo "comando: $(shown "${cmdv[@]}")"
    if [ "$code" -ne 0 ]; then
      record - canario "" "" "lo vieron ($at)" "$(shown "${cmdv[@]}" | tr '\t\n' '  ')"
      echo "canario: lo vieron ($at)"
      echo "Ahora deshacé el cambio con la misma herramienta con la que lo hiciste, y mirá con \`git diff\` que el archivo quedó como estaba, antes de seguir."
      exit 0
    fi
    record - canario "" "" "nadie lo vio ($at)" "$(shown "${cmdv[@]}" | tr '\t\n' '  ')"
    echo "canario: nadie lo vio ($at)"
    echo "Ningún test falló con esa línea rota: o falta un test (un rojo nuevo), o esa línea sobra. Deshacé el cambio y mirá con \`git diff\` que el archivo quedó como estaba."
    exit 2 ;;

  evidencia)
    # The parts of the report, printed where the report is about to be written.
    informe() {
      echo "informe: lo de arriba va entero, en un bloque de código. Después, en este orden: la suite entera (el comando y los números de su salida), los canarios, si hubo (qué línea y si lo vieron), lo que quedó sin cubrir y lo que se decidió sin preguntar, con (inferido)."
      echo "informe: si fue un bug, después de los canarios van **Invariante:**, **Hermanos:**, **Llamadores legítimos:** y **Compuertas:**, como en la sección 6 de bug.md."
    }
    echo "rama: $branch"
    pinned=$(mine fija | awk -F'\t' '{ printf "pasó de entrada: %s (%s)\n", ($6 == "" ? "sin criterio" : $6), $7 }')
    if [ "$ncycles" -eq 0 ]; then echo "ciclos: 0"; [ -z "$pinned" ] || printf '%s\n' "$pinned"; informe; exit 0; fi
    echo "ciclos: $ncycles"
    echo "| Ciclo | Criterio | Comando | Rojo | Verde |"
    echo "|---|---|---|---|---|"
    n=1
    while [ "$n" -le "$ncycles" ]; do
      r=$(mine rojo | awk -F'\t' -v n="$n" '$2 == n' | tail -1)
      g=$(mine verde | awk -F'\t' -v n="$n" '$2 == n' | tail -1)
      if [ -n "$g" ]; then gs=$(field "$g" 7); green="pasa; ${gs:-sin cambios de código}"; else green="sin verde"; fi
      crit=$(field "$r" 6)
      printf '| %s | %s | `%s` | %s | %s |\n' "$n" "${crit:-sin criterio}" "$(field "$r" 8)" "$(field "$r" 7 | sed 's/|/\\|/g')" "$green"
      n=$((n + 1))
    done
    suites=$(mine refactor | wc -l | tr -d ' ')
    if [ "$suites" -gt 0 ]; then echo "cierre: \`$(field "$(mine refactor | tail -1)" 8)\` en verde; si no es el de toda la suite, falta"
    else echo "cierre: ninguno; si el comando de los ciclos no es el de toda la suite, falta \`ciclo.sh refactor -- <comando de toda la suite>\`"; fi
    [ -z "$pinned" ] || printf '%s\n' "$pinned"
    canaries=$(mine canario | cut -d"$TAB" -f7)
    if [ -n "$canaries" ]; then printf '%s\n' "$canaries" | sed 's/^/canario: /'; else echo "canario: ninguno"; fi
    criteria
    if [ ! -f "$spec" ]; then echo "sin test: no hay $spec"
    else echo "sin test: ${untested:-ninguno}"; fi
    if [ "$open" -eq 0 ]; then
      tree=$(snap) || nosnap
      changed "$base" "$tree"
      [ -z "$code_changed" ] || echo "aviso: hay código distinto del último verde: $code_changed. Si es el canario, deshacelo; si es un refactor, corré \`ciclo.sh refactor\`."
    fi
    informe
    exit 0 ;;
esac
