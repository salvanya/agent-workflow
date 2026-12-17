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

git -C "$TMP/repo" rev-parse HEAD > "$TMP/repo/.git/MERGE_HEAD"
check "deja terminar un merge en main" "$TMP/repo" "git commit -m x" 0
rm "$TMP/repo/.git/MERGE_HEAD"

git -C "$TMP/repo" switch -q -c feat/prueba
check "deja commitear en una rama" "$TMP/repo" "git commit -m x" 0

git -C "$TMP/repo" switch -q --detach
check "deja commitear con HEAD desacoplado" "$TMP/repo" "git commit -m x" 0

mkdir "$TMP/sin-git"
check "no hace nada fuera de un repo" "$TMP/sin-git" "git commit -m x" 0

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails pruebas fallaron."; exit 1; fi
