#!/usr/bin/env bash
# Prueba de comportamiento de revision.sh, el script con el que review-branch calcula qué
# se revisa (rama, base, commits, archivos) y registra el veredicto de cada commit.
# Uso (en Windows, desde Git Bash): bash tests/revision.test.sh

set -u
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/skills/review-branch/revision.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0

ok() { echo "ok    $1"; }
bad() { echo "FALLA $1"; fails=$((fails + 1)); }
has() { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1: falta '$3' en: $2" ;; esac; }
hasnt() { case "$2" in *"$3"*) bad "$1: sobra '$3' en: $2" ;; *) ok "$1" ;; esac; }
is() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1: se esperaba '$3' y salió '$2'"; fi; }
run() {  # run <carpeta> [argumentos...]
  local dir=$1; shift
  out=$(cd "$dir" && bash "$SCRIPT" "$@" 2>&1)
  code=$?
}
reg() { run "$1" registrar "$2" "$(git -C "$1" rev-parse HEAD)"; }
exits() { if [ "$code" -eq "$2" ]; then ok "$1"; else bad "$1: salió con $code y se esperaba $2: $out"; fi; }
g() { git -C "$1" -c user.name=Test -c user.email=test@example.com "${@:2}"; }
commit() {  # commit <repo> <archivo> <texto>
  mkdir -p "$(dirname "$1/$2")"
  echo "$3" >> "$1/$2"
  g "$1" add -A 2>/dev/null
  g "$1" commit -q -m "$3"
}
# new <nombre> [rama]: un repo con un commit en la rama principal y el hook que la nombra.
new() {
  local r="$TMP/$1" main=${2:-main}
  git init -q -b "$main" "$r"
  mkdir -p "$r/.claude/hooks"
  printf '#!/usr/bin/env bash\nMAIN=%s\n' "$main" > "$r/.claude/hooks/guard-git.sh"
  commit "$r" README.md "inicial"
}

# --- Fuera de un repo y sin argumentos ---
mkdir -p "$TMP/suelto"
run "$TMP/suelto" alcance
exits "fuera de un repo git termina con 1" 1
new uso
run "$TMP/uso"
exits "sin argumentos termina con 5" 5
has "sin argumentos muestra cómo se usa" "$out" "alcance"
run "$TMP/uso" otracosa
exits "un comando que no existe termina con 5" 5

# --- alcance: una rama con dos commits ---
R="$TMP/repo ñ con espacios"
new "repo ñ con espacios"
g "$R" switch -q -c feat/turnos
commit "$R" src/turnos.js "primer cambio"
commit "$R" tests/turnos.test.js "segundo cambio"
run "$R" alcance
exits "una rama con commits termina con 0" 0
has "dice la rama" "$out" "rama: feat/turnos"
has "dice la base y de dónde la sacó" "$out" "base: main (MAIN= de .claude/hooks/guard-git.sh)"
has "dice desde qué commit" "$out" "desde: $(g "$R" merge-base main HEAD)"
has "dice hasta qué commit" "$out" "hasta: $(g "$R" rev-parse HEAD)"
has "cuenta los commits" "$out" "commits: 2"
has "cuenta los archivos" "$out" "archivos: 2"
has "lista un archivo agregado" "$out" "A	src/turnos.js"
has "lista el otro" "$out" "A	tests/turnos.test.js"
has "sin cambios sueltos lo dice" "$out" "sin commitear: 0"
has "sin docs/estado.md lo dice" "$out" "paso: no hay docs/estado.md"

# --- alcance: cambios sin commitear ---
echo "a medias" >> "$R/src/turnos.js"
echo "nota" > "$R/notas.txt"
run "$R" alcance
exits "con cambios sin commitear igual termina con 0" 0
has "cuenta los cambios sin commitear" "$out" "sin commitear: 2"
has "los lista" "$out" "src/turnos.js"
g "$R" checkout -q -- src/turnos.js
rm "$R/notas.txt"

# --- alcance: la fila de estado.md que nombra la rama ---
mkdir -p "$R/docs"
printf '# Estado\n\n## Notas\n\n| Nota | Rama |\n|---|---|\n| se probó antes | feat/turnos |\n\n## Pasos\n\n| Paso | Estado | Rama o commit | Quién | Actualizado | Pendiente |\n|---|---|---|---|---|---|\n| 1: reservar | hecho | `a1b2c3d` | Ana | 2026-12-01 | |\n| 3: avisos | en curso | `feat/turnos-v2` | Beto | 2026-12-18 | |\n| 2: cancelar | en curso | `feat/turnos` | Ana | 2026-12-18 | el aviso |\n\n## Descartado\n\n| Qué | Por qué |\n|---|---|\n| la rama feat/turnos vieja | se rehízo |\n' > "$R/docs/estado.md"
g "$R" add -A 2>/dev/null; g "$R" commit -q -m "estado"
run "$R" alcance
has "muestra la fila del paso que nombra la rama" "$out" "paso: | 2: cancelar | en curso"
hasnt "no toma una fila de otra tabla" "$out" "se rehízo"
hasnt "no toma una fila de una tabla anterior a Pasos" "$out" "se probó antes"
hasnt "no toma una rama que solo empieza igual" "$out" "3: avisos"
g "$R" switch -q -c feat/otra
commit "$R" src/otra.js "otra"
run "$R" alcance
has "si ninguna fila nombra la rama lo dice" "$out" "paso: ninguna fila de docs/estado.md nombra esta rama"
g "$R" switch -q feat/turnos

# --- alcance: nada para revisar ---
g "$R" switch -q main
run "$R" alcance
exits "en la rama base termina con 2" 2
has "y dice por qué" "$out" "rama base"
g "$R" switch -q -c feat/vacia
run "$R" alcance
exits "una rama sin commits propios termina con 2" 2
g "$R" switch -q feat/turnos

# --- alcance: de dónde sale la base ---
new enmaster master
g "$TMP/enmaster" switch -q -c fix/x
commit "$TMP/enmaster" a.txt "x"
run "$TMP/enmaster" alcance
has "toma la base del hook aunque no sea main" "$out" "base: master (MAIN= de"

git init -q -b main "$TMP/sinhook"
commit "$TMP/sinhook" a.txt "inicial"
g "$TMP/sinhook" switch -q -c fix/x
commit "$TMP/sinhook" a.txt "x"
run "$TMP/sinhook" alcance
exits "sin hook y con una sola rama principal posible termina con 0" 0
has "y dice que la base es la única main o master local" "$out" "base: main (la única rama main o master"

g "$TMP/sinhook" branch master main
run "$TMP/sinhook" alcance
exits "sin hook y con main y master no elige sola: termina con 3" 3
has "y pide la base" "$out" "--base"
run "$TMP/sinhook" alcance --base master
exits "con --base se resuelve" 0
has "y dice que la base vino del argumento" "$out" "base: master (--base)"
run "$TMP/sinhook" alcance --base noexiste
exits "una base que no existe termina con 3" 3

git init -q -b main "$TMP/origen"
commit "$TMP/origen" a.txt "inicial"
git clone -q "$TMP/origen" "$TMP/clon" 2>/dev/null
g "$TMP/clon" branch -q develop
g "$TMP/clon" switch -q -c fix/x
g "$TMP/clon" branch -q -D main
commit "$TMP/clon" a.txt "x"
run "$TMP/clon" alcance
exits "sin hook ni rama local toma la rama principal del remoto" 0
has "y lo dice" "$out" "base: origin/main (la rama principal de origin)"

# --- estado y registrar ---
run "$R" estado
exits "un commit sin revisión: estado termina con 6" 6
has "y lo dice" "$out" "sin revisión"

before=$(g "$R" status --short)
reg "$R" aprobada
exits "registrar aprobada termina con 0" 0
has "confirma lo registrado con el commit" "$out" "aprobada $(g "$R" rev-parse --short HEAD)"
is "registrar no cambia el árbol de trabajo" "$(g "$R" status --short)" "$before"
if [ -f "$R/.git/agent-workflow/revisiones" ]; then ok "guarda el registro dentro de .git"; else bad "guarda el registro dentro de .git: no está en $R/.git/agent-workflow/revisiones"; fi
run "$R" estado
exits "después de aprobar: estado termina con 0" 0
has "y dice que está aprobada" "$out" "aprobada"

commit "$R" src/turnos.js "un cambio después de la revisión"
run "$R" estado
exits "si la rama cambió después de aprobar: estado termina con 6" 6
has "y dice que la rama cambió" "$out" "cambió después"

reg "$R" rechazada
exits "registrar rechazada termina con 0" 0
has "cuenta el primer rechazo" "$out" "rechazos seguidos: 1"
run "$R" estado
exits "con el commit rechazado: estado termina con 7" 7
commit "$R" src/turnos.js "arreglo"
reg "$R" rechazada
has "cuenta el segundo rechazo seguido" "$out" "rechazos seguidos: 2"
has "y avisa que se le pasa a la persona" "$out" "persona"
run "$R" estado
exits "con dos rechazos seguidos: estado termina con 9" 9
commit "$R" src/turnos.js "otro arreglo"
run "$R" estado
exits "y un commit nuevo no saltea el freno: sigue en 9" 9
has "y manda a pasárselo a la persona" "$out" "persona"
reg "$R" aprobada
has "una aprobación pone los rechazos en cero" "$out" "rechazos seguidos: 0"

g "$R" switch -q feat/otra
run "$R" estado
exits "los veredictos de una rama no valen para otra" 6
g "$R" switch -q feat/turnos
g "$R" branch -q feat/copia
g "$R" switch -q feat/copia
run "$R" estado
exits "ni para otra rama que apunta al mismo commit" 6
g "$R" switch -q feat/turnos

echo "a medias" >> "$R/src/turnos.js"
lines_before=$(wc -l < "$R/.git/agent-workflow/revisiones")
reg "$R" aprobada
exits "con cambios sin commitear en archivos seguidos, registrar termina con 4" 4
is "y no registra nada" "$(wc -l < "$R/.git/agent-workflow/revisiones")" "$lines_before"
g "$R" checkout -q -- src/turnos.js
echo "nota" > "$R/notas.txt"
reg "$R" aprobada
exits "un archivo nuevo sin seguir no impide registrar" 0
rm "$R/notas.txt"

reg "$R" quizas
exits "un veredicto que no existe termina con 5" 5
run "$R" registrar aprobada
exits "sin el commit revisado termina con 5" 5
lines_before=$(wc -l < "$R/.git/agent-workflow/revisiones")
run "$R" registrar aprobada "$(git -C "$R" rev-parse HEAD~1)"
exits "si HEAD ya no es el commit revisado termina con 8" 8
has "y dice que la rama se movió" "$out" "se movió"
is "y no registra nada" "$(wc -l < "$R/.git/agent-workflow/revisiones")" "$lines_before"
run "$R" registrar aprobada noexiste
exits "un commit que no existe termina con 5" 5
run "$R" registrar aprobada "$(git -C "$R" rev-parse --short HEAD)"
exits "acepta el commit abreviado" 0

# --- worktrees: el registro es uno solo para todo el repo ---
g "$R" worktree add -q "$TMP/wt" -b feat/wt main 2>/dev/null
commit "$TMP/wt" src/wt.js "en el worktree"
reg "$TMP/wt" aprobada
exits "registrar desde un worktree termina con 0" 0
if grep -q "feat/wt" "$R/.git/agent-workflow/revisiones"; then ok "el veredicto del worktree queda en el registro común"; else bad "el veredicto del worktree queda en el registro común"; fi

# --- La base local quedó atrás de la del remoto: lo ya publicado no es trabajo de la rama ---
new atras
A="$TMP/atras"
git init -q --bare -b main "$A.git"
g "$A" remote add origin "$A.git"
g "$A" push -q -u origin main
g "$A" switch -q -c feat/x
commit "$A" src/x.js "cambio de la rama"
git clone -q "$A.git" "$TMP/atras-otra"
commit "$TMP/atras-otra" ajeno.txt "cambio de otra persona"
g "$TMP/atras-otra" push -q origin main
g "$A" fetch -q origin
g "$A" merge -q --no-edit origin/main
run "$A" alcance
exits "con la base local atrás del remoto termina con 0" 0
has "mide desde la base del remoto" "$out" "desde: $(git -C "$A" rev-parse origin/main)"
has "y lo dice" "$out" "se mide desde origin/main"
hasnt "no lista el archivo de la otra persona" "$out" "ajeno.txt"
has "lista el de la rama" "$out" "src/x.js"
g "$A" switch -q main
commit "$A" local.txt "commit local sin publicar"
g "$A" switch -q feat/x
run "$A" alcance
hasnt "si la base local y la del remoto se separaron, no elige la del remoto" "$out" "se mide desde origin/main"

# --- La revisión anterior de la rama: la segunda mira lo que cambió desde ahí ---
new otra-vez
O="$TMP/otra-vez"
g "$O" switch -q -c feat/a
commit "$O" src/a.js "primer cambio"
commit "$O" src/b.js "segundo cambio"
run "$O" alcance
has "sin veredicto previo, lo dice" "$out" "revisión anterior: ninguna"
reg "$O" rechazada
before=$(git -C "$O" rev-parse HEAD)
commit "$O" src/a.js "arreglo"
g "$O" switch -q main
commit "$O" ajeno.txt "cambio en main"
g "$O" switch -q feat/a
g "$O" merge -q --no-edit main
run "$O" alcance
has "nombra el veredicto y el commit anteriores" "$out" "revisión anterior: rechazada $before"
has "cuenta lo que la rama cambió desde entonces" "$out" "cambió desde entonces: 1"
after=${out#*cambió desde entonces}
has "y lista el archivo del arreglo" "$after" "src/a.js"
hasnt "sin el que no cambió" "$after" "src/b.js"
hasnt "ni el que trajo la base" "$after" "ajeno.txt"
has "el rango entero sigue a la vista" "$out" "archivos: 2"
g "$O" switch -q -c feat/otra
run "$O" alcance
has "el veredicto de otra rama no cuenta" "$out" "revisión anterior: ninguna"
g "$O" switch -q feat/a
g "$O" reset -q --hard main
commit "$O" src/c.js "la rama se rehízo"
run "$O" alcance
has "si el commit revisado ya no está en la rama, se revisa entera" "$out" "revisión anterior: ninguna que sirva"

# --- Un clon de una sola rama: no hay main local, y la de origin dice lo mismo ---
new publicado
g "$TMP/publicado" switch -q -c feat/a
commit "$TMP/publicado" src/a.js "cambio"
git clone -q -b feat/a "$TMP/publicado" "$TMP/clon" 2>/dev/null
run "$TMP/clon" alcance
exits "sin main local, usa la de origin" 0
has "y lo dice" "$out" "base: origin/main ("
has "con el commit de la rama" "$out" "commits: 1"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; exit 1; fi
