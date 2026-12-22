#!/usr/bin/env bash
# Prueba de comportamiento de test-reminder.sh, el hook que recuerda que el test va primero: lo
# corre en repos temporales con la entrada que Claude Code le pasa a un PreToolUse de Edit o Write.
# Uso (en Windows, desde Git Bash): bash tests/test-reminder.test.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HOOK="$ROOT/skills/setup-repo/template/.claude/hooks/test-reminder.sh"
CICLO="$ROOT/skills/test-first/ciclo.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0

ok() { echo "ok    $1"; }
bad() { echo "FALLA $1"; fails=$((fails + 1)); }
has() { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1: falta '$3' en: $2" ;; esac; }
is() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1: se esperaba '$3' y salió '$2'"; fi; }
g() { git -c core.hooksPath=/dev/null -c commit.gpgsign=false -c user.name=test -c user.email=test@example.com "$@"; }

# ask <carpeta> <file_path como va en el JSON> [sesión] [hook]: deja la salida en $out y el código en $code.
ask() {
  out=$(cd "$1" && printf '{"session_id":"%s","cwd":"x","hook_event_name":"PreToolUse","tool_name":"Edit","tool_input":{"file_path":"%s","old_string":"a","new_string":"b"}}' "${3:-s1}" "$2" | bash "${4:-$HOOK}" 2>&1)
  code=$?
}
speaks() { [ "$code" -eq 0 ] && case "$out" in *'"additionalContext"'*) ok "$1" ;; *) bad "$1: no avisó: $out" ;; esac || bad "$1: salió con $code: $out"; }
silent() { if [ "$code" -eq 0 ] && [ -z "$out" ]; then ok "$1"; else bad "$1: se esperaba silencio y código 0; salió con $code: $out"; fi; }

# new <repo>: un proyecto con código, un test y documentación en main, y una rama feat/x sin cambios.
new() {
  git init -q -b main "$1"
  git -C "$1" config core.autocrlf false
  mkdir -p "$1/src" "$1/tests" "$1/docs"
  echo "export const suma = (a, b) => a + b;" > "$1/src/calc.js"
  echo "// test de suma" > "$1/tests/calc.test.js"
  echo "# Proyecto" > "$1/README.md"
  echo '{"name":"x"}' > "$1/package.json"
  printf 'dist/\n' > "$1/.gitignore"
  g -C "$1" add -A; g -C "$1" commit -q -m "Arranca"
  g -C "$1" switch -q -c feat/x
}

# --- cuándo avisa ---
R="$TMP/avisa"; new "$R"
ask "$R" "src/calc.js"
speaks "avisa al cambiar código en una rama sin tests cambiados"
has "con la forma que Claude Code espera de un PreToolUse" "$out" '{"hookSpecificOutput":{"hookEventName":"PreToolUse","additionalContext":"'
is "en una sola línea" "$(printf '%s\n' "$out" | wc -l | tr -d ' ')" "1"
is "que cierra el JSON" "${out: -3}" '"}}'
has "nombra el archivo" "$out" "src/calc.js"
has "nombra la rama" "$out" "feat/x"
has "dice que el test va primero" "$out" "primero va el test"
has "dice que no bloquea" "$out" "no bloquea"
is "no deja archivos en el proyecto" "$(git -C "$R" status --short)" ""
ask "$R" "src/calc.js"
silent "la segunda vez en la misma sesión y rama no dice nada"
ask "$R" "src/otro.js"
silent "tampoco con otro archivo"
ask "$R" "src/calc.js" s2
speaks "en otra sesión avisa de nuevo"
g -C "$R" switch -q -c feat/y
ask "$R" "src/calc.js"
speaks "en otra rama de la misma sesión avisa de nuevo"
has "y nombra esa rama" "$out" "feat/y"

R="$TMP/nuevo"; new "$R"
ask "$R" "src/nueva/carpeta/modulo.py"
speaks "avisa con un archivo nuevo en una carpeta que todavía no existe"
has "y lo nombra" "$out" "src/nueva/carpeta/modulo.py"

R="$TMP/con espacio"; new "$R"
ask "$R" "src/calc.js"
speaks "anda en una carpeta con espacios"

R="$TMP/en-main"; new "$R"; g -C "$R" switch -q main
ask "$R" "src/calc.js"
speaks "en la rama principal, un test de commits anteriores no cuenta"

R="$TMP/sin-commits"; git init -q -b main "$R"; mkdir -p "$R/src"
ask "$R" "src/calc.js"
speaks "avisa en un repo sin commits"

# La ruta absoluta que manda Claude Code: en Windows, con barras invertidas escapadas.
R="$TMP/absoluta"; new "$R"
if abs=$(cd "$R" && pwd -W 2>/dev/null); then
  ask "$R" "$(printf '%s' "$abs/src/calc.js" | sed 's|/|\\\\|g')"
  speaks "entiende una ruta de Windows con barras invertidas"
  has "y la nombra relativa al proyecto" "$out" "(src/calc.js)"
  ask "$R" "$(printf '%s' "$abs/src/calc.js" | tr '[:upper:]' '[:lower:]' | sed -e 's|/|\\\\|g')" s2
  speaks "y con la ruta escrita en minúsculas"
  has "también la nombra relativa al proyecto" "$out" "(src/calc.js)"
else
  abs=$(cd "$R" && pwd)
  ask "$R" "$abs/src/calc.js"
  speaks "entiende una ruta absoluta"
  has "y la nombra relativa al proyecto" "$out" "(src/calc.js)"
fi

# --- cuándo calla ---
R="$TMP/calla"; new "$R"
ask "$R" "tests/calc.test.js"
silent "no dice nada al editar un test"
ask "$R" "src/calc_test.py"
silent "ni un test que vive al lado del código"
ask "$R" "README.md"
silent "ni documentación"
ask "$R" "package.json"
silent "ni configuración"
ask "$R" "docs/especificacion.md"
silent "ni un documento de docs/"
ask "$R" "Makefile"
silent "ni un archivo sin extensión"
ask "$R" "dist/calc.js"
silent "ni un archivo que git ignora"
ask "$R" "../afuera/calc.js"
silent "ni un archivo de afuera del proyecto"
ask "$R" "src/calc.js"
speaks "y nada de eso gastó el aviso"

R="$TMP/test-sin-commitear"; new "$R"; echo "// otro caso" >> "$R/tests/calc.test.js"
ask "$R" "src/calc.js"
silent "calla si la rama tiene un test cambiado sin commitear"
R="$TMP/test-nuevo"; new "$R"; echo "// nuevo" > "$R/tests/resta.test.js"
ask "$R" "src/calc.js"
silent "calla si la rama tiene un test nuevo sin seguir"
R="$TMP/test-commiteado"; new "$R"; echo "// otro caso" >> "$R/tests/calc.test.js"
g -C "$R" add -A; g -C "$R" commit -q -m "test: Agrega un caso"
ask "$R" "src/calc.js"
silent "calla si la rama tiene un test cambiado en un commit"
R="$TMP/test-por-nombre"; new "$R"; echo "# test" > "$R/src/test_calc.py"
ask "$R" "src/calc.js"
silent "calla si el test cambiado se reconoce por el nombre"

R="$TMP/spike"; new "$R"; g -C "$R" switch -q -c exp/prueba
ask "$R" "src/calc.js"
silent "calla en una rama exp/: el código de un spike es descartable"

R="$TMP/suelto"; new "$R"; g -C "$R" switch -q --detach
ask "$R" "src/calc.js"
silent "calla con HEAD suelto"

mkdir -p "$TMP/sin-git/src"
ask "$TMP/sin-git" "src/calc.js"
silent "calla afuera de un repo git"

R="$TMP/entrada"; new "$R"
out=$(cd "$R" && printf '' | bash "$HOOK" 2>&1); code=$?
silent "calla con la entrada vacía"
out=$(cd "$R" && printf 'esto no es json' | bash "$HOOK" 2>&1); code=$?
silent "calla con una entrada que no es JSON"
out=$(cd "$R" && printf '{"session_id":"s1","tool_name":"Bash","tool_input":{"command":"ls"}}' | bash "$HOOK" 2>&1); code=$?
silent "calla si la entrada no trae un archivo"
ask "$R" 'src/ra\"ro.js'
is "un nombre con comillas no cambia el código de salida" "$code" "0"
is "ni rompe el JSON: las comillas son las diez de siempre" "$(printf '%s' "$out" | tr -cd '"' | wc -c | tr -d ' ')" "10"

# Un proyecto que vive adentro de una carpeta llamada tests: cuenta la ruta dentro del repo.
mkdir -p "$TMP/tests"; R="$TMP/tests/proyecto"; new "$R"
ask "$R" "src/calc.js"
speaks "una carpeta tests por encima del proyecto no convierte el código en test"

# --- worktrees y rama principal ---
# El archivo manda: si está en un worktree, cuenta la rama de ese worktree y no la de la carpeta
# donde corre el hook.
R="$TMP/worktree"; new "$R"
g -C "$R" worktree add -q "$R/.worktrees/b" -b feat/b
echo "// caso de b" >> "$R/.worktrees/b/tests/calc.test.js"
ask "$R" ".worktrees/b/src/calc.js"
silent "un archivo de un worktree usa la rama y los cambios de ese worktree"
ask "$R" "src/calc.js"
speaks "y el de la carpeta principal, los suyos"

R="$TMP/master"; git init -q -b master "$R"; git -C "$R" config core.autocrlf false; mkdir -p "$R/src" "$R/tests"
echo "x" > "$R/src/calc.js"; g -C "$R" add -A; g -C "$R" commit -q -m "Arranca"
g -C "$R" switch -q -c feat/x; echo "// t" > "$R/tests/calc.test.js"; g -C "$R" add -A; g -C "$R" commit -q -m "test"
sed 's/^MAIN=main$/MAIN=master/' "$HOOK" > "$TMP/hook-master.sh" 2>/dev/null
ask "$R" "src/calc.js" s9
speaks "sin la rama principal en el repo, solo cuenta lo que está sin commitear"
ask "$R" "src/calc.js" s1 "$TMP/hook-master.sh"
silent "con MAIN=master compara contra master"
# Un clon que solo tiene la rama de trabajo: la rama principal se busca en origin.
A="$TMP/origen"; new "$A"; echo "// otro caso" >> "$A/tests/calc.test.js"
g -C "$A" add -A; g -C "$A" commit -q -m "test: Agrega un caso"
git clone -q -b feat/x "$A" "$TMP/clon" 2>/dev/null
ask "$TMP/clon" "src/calc.js"
silent "si la rama principal solo está en origin, compara contra esa"

is "la rama principal está en una línea MAIN=main" "$(grep -c '^MAIN=main$' "$HOOK" 2>/dev/null)" "1"

# --- las mismas definiciones que ciclo.sh ---
fn() { sed -n "/^$2() {\$/,/^}\$/p" "$1" 2>/dev/null; }
for f in is_test is_code; do
  a=$(fn "$HOOK" "$f"); b=$(fn "$CICLO" "$f")
  if [ -n "$a" ] && [ "$a" = "$b" ]; then ok "$f es igual a la de ciclo.sh"; else bad "$f no es igual a la de ciclo.sh (o falta)"; fi
done

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; fi
[ "$fails" -eq 0 ]
