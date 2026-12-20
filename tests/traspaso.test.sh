#!/usr/bin/env bash
# Prueba de comportamiento de traspaso.sh, el script con el que write-handoff averigua dónde va
# HANDOFF.md, se asegura de que git lo ignore y junta los datos del momento (fecha, rama, commit,
# cambios sin commitear, stashes).
# Uso (en Windows, desde Git Bash): bash tests/traspaso.test.sh

set -u
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/skills/write-handoff/traspaso.sh"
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
# where <repo>: la raíz como la escribe git, para comparar con la línea "archivo".
where() { git -C "$1" rev-parse --show-toplevel; }

# --- Uso ---
new uso
run "$TMP/uso" algo
exits "con un argumento termina con 5" 5
has "y muestra cómo se usa" "$out" "Uso:"

# --- En un repo que no ignora HANDOFF.md ---
R="$TMP/repo ñ con espacios"
new "repo ñ con espacios"
run "$R"
exits "en un repo git termina con 0" 0
has "dice dónde va el archivo" "$out" "archivo: $(where "$R")/HANDOFF.md"
has "dice que lo agregó a la lista local de ignorados" "$out" "ignorado: sí (agregado a .git/info/exclude)"
has "dice que no hay un traspaso anterior" "$out" "anterior: no hay"
matches "dice la fecha y la hora" "$out" '^fecha: [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}$'
has "dice la rama" "$out" "rama: feat/turnos"
has "dice el commit con su asunto" "$out" "commit: $(g "$R" rev-parse --short HEAD) primer cambio"
has "dice que no hay nada sin commitear" "$out" "sin commitear: 0"
has "dice que no hay stashes" "$out" "stash: 0"
matches "arma la línea del encabezado" "$out" "^encabezado: Escrito el [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2} en la rama \`feat/turnos\`, commit \`$(g "$R" rev-parse --short HEAD)\`\.$"
if [ -e "$R/HANDOFF.md" ]; then bad "no crea HANDOFF.md"; else ok "no crea HANDOFF.md"; fi
is "no deja nada para commitear" "$(g "$R" status --porcelain)" ""
echo "# Traspaso" > "$R/HANDOFF.md"
is "git ignora el archivo una vez escrito" "$(g "$R" status --porcelain)" ""
rm "$R/HANDOFF.md"
run "$R"
has "la segunda vez dice que git ya lo ignoraba" "$out" "ignorado: sí (git ya lo ignoraba)"
is "y no repite la línea en la lista local" "$(grep -c 'HANDOFF.md' "$R/.git/info/exclude")" "1"

# --- Desde una subcarpeta ---
run "$R/src"
has "desde una subcarpeta, el archivo va en la raíz" "$out" "archivo: $(where "$R")/HANDOFF.md"

# --- En un repo que ya lo ignora con .gitignore ---
new ignora
I="$TMP/ignora"
echo "HANDOFF.md" > "$I/.gitignore"
g "$I" add -A 2>/dev/null; g "$I" commit -q -m "ignora el traspaso"
run "$I"
has "con .gitignore dice que git ya lo ignoraba" "$out" "ignorado: sí (git ya lo ignoraba)"
is "y no toca la lista local" "$(grep -c 'HANDOFF.md' "$I/.git/info/exclude" 2>/dev/null)" "0"

# --- La lista local de ignorados no termina en salto de línea ---
new sinsalto
N="$TMP/sinsalto"
printf 'otra-regla' > "$N/.git/info/exclude"
run "$N"
is "la regla queda en su propia línea" "$(grep -cx '/HANDOFF.md' "$N/.git/info/exclude")" "1"
is "y no rompe la que estaba" "$(grep -cx 'otra-regla' "$N/.git/info/exclude")" "1"

# --- Un HANDOFF.md que git ya sigue ---
new seguido
S="$TMP/seguido"
commit "$S" HANDOFF.md "traspaso commiteado por error"
run "$S"
exits "si git ya sigue HANDOFF.md termina con 2" 2
has "y lo dice" "$out" "ignorado: no: git ya sigue este archivo"
is "y no toca la lista local" "$(grep -c 'HANDOFF.md' "$S/.git/info/exclude" 2>/dev/null)" "0"

# --- Un traspaso anterior ---
printf '# Traspaso: arreglar el plazo\n\nEscrito el 2026-12-19 18:05 en la rama `feat/turnos`, commit `abc1234`.\n\n## Objetivo\n' > "$R/HANDOFF.md"
run "$R"
has "muestra el encabezado del traspaso anterior" "$out" 'anterior: Escrito el 2026-12-19 18:05 en la rama `feat/turnos`, commit `abc1234`.'
echo "notas sueltas" > "$R/HANDOFF.md"
run "$R"
has "avisa si el archivo anterior no tiene encabezado" "$out" "anterior: hay un HANDOFF.md sin la línea 'Escrito el'"
rm "$R/HANDOFF.md"

# --- Cambios sin commitear y stashes ---
echo "a medias" >> "$R/src/turnos.js"
echo "nuevo" > "$R/src/nuevo.js"
run "$R"
has "cuenta lo que está sin commitear" "$out" "sin commitear: 2"
has "lista un archivo modificado" "$out" " M src/turnos.js"
has "y uno sin seguir" "$out" "?? src/nuevo.js"
g "$R" stash -q -u
run "$R"
has "cuenta los stashes" "$out" "stash: 1"
has "y los lista" "$out" "stash@{0}"
has "después del stash no queda nada sin commitear" "$out" "sin commitear: 0"

# --- HEAD suelto y repo sin commits ---
g "$R" checkout -q --detach
run "$R"
has "con HEAD suelto lo dice" "$out" "rama: HEAD suelto"
matches "y el encabezado no inventa una rama" "$out" "^encabezado: Escrito el .* con HEAD suelto, commit \`$(g "$R" rev-parse --short HEAD)\`\.$"
git init -q -b main "$TMP/vacio"
run "$TMP/vacio"
exits "en un repo sin commits termina con 0" 0
has "dice que no hay commits" "$out" "commit: sin commits"
matches "y el encabezado también" "$out" '^encabezado: Escrito el .* en la rama `main`, sin commits\.$'

# --- En un worktree ---
new wt
W="$TMP/wt"
g "$W" worktree add -q "$TMP/wt-a" -b feat/a main 2>/dev/null
run "$TMP/wt-a"
exits "en un worktree termina con 0" 0
has "el archivo va en la raíz del worktree" "$out" "archivo: $(where "$TMP/wt-a")/HANDOFF.md"
has "y la rama es la del worktree" "$out" "rama: feat/a"
echo "# Traspaso" > "$TMP/wt-a/HANDOFF.md"
is "git lo ignora también ahí" "$(g "$TMP/wt-a" status --porcelain)" ""

# --- Fuera de un repo git ---
mkdir -p "$TMP/suelto"
run "$TMP/suelto"
exits "fuera de un repo git termina con 0" 0
has "el archivo va en la carpeta actual" "$out" "/suelto/HANDOFF.md"
has "dice que ignorar no aplica" "$out" "ignorado: no aplica: no es un repo git"
matches "y el encabezado solo lleva la fecha" "$out" '^encabezado: Escrito el [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}, fuera de un repo git\.$'

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; exit 1; fi
