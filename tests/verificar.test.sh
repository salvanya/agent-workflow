#!/usr/bin/env bash
# Prueba de comportamiento de verificar.sh, el script con el que setup-repo comprueba una
# instalación: instala la plantilla en repos temporales como lo haría la skill, rompe una
# cosa por vez y revisa el código de salida y lo que imprime.
# Uso (en Windows, desde Git Bash): bash tests/verificar.test.sh

set -u
SKILL="$(cd "$(dirname "$0")/.." && pwd)/skills/setup-repo"
TEMPLATE="$SKILL/template"
SCRIPT="$SKILL/verificar.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0

ok() { echo "ok    $1"; }
bad() { echo "FALLA $1"; fails=$((fails + 1)); }
has() { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1: falta '$3' en: $2" ;; esac; }
hasnt() { case "$2" in *"$3"*) bad "$1: sobra '$3' en: $2" ;; *) ok "$1" ;; esac; }
run() {
  out=$(cd "$1/${2:-.}" && bash "$SCRIPT" 2>&1)
  code=$?
}
passes() { if [ "$code" -eq 0 ]; then ok "$1"; else bad "$1: salió con $code: $out"; fi; }
rejects() { if [ "$code" -eq 1 ]; then ok "$1"; else bad "$1: salió con $code: $out"; fi; }
# line <salida> <texto>: la línea de la salida que tiene ese texto.
line() { printf '%s\n' "$1" | grep -F -- "$2" | head -1; }

commit_all() { git -C "$1" add -A 2>/dev/null && git -C "$1" -c user.name=Test -c user.email=test@example.com commit -q -m "$2"; }

# install <repo>: lo que hace setup-repo en un repo, con los datos ya completados.
install() {
  local r=$1
  [ -d "$r/.git" ] || git init -q -b main "$r"
  git -C "$r" switch -q -c chore/agent-workflow
  mkdir -p "$r/.claude/hooks" "$r/.claude/agent-workflow" "$r/docs"
  [ -f "$r/CLAUDE.md" ] || sed -e 's/<archivo>/@@/g' -e 's/<[^>]*>/dato/g' -e 's/@@/<archivo>/g' "$TEMPLATE/CLAUDE.md.template" > "$r/CLAUDE.md"
  [ -f "$r/.claude/settings.json" ] || cp "$TEMPLATE/.claude/settings.json" "$r/.claude/settings.json"
  cp "$TEMPLATE"/.claude/hooks/*.sh "$r/.claude/hooks/"
  cp "$TEMPLATE"/.claude/agent-workflow/* "$r/.claude/agent-workflow/"
  cp "$TEMPLATE/CLAUDE.md.template" "$r/.claude/agent-workflow/CLAUDE.md.base"
  [ -f "$r/.gitignore" ] || cp "$TEMPLATE/.gitignore" "$r/.gitignore"
  [ -f "$r/.gitattributes" ] || cp "$TEMPLATE/.gitattributes" "$r/.gitattributes"
  for f in README.md especificacion.md estado.md decisiones.md; do
    [ -f "$r/docs/$f" ] || cp "$TEMPLATE/docs/$f" "$r/docs/$f"
  done
  sed -i '/^|.*<[^>]*>.*|[[:space:]]*$/d' "$r/docs/estado.md" "$r/docs/decisiones.md"
}

# --- Instalación correcta ---
install "$TMP/bien"
run "$TMP/bien"
passes "una instalación correcta pasa"
has "prueba el hook que recuerda el test" "$out" "PASS        test-reminder.sh avisa sin bloquear"
hasnt "sin ninguna línea FAIL" "$out" "FAIL  "
has "termina con el resumen" "$out" "0 FAIL"
has "informa la rama principal que usan los hooks" "$out" "main"

# --- Datos sin completar ---
install "$TMP/datos"
echo "Remoto: <usuario>/<repo>" >> "$TMP/datos/CLAUDE.md"
run "$TMP/datos"
rejects "un dato sin completar en CLAUDE.md, falla"
has "muestra la línea con el dato" "$out" "<usuario>/<repo>"
install "$TMP/archivo"
run "$TMP/archivo"
hasnt "el <archivo> del comando de un solo test no cuenta" "$(line "$out" "completar")" "FAIL"

# --- Hooks ---
install "$TMP/crlf"
sed -i 's/$/\r/' "$TMP/crlf/.claude/hooks/guard-git.sh"
run "$TMP/crlf"
rejects "un hook con finales CRLF, falla"
has "nombra el archivo con CRLF" "$out" "guard-git.sh"

install "$TMP/sintaxis"
echo 'if [ ; then' >> "$TMP/sintaxis/.claude/hooks/session-start.sh"
run "$TMP/sintaxis"
rejects "un hook con error de sintaxis, falla"

install "$TMP/falta-hook"
rm "$TMP/falta-hook/.claude/agent-workflow/check-docs.sh"
run "$TMP/falta-hook"
rejects "si falta un script, falla"
has "nombra el script que falta" "$out" "check-docs.sh"

install "$TMP/falta-recordatorio"
rm "$TMP/falta-recordatorio/.claude/hooks/test-reminder.sh"
run "$TMP/falta-recordatorio"
rejects "si falta el hook que recuerda el test, falla"
has "y lo nombra" "$out" "test-reminder.sh: no existe"

install "$TMP/recordatorio-bloquea"
printf '#!/usr/bin/env bash\nMAIN=main\ncat >/dev/null\nexit 2\n' > "$TMP/recordatorio-bloquea/.claude/hooks/test-reminder.sh"
run "$TMP/recordatorio-bloquea"
rejects "un recordatorio que bloquea la edición, falla"
has "dice qué esperaba del recordatorio" "$(line "$out" "FAIL        test-reminder")" "test-reminder.sh"

install "$TMP/recordatorio-otra-rama"
sed -i 's/^MAIN=main$/MAIN=master/' "$TMP/recordatorio-otra-rama/.claude/hooks/test-reminder.sh"
run "$TMP/recordatorio-otra-rama"
rejects "el recordatorio con otra rama principal que los demás hooks, falla"
has "muestra la rama de cada hook" "$out" "test-reminder.sh: master"

install "$TMP/guarda-rota"
printf '#!/usr/bin/env bash\nMAIN=main\nexit 0\n' > "$TMP/guarda-rota/.claude/hooks/guard-git.sh"
run "$TMP/guarda-rota"
rejects "una guarda que no bloquea en la rama principal, falla"
has "dice qué esperaba de la guarda" "$(line "$out" "FAIL")" "guard-git"

install "$TMP/main-distinto"
sed -i 's/^MAIN=main$/MAIN=master/' "$TMP/main-distinto/.claude/hooks/guard-git.sh"
run "$TMP/main-distinto"
rejects "dos hooks con distinta rama principal, falla"
has "muestra las dos ramas" "$out" "master"

install "$TMP/master"
sed -i 's/^MAIN=main$/MAIN=master/' "$TMP/master"/.claude/hooks/*.sh
run "$TMP/master"
passes "con otra rama principal en los tres hooks, pasa"
has "informa esa rama" "$out" "master"

# --- settings.json ---
install "$TMP/json-roto"
echo '{ "permissions": ' > "$TMP/json-roto/.claude/settings.json"
run "$TMP/json-roto"
rejects "un settings.json que no es JSON válido o perdió sus reglas, falla"

install "$TMP/sin-regla"
sed -i '/git branch -D/d' "$TMP/sin-regla/.claude/settings.json"
run "$TMP/sin-regla"
rejects "un settings.json sin una regla de la plantilla, falla"
has "nombra la regla que falta" "$out" "git branch -D"

# --- docs/ ---
install "$TMP/docs-mal"
echo '| DEC-01 | | Usar SQLite | motivo | vigente | Ana |' >> "$TMP/docs-mal/docs/decisiones.md"
run "$TMP/docs-mal"
rejects "un problema en docs/, falla"
has "muestra lo que dijo check-docs" "$out" "docs/decisiones.md:"

# --- Copia base de la plantilla ---
install "$TMP/sin-base"
rm "$TMP/sin-base/.claude/agent-workflow/CLAUDE.md.base"
run "$TMP/sin-base"
rejects "sin la copia base de la plantilla, falla"
has "nombra la copia base" "$out" "CLAUDE.md.base"

install "$TMP/base-editada"
echo "línea de más" >> "$TMP/base-editada/.claude/agent-workflow/CLAUDE.md.base"
run "$TMP/base-editada"
rejects "una copia base distinta de la plantilla, falla"

install "$TMP/sin-version"
rm "$TMP/sin-version/.claude/agent-workflow/version"
run "$TMP/sin-version"
rejects "sin el archivo de versión, falla"

# --- No perder lo que el repo ya tenía ---
previo() {  # previo <repo>: un repo con archivos propios ya commiteados
  git init -q -b main "$1"
  mkdir -p "$1/.claude" "$1/docs"
  printf '# CLAUDE.md\n\nRegla propia del equipo.\n' > "$1/CLAUDE.md"
  printf '{\n    "permissions": {\n        "deny": ["Bash(rm -rf *)"]\n    },\n    "model": "opus"\n}\n' > "$1/.claude/settings.json"
  printf 'dist/\n' > "$1/.gitignore"
  commit_all "$1" "inicial"
}

previo "$TMP/pisado"
install "$TMP/pisado"
sed -e 's/<archivo>/@@/g' -e 's/<[^>]*>/dato/g' -e 's/@@/<archivo>/g' "$TEMPLATE/CLAUDE.md.template" > "$TMP/pisado/CLAUDE.md"
cp "$TEMPLATE/.claude/settings.json" "$TMP/pisado/.claude/settings.json"
cp "$TEMPLATE/.gitignore" "$TMP/pisado/.gitignore"
run "$TMP/pisado"
rejects "pisar archivos que el repo ya tenía, falla"
has "muestra la línea perdida de CLAUDE.md" "$out" "Regla propia del equipo."
has "muestra la regla perdida de settings.json" "$out" "Bash(rm -rf *)"
has "muestra la clave perdida de settings.json" "$out" '"model"'
has "muestra la línea perdida de .gitignore" "$out" "dist/"
if printf '%s\n' "$out" | grep -q '^[[:space:]]*$'; then bad "el detalle de un FAIL no deja líneas en blanco: $out"; else ok "el detalle de un FAIL no deja líneas en blanco"; fi

previo "$TMP/combinado"
install "$TMP/combinado"
{ sed -e 's/<archivo>/@@/g' -e 's/<[^>]*>/dato/g' -e 's/@@/<archivo>/g' "$TEMPLATE/CLAUDE.md.template"; echo; echo "Regla propia del equipo."; } > "$TMP/combinado/CLAUDE.md"
sed 's/"deny": \[/"deny": [\n      "Bash(rm -rf *)",/; s/^{$/{\n  "model": "opus",/' "$TEMPLATE/.claude/settings.json" > "$TMP/combinado/.claude/settings.json"
cat "$TEMPLATE/.gitignore" >> "$TMP/combinado/.gitignore"
run "$TMP/combinado"
passes "combinar conservando lo que había, pasa"
has "dice con qué comparó" "$out" "HEAD"

# --- Ruta difícil y subcarpeta ---
install "$TMP/repo con ñ & espacio"
run "$TMP/repo con ñ & espacio" "docs"
passes "corre desde una subcarpeta, en una ruta con espacios, ñ y &"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails pruebas fallaron."; exit 1; fi
