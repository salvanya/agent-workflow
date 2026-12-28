#!/usr/bin/env bash
# Prueba de comportamiento de copiar.sh, el script con el que setup-repo mira qué falta en un
# repo y copia la plantilla sin pisar nada.
# Uso (en Windows, desde Git Bash): bash tests/copiar.test.sh

set -u
SKILL="$(cd "$(dirname "$0")/.." && pwd)/skills/setup-repo"
TEMPLATE="$SKILL/template"
SCRIPT="$SKILL/copiar.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0

ok() { echo "ok    $1"; }
bad() { echo "FALLA $1"; fails=$((fails + 1)); }
has() { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1: falta '$3' en: $2" ;; esac; }
hasnt() { case "$2" in *"$3"*) bad "$1: sobra '$3' en: $2" ;; *) ok "$1" ;; esac; }
same() { if cmp -s "$2" "$3"; then ok "$1"; else bad "$1: $2 y $3 son distintos"; fi; }
run() {  # run <repo> [argumentos...]
  local repo=$1; shift
  out=$(cd "$repo" && bash "$SCRIPT" "$@" 2>&1)
  code=$?
}
line() { printf '%s\n' "$1" | grep -F -- "$2" | head -1; }

DESTINOS="CLAUDE.md .claude/settings.json .claude/hooks/session-start.sh .claude/hooks/guard-git.sh
.claude/agent-workflow/check-docs.sh .claude/agent-workflow/version .claude/agent-workflow/CLAUDE.md.base
.gitattributes .gitignore docs/README.md docs/especificacion.md docs/estado.md docs/decisiones.md"

# --- Sin argumentos: solo mira ---
git init -q -b main "$TMP/vacio"
run "$TMP/vacio"
[ "$code" -eq 0 ] && ok "sin argumentos, termina bien" || bad "sin argumentos, salió con $code: $out"
for d in $DESTINOS; do has "lista $d como faltante" "$(line "$out" "$d")" "falta"; done
[ -z "$(cd "$TMP/vacio" && git status --porcelain)" ] && ok "sin argumentos, no escribe nada" || bad "sin argumentos, escribió: $(cd "$TMP/vacio" && git status --porcelain)"
[ ! -e "$TMP/vacio/.claude" ] && ok "sin argumentos, no crea carpetas" || bad "sin argumentos, creó .claude/"

# --- Con --copiar en un repo vacío ---
run "$TMP/vacio" --copiar
[ "$code" -eq 0 ] && ok "--copiar termina bien" || bad "--copiar salió con $code: $out"
for d in $DESTINOS; do
  [ -f "$TMP/vacio/$d" ] && ok "copia $d" || bad "no copió $d"
done
has "dice lo que copió" "$(line "$out" "docs/estado.md")" "copiado"
same "CLAUDE.md es la plantilla" "$TMP/vacio/CLAUDE.md" "$TEMPLATE/CLAUDE.md.template"
same "la copia base es la plantilla" "$TMP/vacio/.claude/agent-workflow/CLAUDE.md.base" "$TEMPLATE/CLAUDE.md.template"
same "settings.json es el de la plantilla" "$TMP/vacio/.claude/settings.json" "$TEMPLATE/.claude/settings.json"
same "el hook se copia byte a byte (finales LF)" "$TMP/vacio/.claude/hooks/guard-git.sh" "$TEMPLATE/.claude/hooks/guard-git.sh"
[ "$(ls "$TMP/vacio/.claude/hooks" | wc -l)" -eq 2 ] && ok "no copia otro hook que los dos de la plantilla" || bad "copió otros hooks: $(ls "$TMP/vacio/.claude/hooks" | tr "\n" " ")"
[ ! -e "$TMP/vacio/CLAUDE.md.template" ] && ok "no deja CLAUDE.md.template en el repo" || bad "dejó CLAUDE.md.template"

# --- Ya instalado ---
run "$TMP/vacio"
[ "$code" -eq 3 ] && ok "en un repo ya instalado, sale con 3" || bad "en un repo ya instalado, salió con $code: $out"
has "dice la versión instalada" "$out" "$(cat "$TEMPLATE/.claude/agent-workflow/version")"
echo "propio" > "$TMP/vacio/CLAUDE.md"
run "$TMP/vacio" --copiar
[ "$code" -eq 3 ] && ok "--copiar en un repo ya instalado, sale con 3" || bad "--copiar en un repo ya instalado, salió con $code"
[ "$(cat "$TMP/vacio/CLAUDE.md")" = "propio" ] && ok "y no toca nada" || bad "tocó CLAUDE.md en un repo ya instalado"

# --- Repo con archivos propios ---
git init -q -b main "$TMP/previo"
mkdir -p "$TMP/previo/.claude/hooks" "$TMP/previo/docs"
echo "reglas propias" > "$TMP/previo/CLAUDE.md"
echo '{"model": "opus"}' > "$TMP/previo/.claude/settings.json"
echo "guarda propia" > "$TMP/previo/.claude/hooks/guard-git.sh"
echo "dist/" > "$TMP/previo/.gitignore"
echo "# Estado propio" > "$TMP/previo/docs/estado.md"
run "$TMP/previo"
has "sin argumentos, avisa que CLAUDE.md existe" "$(line "$out" "CLAUDE.md")" "existe"
has "sin argumentos, avisa lo que falta" "$(line "$out" "docs/decisiones.md")" "falta"
run "$TMP/previo" --copiar
[ "$code" -eq 0 ] && ok "--copiar con archivos propios termina bien" || bad "--copiar con archivos propios salió con $code: $out"
[ "$(cat "$TMP/previo/CLAUDE.md")" = "reglas propias" ] && ok "no pisa CLAUDE.md" || bad "pisó CLAUDE.md"
[ "$(cat "$TMP/previo/.claude/settings.json")" = '{"model": "opus"}' ] && ok "no pisa settings.json" || bad "pisó settings.json"
[ "$(cat "$TMP/previo/.claude/hooks/guard-git.sh")" = "guarda propia" ] && ok "no pisa un hook con el mismo nombre" || bad "pisó guard-git.sh"
[ "$(cat "$TMP/previo/.gitignore")" = "dist/" ] && ok "no pisa .gitignore" || bad "pisó .gitignore"
[ "$(cat "$TMP/previo/docs/estado.md")" = "# Estado propio" ] && ok "no pisa docs/estado.md" || bad "pisó docs/estado.md"
has "dice que CLAUDE.md existía" "$(line "$out" "CLAUDE.md ")" "existe"
[ -f "$TMP/previo/docs/decisiones.md" ] && ok "copia lo que faltaba" || bad "no copió docs/decisiones.md"
same "guarda la copia base aunque CLAUDE.md existiera" "$TMP/previo/.claude/agent-workflow/CLAUDE.md.base" "$TEMPLATE/CLAUDE.md.template"

# --- Fuera de un repo git ---
mkdir "$TMP/sin-git"
out=$(cd "$TMP/sin-git" && GIT_CEILING_DIRECTORIES="$TMP" bash "$SCRIPT" --copiar 2>&1); code=$?
[ "$code" -eq 1 ] && ok "fuera de un repo git, sale con 1" || bad "fuera de un repo git, salió con $code: $out"
[ -z "$(ls -A "$TMP/sin-git")" ] && ok "y no copia nada" || bad "copió fuera de un repo git"

# --- Ruta difícil y subcarpeta ---
git init -q -b main "$TMP/repo con ñ & espacio"
mkdir "$TMP/repo con ñ & espacio/src"
run "$TMP/repo con ñ & espacio/src" --copiar
[ "$code" -eq 0 ] && [ -f "$TMP/repo con ñ & espacio/CLAUDE.md" ] && ok "desde una subcarpeta, copia a la raíz del repo, en una ruta con espacios, ñ y &" || bad "ruta difícil: salió con $code: $out"
[ ! -e "$TMP/repo con ñ & espacio/src/CLAUDE.md" ] && ok "y no copia a la subcarpeta" || bad "copió a la subcarpeta"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails pruebas fallaron."; exit 1; fi
