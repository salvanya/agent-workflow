#!/usr/bin/env bash
# Prueba de comportamiento de guard-git.sh: lo corre en repos temporales y compara el código de salida.
# Uso (en Windows, desde Git Bash): bash tests/guard-git.test.sh

set -u
HOOK="$(cd "$(dirname "$0")/.." && pwd)/skills/setup-repo/template/.claude/hooks/guard-git.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0

# Sin hooks ni firma del usuario, para que la configuración global no afecte los repos de prueba.
g() { git -c core.hooksPath=/dev/null -c commit.gpgsign=false -c user.name=test -c user.email=test@example.com "$@"; }

new_repo() { git init -q -b main "$1"; }
first_commit() { g -C "$1" commit -q --allow-empty -m init; }

# check <descripción> <directorio> <comando> <código esperado>
check() {
  (cd "$2" && printf '{"tool_input":{"command":"%s"}}' "$3" | bash "$HOOK" >/dev/null 2>&1)
  local got=$?
  if [ "$got" -eq "$4" ]; then
    echo "ok    $1"
  else
    echo "FALLA $1: esperado $4, salió $got"
    fails=$((fails + 1))
  fi
}

new_repo "$TMP/vacio"
check "bloquea en main sin commits" "$TMP/vacio" "git commit -m x" 2

new_repo "$TMP/repo"
first_commit "$TMP/repo"
check "bloquea en main con commits" "$TMP/repo" "git commit -m x" 2
check "bloquea con opciones globales antes de commit" "$TMP/repo" "git -c core.editor=true commit -m x" 2
check "bloquea commit encadenado" "$TMP/repo" "git add . && git commit -m x" 2
check "deja pasar comandos que no son commit" "$TMP/repo" "git status" 0
(cd "$TMP/repo" && printf '{"tool_input":{"command":"git log --oneline -5","description":"Mirar la historia antes de git commit"}}' | bash "$HOOK" >/dev/null 2>&1)
[ $? -eq 0 ] && echo "ok    deja pasar un comando cuya descripción nombra git commit" || { echo "FALLA deja pasar un comando cuya descripción nombra git commit"; fails=$((fails + 1)); }
(cd "$TMP/repo" && printf '{"tool_input":{"description":"Commitear","command":"git commit -m x"}}' | bash "$HOOK" >/dev/null 2>&1)
[ $? -eq 2 ] && echo "ok    bloquea el commit aunque la descripción vaya antes" || { echo "FALLA bloquea el commit aunque la descripción vaya antes"; fails=$((fails + 1)); }

git -C "$TMP/repo" rev-parse HEAD > "$TMP/repo/.git/MERGE_HEAD"
check "deja terminar un merge en main" "$TMP/repo" "git commit -m x" 0
rm "$TMP/repo/.git/MERGE_HEAD"

git -C "$TMP/repo" switch -q -c feat/prueba
check "deja commitear en una rama" "$TMP/repo" "git commit -m x" 0

git -C "$TMP/repo" switch -q --detach
check "deja commitear con HEAD desacoplado" "$TMP/repo" "git commit -m x" 0

mkdir "$TMP/sin-git"
check "no hace nada fuera de un repo" "$TMP/sin-git" "git commit -m x" 0

# Saltearse los hooks de git: se bloquea en cualquier rama.
# Los comandos van como quedan dentro del JSON: \" es una comilla y \n un salto de línea.
new_repo "$TMP/rama"
first_commit "$TMP/rama"
git -C "$TMP/rama" switch -q -c feat/prueba
check "bloquea commit --no-verify en una rama" "$TMP/rama" "git commit --no-verify -m x" 2
check "bloquea commit -n en una rama" "$TMP/rama" "git commit -n -m x" 2
check "bloquea commit con -n combinado con otras opciones" "$TMP/rama" "git commit -nm x" 2
check "bloquea --no-verify en la segunda línea" "$TMP/rama" 'git add .\ngit commit --no-verify -m x' 2
check "bloquea push --no-verify" "$TMP/rama" "git push --no-verify origin feat/prueba" 2
check "deja pasar push -n (prueba en seco)" "$TMP/rama" "git push -n origin feat/prueba" 0
check "deja pasar un mensaje que menciona --no-verify" "$TMP/rama" 'git commit -m \"Bloquea --no-verify y -n\"' 0
check "deja pasar un mensaje en heredoc que menciona --no-verify" "$TMP/rama" 'git commit -m \"$(cat <<'"'EOF'"'\nBloquea --no-verify\n\nCuerpo -n\nEOF\n)\"' 0
check "deja pasar -n de otro comando encadenado" "$TMP/rama" "git commit -m x && head -n 5 f" 0
check "deja pasar -n de otro comando en otra línea" "$TMP/rama" 'git commit -m x\nhead -n 5 f' 0
check "bloquea -c core.hooksPath=" "$TMP/rama" "git -c core.hooksPath=/dev/null commit -m x" 2
check "bloquea git config core.hooksPath" "$TMP/rama" "git config core.hooksPath .githooks" 2
check "bloquea core.hookspath en minúsculas" "$TMP/rama" "git config --local core.hookspath /dev/null" 2
check "bloquea core.hooksPath con el valor entre comillas" "$TMP/rama" 'git config core.hooksPath \"/dev/null\"' 2
check "deja leer core.hooksPath" "$TMP/rama" "git config --get core.hooksPath" 0
check "deja borrar core.hooksPath" "$TMP/rama" "git config --unset core.hooksPath" 0

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails pruebas fallaron."; exit 1; fi
