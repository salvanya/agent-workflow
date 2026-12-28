#!/usr/bin/env bash
# Prueba de comportamiento de las piezas para sesiones largas que setup-repo ofrece:
# on-stop.sh (el hook de cierre), check.sh (el esqueleto de los chequeos) y probar-piezas.sh,
# que las corre en una copia limpia del repo.
# Uso (en Windows, desde Git Bash): bash tests/piezas.test.sh

set -u
SKILL="$(cd "$(dirname "$0")/.." && pwd)/skills/setup-repo"
P="$SKILL/piezas"
TMP=$(mktemp -d)
# El hook usa rutas fijas en /tmp, como en el artículo del que sale: se guarda y se repone lo que hubiera.
for f in check.log check.tries; do [ -e "/tmp/$f" ] && mv "/tmp/$f" "$TMP/$f.antes"; done
clean() {
  rm -f /tmp/check.log /tmp/check.tries
  for f in check.log check.tries; do [ -e "$TMP/$f.antes" ] && mv "$TMP/$f.antes" "/tmp/$f"; done
  rm -rf "$TMP"
}
trap clean EXIT
fails=0
ok() { echo "ok    $1"; }
bad() { echo "FALLA $1"; fails=$((fails + 1)); }
has() { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1: falta '$3' en: $2" ;; esac; }
hasnt() { case "$2" in *"$3"*) bad "$1: sobra '$3' en: $2" ;; *) ok "$1" ;; esac; }
is() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1: se esperaba '$3' y salió '$2'"; fi; }

# --- on-stop.sh ---
R="$TMP/repo ñ & espacio"
mkdir -p "$R/scripts"
hook() { out=$(cd "$TMP" && CLAUDE_CODE_REMOTE=${1:-} CLAUDE_PROJECT_DIR="$R" bash "$P/on-stop.sh" 2>"$TMP/err" < /dev/null); code=$?; err=$(cat "$TMP/err"); }
echo 'echo corrió > corrio.txt; echo "FAIL suma"; echo "no such file"; exit 1' > "$R/scripts/check.sh"
hook ""
is "en la máquina de la persona no hace nada" "$code" 0
[ -e "$R/corrio.txt" ] && bad "ni corre los chequeos" || ok "ni corre los chequeos"
hook true
is "en la nube, con un chequeo en rojo, no deja terminar" "$code" 2
has "le muestra a Claude qué falló" "$err" "FAIL suma"
has "y qué hacer si no puede arreglarlo" "$err" "don't work around it"
has "le dice en qué intento va y qué pasa después del último" "$err" "try 1 of 3"
[ -n "$out" ] && ok "la salida común no queda vacía" || bad "la salida común no queda vacía"
hook true; is "segundo intento: tampoco" "$code" 2
hook true; is "tercer intento: tampoco" "$code" 2
has "y dice que es el último" "$err" "try 3 of 3"
hook true; is "al cuarto se rinde y deja terminar" "$code" 0
has "y se lo dice a la persona" "$out" '"systemMessage"'
hook true; is "la cuenta vuelve a empezar" "$code" 2
echo 'exit 0' > "$R/scripts/check.sh"
hook true; is "con todo en verde deja terminar" "$code" 0
[ -e /tmp/check.tries ] && bad "y borra la cuenta" || ok "y borra la cuenta"
echo 'echo "arrancó la suite"; sleep 30; exit 0' > "$R/scripts/check.sh"
antes=$SECONDS; export ON_STOP_LIMIT=2; hook true; unset ON_STOP_LIMIT
is "si los chequeos no terminan antes del límite, no deja terminar" "$code" 2
[ $((SECONDS - antes)) -lt 15 ] && ok "y los corta" || bad "y los corta: tardó $((SECONDS - antes)) s"
has "dice que no terminaron y cuál es el límite" "$err" "did not finish in 2 seconds"
has "y muestra hasta dónde llegaron" "$err" "arrancó la suite"
rm -f /tmp/check.tries

# --- verify.md: el encabezado se tiene que poder leer como YAML ---
d=$(sed -n 's/^description: //p' "$P/verify.md" | tr -d '\r')
[ -n "$d" ] && ok "verify.md tiene descripción" || bad "verify.md tiene descripción"
hasnt "la descripción de verify.md no corta el YAML con dos puntos" "$d" ": "

# --- check.sh: el esqueleto, con los comandos de un proyecto ---
C="$TMP/check"
mkdir -p "$C/scripts" "$C/otra"
fill() {  # fill <comando de tests> <comando de lint> [comando de instalación]
  sed -e "s|<instalar dependencias, solo si faltan>|${3:-true}|" -e "s|<comando de tests>|$1|" -e "s|<comando de lint>|$2|" \
    -e '/<.*>/d' "$P/check.sh" > "$C/scripts/check.sh"
}
mkdir -p "$C/.claude/agent-workflow"; echo 'exit 0' > "$C/.claude/agent-workflow/check-docs.sh"
chk() { out=$(cd "$C/otra" && bash ../scripts/check.sh 2>&1); code=$?; }
fill true true; chk
is "check.sh con todo en verde termina con 0" "$code" 0
fill "false" "echo lint-corrió"; chk
is "con un chequeo en rojo termina con 1" "$code" 1
has "y corre los que siguen" "$out" "lint-corrió"
last=${out##*Falló:}
has "cierra con la lista de lo que falló" "$last" "tests"
hasnt "y solo eso" "$last" "lint"
fill "echo tests-corrió" true "false"; chk
is "si no se pueden instalar las dependencias termina con 1" "$code" 1
hasnt "y no corre lo demás" "$out" "tests-corrió"
grep -q '<instalar dependencias' "$P/check.sh" && ok "el esqueleto deja a la vista lo que hay que completar" || bad "el esqueleto deja a la vista lo que hay que completar"

# --- La CI ---
grep -q 'bash scripts/check.sh' "$P/ci.yml" && ok "la CI corre check.sh" || bad "la CI corre check.sh"
grep -Eq '^ *if:|secrets\.' "$P/ci.yml" && bad "la CI no tiene condiciones ni secretos" || ok "la CI no tiene condiciones ni secretos"

# --- probar-piezas.sh ---
N="$TMP/proyecto"
git init -q -b main "$N"
mkdir -p "$N/scripts" "$N/.claude/hooks"
cp "$P/on-stop.sh" "$N/.claude/hooks/on-stop.sh"
echo '[ "$(cat valor.txt)" = 4 ] || { echo "Falló: tests"; exit 1; }' > "$N/scripts/check.sh"
echo 4 > "$N/valor.txt"; echo secreto > "$N/.env"; echo .env > "$N/.gitignore"
probar() { out=$(cd "$N" && bash "$SKILL/probar-piezas.sh" "$@" 2>&1); code=$?; }
probar --romper 'echo 5 > valor.txt'
is "con las piezas sin commitear y bien puestas termina con 0" "$code" 0
has "corre check.sh en la copia" "$out" "PASS        check.sh termina con 0"
has "el hook deja terminar" "$out" "PASS        on-stop.sh deja terminar"
has "el hook devuelve a Claude con el test roto" "$out" "PASS        con el test roto"
is "no toca el repo" "$(cat "$N/valor.txt")" 4
is "ni deja archivos" "$(git -C "$N" status --short | sort | tr -d '\r\n')" "?? .claude/?? .gitignore?? scripts/?? valor.txt"
[ -e /tmp/check.tries ] && bad "borra la cuenta del hook" || ok "borra la cuenta del hook"
probar --romper 'true'
is "si la rotura no pone nada en rojo termina con 1" "$code" 1
has "y lo dice" "$out" "FAIL        con el test roto"
probar
is "sin --romper termina con 5" "$code" 5
echo '[ -f .env ] || { echo "falta .env"; exit 1; }' > "$N/scripts/check.sh"
probar --romper 'echo 5 > valor.txt'
is "si check.sh depende de un archivo ignorado termina con 1" "$code" 1
has "muestra la salida" "$out" "falta .env"
rm "$N/.claude/hooks/on-stop.sh"
probar --romper 'echo 5 > valor.txt'
is "si falta una pieza termina con 1" "$code" 1
has "la nombra" "$out" "on-stop.sh"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; exit 1; fi
