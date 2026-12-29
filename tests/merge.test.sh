#!/usr/bin/env bash
# Prueba de comportamiento de merge.sh, el script con el que merge-branch comprueba si una
# rama se puede integrar a la rama base (revisión aprobada, base adentro de la rama, nada sin
# commitear) y la integra: publica, avanza la rama base y borra la rama.
# Uso (en Windows, desde Git Bash): bash tests/merge.test.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/skills/merge-branch/merge.sh"
REVISION="$ROOT/skills/review-branch/revision.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0
# El script commitea en el modo squash: la identidad va por el entorno, no por -c.
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com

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
exits() { if [ "$code" -eq "$2" ]; then ok "$1"; else bad "$1: salió con $code y se esperaba $2: $out"; fi; }
g() { git -C "$1" "${@:2}"; }
sha() { git -C "$1" rev-parse "${2:-HEAD}"; }
now() { git -C "$1" branch --show-current; }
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
# feature <repo> <rama>: una rama nueva con dos commits.
feature() {
  g "$1" switch -q -c "$2"
  commit "$1" src/turnos.js "primer cambio"
  commit "$1" tests/turnos.test.js "segundo cambio"
}
# remote <repo>: un origin vacío al lado del repo, con la rama principal publicada.
remote() {
  git init -q --bare -b main "$1.git"
  g "$1" remote add origin "$1.git"
  g "$1" push -q -u origin main
}
# verdict <repo> <veredicto>: anota el veredicto del commit actual como lo hace revision.sh.
verdict() {
  local d
  d="$(cd "$1" && cd "$(git rev-parse --git-common-dir)" && pwd)/agent-workflow"
  mkdir -p "$d"
  echo "$(sha "$1") $2 $(now "$1") 2026-12-20" >> "$d/revisiones"
}
approve() { verdict "$1" aprobada; }

# --- Fuera de un repo y uso ---
mkdir -p "$TMP/suelto"
run "$TMP/suelto" estado
exits "fuera de un repo git termina con 1" 1
new uso
run "$TMP/uso"
exits "sin argumentos termina con 5" 5
has "sin argumentos muestra cómo se usa" "$out" "integrar"
run "$TMP/uso" otracosa
exits "un comando que no existe termina con 5" 5
run "$TMP/uso" integrar
exits "integrar sin el commit termina con 5" 5
run "$TMP/uso" integrar noexiste
exits "integrar con un commit que no existe termina con 5" 5

# --- Nada que integrar ---
run "$TMP/uso" estado
exits "en la rama base termina con 2" 2
g "$TMP/uso" switch -q -c feat/vacia
run "$TMP/uso" estado
exits "una rama sin commits propios termina con 2" 2
g "$TMP/uso" checkout -q --detach
run "$TMP/uso" estado
exits "con HEAD suelto termina con 2" 2

# --- estado: rama aprobada, al día, sin remoto ---
R="$TMP/repo ñ con espacios"
new "repo ñ con espacios"
feature "$R" feat/turnos
approve "$R"
run "$R" estado
exits "una rama aprobada y al día termina con 0" 0
has "dice la rama" "$out" "rama: feat/turnos"
has "dice la base y de dónde la sacó" "$out" "base: main (MAIN= de .claude/hooks/guard-git.sh)"
has "dice que no hay remoto" "$out" "remoto: no hay remoto"
has "dice el commit que se integraría" "$out" "hasta: $(sha "$R")"
has "dice que la revisión aprobó este commit" "$out" "revisión: aprobada ($(git -C "$R" rev-parse --short HEAD))"
has "dice que la base está adentro" "$out" "falta de la base: 0"
has "cuenta los commits" "$out" "commits: 2"
has "lista los commits" "$out" "primer cambio"
has "cuenta los archivos" "$out" "archivos: 2"
has "lista los archivos" "$out" "src/turnos.js"
has "dice que no hay docs/estado.md" "$out" "estado.md: no existe"
has "dice que está lista" "$out" "listo: sí"
has "dice que lo que se revisó es lo que se integra" "$out" "cambió desde la revisión: nada"

# --- Cambios sin commitear ---
echo "cambio suelto" >> "$R/src/turnos.js"
run "$R" estado
exits "con cambios sin commitear en archivos seguidos termina con 4" 4
has "los cuenta" "$out" "sin commitear: 1"
has "dice que no está lista" "$out" "listo: no"
g "$R" checkout -q -- src/turnos.js
echo "nota" > "$R/notas.txt"
run "$R" estado
exits "un archivo nuevo sin seguir no impide integrar" 0
rm "$R/notas.txt"

# --- Rama base ---
new sinbase
B="$TMP/sinbase"
rm -rf "$B/.claude"
commit "$B" otro.txt "sin hook"
g "$B" branch master
feature "$B" feat/x
approve "$B"
run "$B" estado
exits "con main y master, y sin hook que diga cuál, termina con 3" 3
run "$B" estado --base noexiste
exits "una base que no existe termina con 3" 3
run "$B" estado --base main
exits "--base resuelve la base" 0
has "dice que la base vino de --base" "$out" "base: main (--base)"
run "$B" integrar --base main "$(sha "$B")"
exits "integrar acepta --base" 0
is "y avanza esa base" "$(sha "$B" main)" "$(sha "$B")"

# --- El veredicto de la revisión ---
new rev
V="$TMP/rev"
feature "$V" feat/a
run "$V" estado
exits "sin revisión termina con 6" 6
has "dice que no tiene revisión" "$out" "revisión: sin revisión"
hasnt "y no compara con una que no existe" "$out" "cambió desde la revisión"
has "y que no está lista" "$out" "listo: no"
verdict "$V" rechazada
run "$V" estado
exits "una rama rechazada termina con 7" 7
has "dice que se rechazó" "$out" "revisión: rechazada"
commit "$V" src/turnos.js "arreglo"
run "$V" estado
exits "si la rama cambió después del rechazo termina con 6" 6
has "dice que cambió después de la revisión" "$out" "cambió después de la revisión (rechazada"
approve "$V"
run "$V" estado
exits "aprobada después del arreglo termina con 0" 0
g "$V" switch -q -c feat/b
run "$V" estado
exits "la aprobación de otra rama en el mismo commit no cuenta" 6
g "$V" switch -q feat/a
commit "$V" docs/estado.md "actualiza el estado"
run "$V" estado
exits "un commit que solo toca docs/estado.md no invalida la aprobación" 0
has "dice qué cambió desde la revisión" "$out" "el cambio de la rama es el mismo"
has "y que el código es el que se revisó" "$out" "cambió desde la revisión: solo docs/estado.md"
g "$V" switch -q main; commit "$V" src/base.js "avanza la base"; g "$V" switch -q feat/a; g "$V" merge -q --no-edit main
run "$V" estado
exits "traer la base no invalida la aprobación" 0
has "pero ya no es el código que se revisó" "$out" "cambió desde la revisión: entró la base (archivos: 1)"
commit "$V" src/turnos.js "otro cambio"
run "$V" estado
exits "un cambio de código después de la aprobación termina con 6" 6
has "dice que cambió después de aprobar" "$out" "cambió después de la revisión (aprobada"

new bin
N="$TMP/bin"
feature "$N" feat/a
printf '\000\001\002' > "$N/dato.bin"
g "$N" add -A 2>/dev/null; g "$N" commit -q -m "binario"
approve "$N"
printf '\000\001\003' > "$N/dato.bin"
g "$N" add -A 2>/dev/null; g "$N" commit -q -m "binario distinto"
run "$N" estado
exits "un archivo binario que cambia después de la aprobación termina con 6" 6

new espacios
Y="$TMP/espacios"
feature "$Y" feat/a
printf 'if x:\n    a()\nb()\n' > "$Y/src/f.py"
g "$Y" add -A 2>/dev/null; g "$Y" commit -q -m "python"
approve "$Y"
printf 'if x:\n    a()\n    b()\n' > "$Y/src/f.py"
g "$Y" add -A 2>/dev/null; g "$Y" commit -q -m "solo cambia la sangría"
run "$Y" estado
exits "un cambio que solo toca espacios después de la aprobación termina con 6" 6
g "$Y" reset -q --hard HEAD~1
g "$Y" commit -q --amend -m "python, con otro mensaje"
run "$Y" estado
exits "reescribir el mensaje de un commit no invalida la aprobación" 0

# --- La rama base avanzó ---
new trae
T="$TMP/trae"
feature "$T" feat/a
approve "$T"
g "$T" switch -q main
commit "$T" otro.txt "cambio en main"
g "$T" switch -q feat/a
run "$T" estado
exits "si a la rama le faltan commits de la base termina con 9" 9
has "dice cuántos y de dónde" "$out" "falta de la base: 1 commits de main"
has "y que no está lista" "$out" "listo: no"
g "$T" merge -q --no-edit main
run "$T" estado
exits "traer la base sin conflictos no invalida la aprobación" 0
has "dice que solo entró la base" "$out" "el cambio de la rama es el mismo"

new lejos
F="$TMP/lejos"
seq 1 30 > "$F/lista.txt"
g "$F" add -A 2>/dev/null; g "$F" commit -q -m "lista"
g "$F" switch -q -c feat/a
sed -i 's/^28$/veintiocho/' "$F/lista.txt"
g "$F" add -A 2>/dev/null; g "$F" commit -q -m "cambia la línea 28"
approve "$F"
g "$F" switch -q main
sed -i '1i cero\nmenos uno' "$F/lista.txt"
g "$F" add -A 2>/dev/null; g "$F" commit -q -m "suma dos líneas arriba, en main"
g "$F" switch -q feat/a
g "$F" merge -q --no-edit main >/dev/null 2>&1
run "$F" estado
exits "que la base cambie lejos en el mismo archivo no invalida la aprobación" 0

new choque
C="$TMP/choque"
feature "$C" feat/a
approve "$C"
g "$C" switch -q main
commit "$C" src/turnos.js "lo mismo, en main"
g "$C" switch -q feat/a
g "$C" merge -q --no-edit main >/dev/null 2>&1
printf 'lo mismo, en main\nprimer cambio, adaptado\n' > "$C/src/turnos.js"
g "$C" add -A 2>/dev/null; g "$C" commit -q --no-edit
run "$C" estado
exits "resolver un conflicto cambia el aporte de la rama: termina con 6" 6

new rech
J="$TMP/rech"
feature "$J" feat/a
verdict "$J" rechazada
g "$J" switch -q main
commit "$J" otro.txt "cambio en main"
g "$J" switch -q feat/a
run "$J" estado
exits "rechazada y con la base atrasada termina con 7, no con 9" 7
g "$J" merge -q --no-edit main
run "$J" estado
exits "traer la base no borra un rechazo" 7

new sinrev
S="$TMP/sinrev"
feature "$S" feat/a
g "$S" switch -q main
commit "$S" otro.txt "cambio en main"
g "$S" switch -q feat/a
run "$S" estado
exits "sin revisión y con la base atrasada termina con 9: primero se trae la base" 9

# --- Con remoto ---
new rem
M="$TMP/rem"
remote "$M"
feature "$M" feat/a
approve "$M"
run "$M" estado
exits "con remoto y al día termina con 0" 0
has "dice el remoto" "$out" "remoto: origin/main"
git clone -q "$M.git" "$TMP/otra-persona"
commit "$TMP/otra-persona" ajeno.txt "cambio de otra persona"
g "$TMP/otra-persona" push -q origin main
run "$M" estado
exits "si alguien publicó en la base termina con 9" 9
has "dice que faltan commits del remoto" "$out" "falta de la base: 1 commits de origin/main"
g "$M" merge -q --no-edit origin/main
run "$M" estado
exits "con la base del remoto adentro termina con 0" 0

new caido
K="$TMP/caido"
feature "$K" feat/a
approve "$K"
g "$K" remote add origin "$TMP/no-existe.git"
run "$K" estado
exits "si no se puede consultar el remoto termina con 10" 10
has "dice que no se pudo consultar" "$out" "no se pudo consultar origin"
has "y que no está lista" "$out" "listo: no"

new estreno
E="$TMP/estreno"
git init -q --bare -b main "$E.git"
g "$E" remote add origin "$E.git"
feature "$E" feat/a
approve "$E"
run "$E" estado
exits "un remoto que todavía no tiene la base no impide integrar" 0
has "dice que integrar la crea" "$out" "origin todavía no tiene main"

# --- Un clon de una sola rama: no hay main local ---
new fuente
N="$TMP/fuente"
remote "$N"
feature "$N" feat/a
g "$N" push -q origin feat/a
git clone -q -b feat/a "$N.git" "$TMP/clon" 2>/dev/null
L="$TMP/clon"
approve "$L"
run "$L" estado
exits "sin main local, usa la de origin" 0
has "y la nombra sin el remoto" "$out" "base: main (MAIN="
run "$L" estado --base origin/main
exits "acepta --base origin/main, la que nombra revision.sh" 0
tip=$(sha "$L")
run "$L" integrar "$tip"
exits "y se integra igual" 0
is "publica la base" "$(git -C "$N.git" rev-parse main)" "$tip"
is "y deja la base local en ese commit" "$(sha "$L" main)" "$tip"

# --- docs/estado.md y las marcas (inferido) ---
new docs
D="$TMP/docs"
mkdir -p "$D/docs"
printf '# Estado\n\n## Pasos\n\n| Paso | Estado | Rama o commit |\n|---|---|---|\n| 1. Base | hecho | `a1b2c3d` |\n| 2. Cancelar | en curso | `feat/cancelar` |\n' > "$D/docs/estado.md"
printf 'Dato viejo (inferido).\n' > "$D/docs/notas.md"
g "$D" add -A 2>/dev/null; g "$D" commit -q -m "docs"
feature "$D" feat/cancelar
approve "$D"
run "$D" estado
has "dice que la rama no tocó docs/estado.md" "$out" "estado.md: sin cambios en esta rama"
has "muestra la fila del paso" "$out" "paso: | 2. Cancelar"
has "no cuenta las marcas que ya estaban" "$out" "inferido: 0"
sed -i 's/| 2. Cancelar | en curso |/| 2. Cancelar | hecho |/' "$D/docs/estado.md"
echo "El límite es 30 (inferido)." >> "$D/docs/especificacion.md"
g "$D" add -A 2>/dev/null; g "$D" commit -q -m "docs: actualiza el estado"
run "$D" estado
has "dice que la rama tocó docs/estado.md" "$out" "estado.md: cambió en esta rama"
has "cuenta las marcas (inferido) que sumó la rama" "$out" "inferido: 1"
has "y dice dónde están" "$out" "docs/especificacion.md: El límite es 30 (inferido)."
hasnt "sin las que ya estaban en la base" "$out" "Dato viejo"

# --- integrar: sin remoto ---
new int
I="$TMP/int"
feature "$I" feat/a
approve "$I"
tip=$(sha "$I")
old=$(sha "$I" main)
run "$I" integrar "$(sha "$I" HEAD~1)"
exits "integrar con otro commit que el actual termina con 8" 8
is "y no mueve la base" "$(sha "$I" main)" "$old"
run "$I" integrar "$tip"
exits "integrar una rama lista termina con 0" 0
is "la base queda en el commit de la rama" "$(sha "$I" main)" "$tip"
is "queda parado en la base" "$(now "$I")" "main"
is "borra la rama" "$(g "$I" branch --list feat/a)" ""
has "dice qué integró" "$out" "integrada: feat/a en main"
has "dice que no se publicó" "$out" "publicada: no, no hay remoto"
has "dice que borró la rama" "$out" "rama local: borrada"

new int2
I2="$TMP/int2"
feature "$I2" feat/a
old=$(sha "$I2" main)
run "$I2" integrar "$(sha "$I2")"
exits "integrar sin revisión aprobada termina con 6" 6
is "y no mueve la base" "$(sha "$I2" main)" "$old"
is "y sigue en la rama" "$(now "$I2")" "feat/a"

# --- integrar: con remoto ---
new pub
P="$TMP/pub"
remote "$P"
feature "$P" feat/a
g "$P" push -q -u origin feat/a
commit "$P" docs/estado.md "actualiza el estado, sin publicar en la rama remota"
approve "$P"
tip=$(sha "$P")
run "$P" integrar "$tip"
exits "integrar con remoto termina con 0" 0
is "publica la base" "$(git -C "$P.git" rev-parse main)" "$tip"
is "avanza la base local" "$(sha "$P" main)" "$tip"
has "dice dónde publicó" "$out" "publicada: origin/main"
is "borra la rama local aunque su rama remota haya quedado atrás" "$(g "$P" branch --list feat/a)" ""
has "avisa que la rama remota sigue" "$out" "rama remota: origin/feat/a sigue"
has "y cómo se borra" "$out" "git push origin --delete feat/a"

new rechazo
X="$TMP/rechazo"
remote "$X"
feature "$X" feat/a
approve "$X"
printf '#!/bin/sh\necho "no se aceptan pushes" >&2\nexit 1\n' > "$X.git/hooks/pre-receive"
chmod +x "$X.git/hooks/pre-receive"
old=$(sha "$X" main)
run "$X" integrar "$(sha "$X")"
exits "si el remoto rechaza el push termina con 13" 13
is "y no mueve la base local" "$(sha "$X" main)" "$old"
is "ni la del remoto" "$(git -C "$X.git" rev-parse main)" "$old"
is "y sigue en la rama" "$(now "$X")" "feat/a"
has "dice que no cambió nada" "$out" "no se cambió nada"

# --- integrar con squash ---
new sq
Q="$TMP/sq"
remote "$Q"
feature "$Q" feat/a
approve "$Q"
tip=$(sha "$Q")
old=$(sha "$Q" main)
run "$Q" integrar --squash "feat: Agrega turnos" "$tip"
exits "integrar con squash termina con 0" 0
is "la base suma un solo commit" "$(g "$Q" rev-list --count "$old..main")" "1"
is "con el mensaje que se pasó" "$(g "$Q" log -1 --format=%s main)" "feat: Agrega turnos"
is "con el contenido exacto de la rama" "$(sha "$Q" 'main^{tree}')" "$(sha "$Q" "$tip^{tree}")"
is "arriba de la base anterior" "$(sha "$Q" main~1)" "$old"
is "y lo publica" "$(git -C "$Q.git" rev-parse main)" "$(sha "$Q" main)"
is "queda parado en la base" "$(now "$Q")" "main"
has "avisa que la rama no se borró" "$out" "rama local: sigue"
is "y la rama sigue" "$(g "$Q" branch --list feat/a | tr -d ' ')" "feat/a"

new sqhook
H="$TMP/sqhook"
feature "$H" feat/a
approve "$H"
printf '#!/bin/sh\necho "mensaje rechazado" >&2\nexit 1\n' > "$H/.git/hooks/commit-msg"
chmod +x "$H/.git/hooks/commit-msg"
old=$(sha "$H" main)
run "$H" integrar --squash "mal" "$(sha "$H")"
exits "si un hook de git rechaza el commit del squash termina con 12" 12
has "muestra lo que dijo el hook" "$out" "mensaje rechazado"
is "vuelve a la rama" "$(now "$H")" "feat/a"
is "no mueve la base" "$(sha "$H" main)" "$old"
is "y deja el árbol limpio" "$(g "$H" status --porcelain)" ""

new sqlocal
L="$TMP/sqlocal"
remote "$L"
commit "$L" suelto.txt "commit en main sin publicar"
feature "$L" feat/a
approve "$L"
old=$(sha "$L" main)
run "$L" integrar --squash "feat: Agrega turnos" "$(sha "$L")"
exits "squash con commits sin publicar en la base local termina con 11" 11
is "y no mueve la base" "$(sha "$L" main)" "$old"
is "y sigue en la rama" "$(now "$L")" "feat/a"

# --- integrar desde un worktree ---
new wt
W="$TMP/wt"
g "$W" worktree add -q "$TMP/wt-a" -b feat/a main 2>/dev/null
commit "$TMP/wt-a" src/a.js "en el worktree"
approve "$TMP/wt-a"
tip=$(sha "$TMP/wt-a")
run "$TMP/wt-a" integrar "$tip"
exits "integrar desde un worktree termina con 0" 0
is "avanza la base en el clon que la tiene abierta" "$(sha "$W" main)" "$tip"
if [ -f "$W/src/a.js" ]; then ok "y sus archivos quedan al día"; else bad "y sus archivos quedan al día"; fi
is "no borra la rama, que el worktree usa" "$(g "$W" branch --list feat/a | tr -d ' +*')" "feat/a"
has "avisa que la rama sigue por el worktree" "$out" "rama local: sigue: la usa el worktree"

# --- Con el remoto en GitHub: la base se integra por pull request ---
# github <repo>: un origin cuya dirección es de GitHub y que en realidad es una carpeta de al lado.
github() {
  remote "$1"
  g "$1" config remote.origin.url "${2:-https://github.com/acme/turnos.git}"
  g "$1" config "url.$1.git.insteadOf" "${2:-https://github.com/acme/turnos.git}"
}
new gh
G="$TMP/gh"
github "$G"
feature "$G" feat/a
run "$G" publicar "$(sha "$G")"
exits "publicar sin revisión aprobada termina con 6" 6
is "y no publica la rama" "$(git -C "$G.git" branch --list feat/a)" ""
approve "$G"
tip=$(sha "$G"); old=$(sha "$G" main)
run "$G" estado
exits "con el remoto en GitHub, una rama lista termina con 0" 0
has "dice que va por pull request" "$out" "camino: pull request"
run "$G" integrar "$tip"
exits "integrar con el remoto en GitHub termina con 15" 15
has "y dice cómo sigue" "$out" "pull request"
is "sin mover la base del remoto" "$(git -C "$G.git" rev-parse main)" "$old"
is "ni la local" "$(sha "$G" main)" "$old"
run "$G" publicar "$(sha "$G" HEAD~1)"
exits "publicar otro commit que el actual termina con 8" 8
run "$G" publicar "$tip"
exits "publicar una rama lista termina con 0" 0
is "publica la rama" "$(git -C "$G.git" rev-parse feat/a)" "$tip"
is "y no la base" "$(git -C "$G.git" rev-parse main)" "$old"
is "sigue en la rama" "$(now "$G")" "feat/a"
is "la rama sigue a su copia remota" "$(g "$G" rev-parse --abbrev-ref 'feat/a@{upstream}')" "origin/feat/a"
has "dice qué publicó" "$out" "publicada: origin/feat/a"
has "da la dirección para abrir el pull request" "$out" "https://github.com/acme/turnos/compare/main...feat/a?expand=1"
g "$G" commit -q --amend -m "reescrito"
approve "$G"
run "$G" publicar "$(sha "$G")"
exits "si la rama remota tiene otra historia, no la fuerza: termina con 13" 13
is "y la rama remota queda como estaba" "$(git -C "$G.git" rev-parse feat/a)" "$tip"

new ghssh
Z="$TMP/ghssh"
github "$Z" "git@github.com:acme/turnos.git"
feature "$Z" feat/a
approve "$Z"
run "$Z" publicar "$(sha "$Z")"
has "con la dirección SSH, la del pull request es la misma" "$out" "https://github.com/acme/turnos/compare/main...feat/a?expand=1"
run "$Z" estado --directo
has "--directo es para el equipo que mergea sin pull request" "$out" "camino: directo (--directo)"
run "$Z" publicar --directo "$(sha "$Z")"
exits "publicar con --directo termina con 5" 5
run "$Z" integrar --directo "$(sha "$Z")"
exits "integrar --directo con el remoto en GitHub termina con 0" 0
is "y avanza la base" "$(git -C "$Z.git" rev-parse main)" "$(sha "$Z" main)"

new sin-gh
A="$TMP/sin-gh"
remote "$A"
feature "$A" feat/a
approve "$A"
run "$A" estado
has "con un remoto que no es GitHub, el camino es directo" "$out" "camino: directo"
run "$A" publicar "$(sha "$A")"
exits "publicar con un remoto que no es GitHub termina con 15" 15

# --- Junto con revision.sh: el registro que escribe uno lo lee el otro ---
new junto
U="$TMP/junto"
feature "$U" feat/a
(cd "$U" && bash "$REVISION" registrar aprobada "$(git rev-parse HEAD)" >/dev/null)
run "$U" estado
exits "una aprobación registrada con revision.sh vale para merge.sh" 0
(cd "$U" && bash "$REVISION" registrar rechazada "$(git rev-parse HEAD)" >/dev/null)
run "$U" estado
exits "y un rechazo posterior también" 7

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; exit 1; fi
