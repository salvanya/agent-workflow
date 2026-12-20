#!/usr/bin/env bash
# Prueba de comportamiento de spike.sh, el script con el que run-spike abre un spike en una carpeta
# aparte (un worktree con su rama exp/), lo cierra cuando todo quedó commiteado y lista los que hay.
# Uso (en Windows, desde Git Bash): bash tests/spike.test.sh

set -u
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/skills/run-spike/spike.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com

ok() { echo "ok    $1"; }
bad() { echo "FALLA $1"; fails=$((fails + 1)); }
has() { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1: falta '$3' en: $2" ;; esac; }
hasnt() { case "$2" in *"$3"*) bad "$1: sobra '$3' en: $2" ;; *) ok "$1" ;; esac; }
is() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1: se esperaba '$3' y salió '$2'"; fi; }
matches() { if printf '%s\n' "$2" | grep -Eq "$3"; then ok "$1"; else bad "$1: nada coincide con '$3' en: $2"; fi; }
run() {  # run <carpeta> [argumentos...]
  local dir=$1; shift
  out=$(cd "$dir" && bash "$SCRIPT" "$@" 2>&1)
  code=$?
}
exits() { if [ "$code" -eq "$2" ]; then ok "$1"; else bad "$1: salió con $code y se esperaba $2: $out"; fi; }
g() { git -C "$1" "${@:2}"; }
commit() {  # commit <repo> <archivo> <texto>
  mkdir -p "$(dirname "$1/$2")"
  echo "$3" >> "$1/$2"
  g "$1" add -A 2>/dev/null
  g "$1" commit -q -m "$3"
}
new() {  # new <nombre>: un repo con un commit en main y una rama de trabajo con otro.
  local r="$TMP/$1"
  git init -q -b main "$r"
  git -C "$r" config core.autocrlf false
  commit "$r" README.md "inicial"
  g "$r" switch -q -c feat/turnos
  commit "$r" src/turnos.js "primer cambio"
}
where() { git -C "$1" rev-parse --show-toplevel; }
short() { git -C "$1" rev-parse --short "${2:-HEAD}"; }
# spike_ok <repo> <nombre>: deja en la carpeta del spike un SPIKE.md commiteado solo y después código.
spike_ok() {
  local w="$1/.worktrees/exp-$2"
  commit "$w" SPIKE.md "pregunta y criterio"
  commit "$w" medir.js "código del spike"
}

# --- Uso ---
new uso
run "$TMP/uso"
exits "sin argumentos termina con 5" 5
has "y muestra cómo se usa" "$out" "Uso:"
run "$TMP/uso" otra
exits "con un comando que no existe termina con 5" 5
run "$TMP/uso" empezar
exits "empezar sin nombre termina con 5" 5
run "$TMP/uso" cerrar
exits "cerrar sin nombre termina con 5" 5
for malo in "Con-Mayus" "a/b" "-x" "con espacio" "ñandú" "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"; do
  run "$TMP/uso" empezar "$malo"
  exits "empezar con el nombre '$malo' termina con 5" 5
done
is "y ninguno de esos intentos crea una rama" "$(g "$TMP/uso" branch --list 'exp/*')" ""

# --- Fuera de git y sin commits ---
mkdir "$TMP/suelta"
run "$TMP/suelta" empezar indice
exits "fuera de un repo git termina con 1" 1
git init -q -b main "$TMP/vacio"
run "$TMP/vacio" empezar indice
exits "en un repo sin commits termina con 1" 1
has "y dice por qué" "$out" "commit"

# --- Empezar, en un repo que no ignora .worktrees ---
R="$TMP/repo ñ con espacios"
new "repo ñ con espacios"
antes=$(short "$R")
run "$R" empezar indice
exits "empezar termina con 0" 0
W="$(where "$R")/.worktrees/exp-indice"
has "dice la carpeta" "$out" "carpeta: $W"
has "dice la rama" "$out" "rama: exp/indice"
has "dice de dónde sale" "$out" "desde: feat/turnos $antes"
matches "dice la fecha" "$out" '^fecha: [0-9]{4}-[0-9]{2}-[0-9]{2}$'
has "dice que hizo que git ignore la carpeta" "$out" "ignorado: sí (agregado a .git/info/exclude)"
has "dice que no hay nada sin commitear" "$out" "no viaja: no hay"
has "dice que no hay otros spikes" "$out" "otras: no hay"
if [ -d "$W" ]; then ok "la carpeta existe"; else bad "la carpeta no existe: $W"; fi
is "y está en la rama del spike" "$(g "$W" rev-parse --abbrev-ref HEAD)" "exp/indice"
is "que sale del commit de la rama de trabajo" "$(short "$W")" "$antes"
is "la rama de trabajo sigue siendo la actual" "$(g "$R" rev-parse --abbrev-ref HEAD)" "feat/turnos"
is "y no se movió" "$(short "$R")" "$antes"
is "git no lista la carpeta del spike" "$(g "$R" status --porcelain)" ""
is "la regla quedó una sola vez" "$(grep -c '^/\.worktrees/$' "$R/.git/info/exclude")" "1"

run "$R" empezar indice
exits "empezar otra vez con el mismo nombre termina con 2" 2
has "y dice que ya existe" "$out" "exp/indice"
run "$R" empezar cache
exits "empezar otro spike termina con 0" 0
has "y nombra el que ya había" "$out" "otras: exp/indice"
has "esta vez no toca la lista de ignorados" "$out" "ignorado: sí"
hasnt "ni dice que la agregó" "$out" "agregado"
is "la regla sigue una sola vez" "$(grep -c '^/\.worktrees/$' "$R/.git/info/exclude")" "1"

# --- Con .worktrees/ ya en .gitignore ---
new ignora
echo ".worktrees/" > "$TMP/ignora/.gitignore"
g "$TMP/ignora" add .gitignore; g "$TMP/ignora" commit -q -m "ignora worktrees"
run "$TMP/ignora" empezar a
exits "con .worktrees/ en .gitignore termina con 0" 0
hasnt "y no agrega nada a la lista local" "$out" "agregado"
is "la lista local no tiene la regla" "$(grep -c '^/\.worktrees/$' "$TMP/ignora/.git/info/exclude")" "0"

# --- Con cambios sin commitear en la rama de trabajo ---
new sucio
echo "a medias" >> "$TMP/sucio/src/turnos.js"
echo "nuevo" > "$TMP/sucio/src/nuevo.js"
run "$TMP/sucio" empezar indice
exits "con cambios sin commitear termina con 0" 0
has "dice cuántos archivos no viajan" "$out" "no viaja: 2 archivos sin commitear"
has "lista el modificado" "$out" " M src/turnos.js"
has "y el que git no sigue" "$out" "?? src/nuevo.js"
WS="$TMP/sucio/.worktrees/exp-indice"
if [ -e "$WS/src/nuevo.js" ]; then bad "el archivo sin seguir viajó al spike"; else ok "el archivo sin seguir no viajó"; fi
hasnt "el cambio a medias tampoco" "$(cat "$WS/src/turnos.js")" "a medias"
has "y sigue en la rama de trabajo" "$(cat "$TMP/sucio/src/turnos.js")" "a medias"

# --- Desde un HEAD suelto y desde una subcarpeta ---
new suelto
g "$TMP/suelto" switch -q --detach
run "$TMP/suelto/src" empezar indice
exits "desde un HEAD suelto y una subcarpeta termina con 0" 0
has "dice que el HEAD está suelto" "$out" "desde: HEAD suelto $(short "$TMP/suelto")"
has "y la carpeta va en la raíz del repo" "$out" "carpeta: $(where "$TMP/suelto")/.worktrees/exp-indice"

# --- Desde otro worktree: la carpeta va en el clon principal ---
new principal
g "$TMP/principal" worktree add -q -b feat/otra "$TMP/principal/.worktrees/otra" HEAD
run "$TMP/principal/.worktrees/otra" empezar indice
exits "desde otro worktree termina con 0" 0
has "la carpeta va en el clon principal" "$out" "carpeta: $(where "$TMP/principal")/.worktrees/exp-indice"
has "y sale de la rama de ese worktree" "$out" "desde: feat/otra"

# --- Una carpeta que ya existe sin su rama ---
new ocupada
mkdir -p "$TMP/ocupada/.worktrees/exp-indice"
run "$TMP/ocupada" empezar indice
exits "si la carpeta ya existe termina con 2" 2
is "y no crea la rama" "$(g "$TMP/ocupada" branch --list 'exp/indice')" ""

# --- Cerrar ---
run "$R" cerrar nada
exits "cerrar un spike que no existe termina con 2" 2

echo "a medias" > "$W/medir.js"
run "$R" cerrar indice
exits "cerrar con archivos sin commitear en el spike termina con 4" 4
has "y los lista" "$out" "?? medir.js"
if [ -d "$W" ]; then ok "la carpeta sigue ahí"; else bad "se borró la carpeta con cosas sin commitear"; fi

g "$W" add -A; g "$W" commit -q -m "código sin la pregunta"
run "$R" cerrar indice
exits "cerrar sin SPIKE.md en la rama termina con 3" 3
has "y nombra el archivo que falta" "$out" "SPIKE.md"
if [ -d "$W" ]; then ok "la carpeta sigue ahí"; else bad "se borró la carpeta de un spike sin SPIKE.md"; fi

run "$W" cerrar indice
exits "cerrar desde adentro de la carpeta del spike termina con 6" 6
has "y dice desde dónde correrlo" "$out" "$(where "$R")"

commit "$W" SPIKE.md "pregunta, criterio y resultado"
echo "a medias" >> "$R/src/turnos.js"
run "$R" cerrar indice
exits "cerrar con todo commiteado termina con 0" 0
has "dice la rama" "$out" "rama: exp/indice"
has "dice el commit" "$out" "commit: $(short "$R" exp/indice)"
has "dice el puntero para anotar" "$out" "puntero: exp/indice @ $(short "$R" exp/indice)"
has "dice que el código vino antes que el criterio" "$out" "criterio antes del código: no"
has "dice que no está publicada" "$out" "publicada: no"
has "dice que borró la carpeta" "$out" "carpeta: borrada"
matches "dice la fecha" "$out" '^fecha: [0-9]{4}-[0-9]{2}-[0-9]{2}$'
if [ -d "$W" ]; then bad "la carpeta sigue ahí después de cerrar"; else ok "la carpeta ya no está"; fi
hasnt "git ya no lista ese worktree" "$(g "$R" worktree list)" "exp-indice"
is "la rama del spike sigue existiendo" "$(g "$R" branch --list 'exp/indice' | tr -d ' ')" "exp/indice"
is "la rama de trabajo sigue siendo la actual" "$(g "$R" rev-parse --abbrev-ref HEAD)" "feat/turnos"
is "y no se movió" "$(short "$R")" "$antes"
has "y conserva lo que tenía a medias" "$(cat "$R/src/turnos.js")" "a medias"

run "$R" cerrar indice
exits "cerrar otra vez, ya sin carpeta, termina con 0" 0
has "y dice que no había carpeta" "$out" "carpeta: no había"

# --- El criterio escrito antes del código ---
spike_ok "$R" cache
run "$R" cerrar cache
exits "cerrar un spike bien armado termina con 0" 0
has "dice que el criterio se escribió antes del código" "$out" "criterio antes del código: sí"

new juntos
run "$TMP/juntos" empezar a
echo "x" > "$TMP/juntos/.worktrees/exp-a/medir.js"
commit "$TMP/juntos/.worktrees/exp-a" SPIKE.md "pregunta y código juntos"
run "$TMP/juntos" cerrar a
has "si el primer commit trae código, dice que no" "$out" "criterio antes del código: no"

new sindato
run "$TMP/sindato" empezar a
spike_ok "$TMP/sindato" a
g "$TMP/sindato" config --unset 'branch.exp/a.spikedesde'
run "$TMP/sindato" cerrar a
exits "sin el dato de dónde salió termina con 0" 0
has "y dice que no se sabe" "$out" "criterio antes del código: no se sabe"

# --- Con archivos ignorados en la carpeta del spike (dependencias instaladas) ---
new deps
echo "node_modules/" > "$TMP/deps/.gitignore"
g "$TMP/deps" add .gitignore; g "$TMP/deps" commit -q -m "ignora dependencias"
run "$TMP/deps" empezar a
spike_ok "$TMP/deps" a
mkdir -p "$TMP/deps/.worktrees/exp-a/node_modules/x"; echo "y" > "$TMP/deps/.worktrees/exp-a/node_modules/x/index.js"
run "$TMP/deps" cerrar a
exits "con dependencias instaladas en la carpeta termina con 0" 0
if [ -d "$TMP/deps/.worktrees/exp-a" ]; then bad "la carpeta con dependencias sigue ahí"; else ok "la carpeta con dependencias se borró"; fi

# --- Publicada ---
new remoto
git init -q --bare -b main "$TMP/remoto.git"
g "$TMP/remoto" remote add origin "$TMP/remoto.git"
run "$TMP/remoto" empezar a
spike_ok "$TMP/remoto" a
g "$TMP/remoto" push -q origin exp/a 2>/dev/null
commit "$TMP/remoto/.worktrees/exp-a" SPIKE.md "resultado"
run "$TMP/remoto" cerrar a
has "si el remoto tiene una versión vieja, lo dice" "$out" "publicada: desactualizada (origin/exp/a)"
g "$TMP/remoto" push -q origin exp/a 2>/dev/null
run "$TMP/remoto" cerrar a
has "si el remoto está al día, lo dice" "$out" "publicada: sí (origin/exp/a)"

# --- Guardar: el commit lo hace el script, adentro de la carpeta del spike ---
new guarda
G="$TMP/guarda"
g "$G" switch -q main
run "$G" guardar a
exits "guardar sin mensaje termina con 5" 5
run "$G" guardar a ""
exits "guardar con un mensaje vacío termina con 5" 5
run "$G" guardar a "chore: Abre el spike"
exits "guardar en un spike que no existe termina con 2" 2
run "$G" empezar a
main_antes=$(short "$G" main)
echo "# Spike: pregunta" > "$G/.worktrees/exp-a/SPIKE.md"
run "$G" guardar a "chore: Abre el spike a"
exits "guardar termina con 0" 0
has "dice el commit y su mensaje" "$out" "commit: $(short "$G" exp/a) chore: Abre el spike a"
has "dice cuántos archivos entraron" "$out" "archivos: 1"
is "el commit quedó en la rama del spike" "$(g "$G" log -1 --format=%s exp/a)" "chore: Abre el spike a"
is "la carpeta del spike quedó limpia" "$(g "$G/.worktrees/exp-a" status --porcelain)" ""
is "main no se movió" "$(short "$G" main)" "$main_antes"
is "y sigue siendo la rama del proyecto" "$(g "$G" rev-parse --abbrev-ref HEAD)" "main"
run "$G" guardar a "chore: Nada"
exits "guardar sin cambios termina con 0" 0
has "y dice que no había nada" "$out" "commit: nada para guardar"
is "sin crear un commit vacío" "$(g "$G" log -1 --format=%s exp/a)" "chore: Abre el spike a"
echo "x" > "$G/.worktrees/exp-a/medir.js"; mkdir -p "$G/.worktrees/exp-a/datos"; echo "y" > "$G/.worktrees/exp-a/datos/turnos.json"
run "$G" guardar a "chore: Mide con 50.000 turnos"
has "guarda también los archivos nuevos" "$out" "archivos: 2"
run "$G" cerrar a
has "y así el criterio queda antes que el código" "$out" "criterio antes del código: sí"
run "$G" guardar a "chore: Tarde"
exits "guardar en un spike ya cerrado termina con 2" 2
has "y dice que está cerrado" "$out" "cerrado"

new gancho
run "$TMP/gancho" empezar a
mkdir -p "$TMP/gancho/.git/hooks"
printf '#!/bin/sh\necho "el hook del proyecto dice que no"\nexit 1\n' > "$TMP/gancho/.git/hooks/pre-commit"
chmod +x "$TMP/gancho/.git/hooks/pre-commit"
echo "# Spike" > "$TMP/gancho/.worktrees/exp-a/SPIKE.md"
run "$TMP/gancho" guardar a "chore: Abre el spike a"
exits "si un hook del proyecto rechaza el commit termina con 9" 9
has "y muestra lo que dijo el hook" "$out" "el hook del proyecto dice que no"
is "sin commit nuevo en la rama" "$(short "$TMP/gancho" exp/a)" "$(short "$TMP/gancho")"

new cambiada
run "$TMP/cambiada" empezar a
g "$TMP/cambiada/.worktrees/exp-a" switch -q -c feat/otra-cosa
echo "x" > "$TMP/cambiada/.worktrees/exp-a/medir.js"
run "$TMP/cambiada" guardar a "chore: Mide"
exits "si la carpeta ya no está en la rama del spike termina con 8" 8
is "y no commitea en la otra rama" "$(g "$TMP/cambiada/.worktrees/exp-a" status --porcelain)" "?? medir.js"

# --- Lista ---
new lista
run "$TMP/lista" lista
exits "lista termina con 0" 0
is "sin spikes dice que no hay" "$out" "no hay"
run "$TMP/lista" empezar abierto
run "$TMP/lista" empezar cerrado
spike_ok "$TMP/lista" cerrado
run "$TMP/lista" cerrar cerrado
mkdir -p "$TMP/lista/docs"
echo "| ¿Hace falta un índice? Ver exp/cerrado @ abc1234 | 2026-12-20 | 3 ms | Ana |" > "$TMP/lista/docs/estado.md"
run "$TMP/lista" lista
exits "lista con spikes termina con 0" 0
matches "el abierto dice su carpeta y que no tiene resultado" "$out" '^exp/abierto +[0-9]{4}-[0-9]{2}-[0-9]{2} +abierto en .*exp-abierto +resultado: sin registrar$'
matches "el cerrado dice que su resultado está registrado" "$out" '^exp/cerrado +[0-9]{4}-[0-9]{2}-[0-9]{2} +cerrado +resultado: registrado$'
is "y no lista otras ramas" "$(printf '%s\n' "$out" | grep -c .)" "2"

# --- El script no deja finales de línea de Windows ---
is "el script no tiene retornos de carro" "$(tr -cd '\r' < "$SCRIPT" 2>/dev/null | wc -c | tr -d ' ')" "0"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; fi
[ "$fails" -eq 0 ]
