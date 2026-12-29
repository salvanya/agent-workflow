#!/usr/bin/env bash
# Prueba de consistencia de la plantilla: la versión que setup-repo deja en el repo destino es
# la del plugin, y los scripts de la skill se pueden correr en cualquier sistema.
# Uso (en Windows, desde Git Bash): bash tests/plantilla.test.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
fails=0
ok() { echo "ok    $1"; }
bad() { echo "FALLA $1"; fails=$((fails + 1)); }

plantilla=$(tr -d '\r\n' < "$ROOT/skills/setup-repo/template/.claude/agent-workflow/version")
versions() { grep -o '"version": *"[^"]*"' "$1" | sed 's/.*"\([^"]*\)"$/\1/'; }

n=0
for v in $(versions "$ROOT/.claude-plugin/plugin.json") $(versions "$ROOT/.claude-plugin/marketplace.json"); do
  n=$((n + 1))
  [ "$v" = "$plantilla" ] && ok "versión $n de los manifiestos es $plantilla" || bad "un manifiesto dice $v y la plantilla $plantilla"
done
[ "$n" -eq 3 ] && ok "los manifiestos tienen tres versiones" || bad "se esperaban tres versiones en los manifiestos y hay $n"

# Ningún comando está denegado (lo que no se puede deshacer lo dice CLAUDE.md), y nada pregunta:
# una pregunta en el repo deja esperando a una sesión en la que no hay nadie.
settings="$ROOT/skills/setup-repo/template/.claude/settings.json"
deny=$(tr -d '\r' < "$settings" | awk '/"deny": \[/ { on = 1; next } on && /\]/ { exit } on')
case "$deny" in *Bash*|*PowerShell*) bad "settings.json deniega un comando: $deny" ;; *) ok "settings.json no deniega ningún comando" ;; esac
case "$deny" in *.env*) bad "settings.json niega leer los .env: $deny" ;; *) ok "settings.json deja leer los .env" ;; esac
grep -q '"ask"' "$settings" && bad "settings.json tiene reglas ask" || ok "settings.json no tiene reglas ask"

# La plantilla no instala plugins de otros, y no nombra lo que no trae.
grep -q '"enabledPlugins"' "$settings" && bad "settings.json activa plugins" || ok "settings.json no activa plugins"
found=$(grep -rliE 'superpowers|test-reminder' "$ROOT/skills/setup-repo/template")
[ -z "$found" ] && ok "la plantilla no nombra superpowers ni test-reminder" || bad "la plantilla nombra superpowers o test-reminder en: $found"

# La rama base se resuelve igual en los cuatro scripts que la necesitan: la función es la misma.
fn() { sed -n "/^$2() {\$/,/^}\$/p" "$1" 2>/dev/null; }
first=$(fn "$ROOT/skills/review-branch/revision.sh" resolve_base)
for f in merge-branch/merge.sh contract-first/contrato.sh run-retro/retro.sh; do
  [ -n "$first" ] && [ "$(fn "$ROOT/skills/$f" resolve_base)" = "$first" ] && ok "$f: resolve_base es la de revision.sh" || bad "$f: resolve_base no es la de revision.sh (o falta)"
done
first=$(fn "$ROOT/skills/review-branch/revision.sh" branch_start)
for f in contract-first/contrato.sh run-retro/retro.sh; do
  [ -n "$first" ] && [ "$(fn "$ROOT/skills/$f" branch_start)" = "$first" ] && ok "$f: branch_start es la de revision.sh" || bad "$f: branch_start no es la de revision.sh (o falta)"
done

while IFS= read -r f; do
  name=${f#"$ROOT/"}
  # Un molde de piezas/ lleva texto entre < > por completar: se lee como queda con un comando en cada hueco.
  case "$name" in */piezas/*) fill='s/<[^<>]*>/true/g' ;; *) fill='' ;; esac
  sed "$fill" "$f" | bash -n 2>/dev/null && ok "$name: bash lo puede leer" || bad "$name: error de sintaxis"
  # tr y no grep: en Windows, grep descarta los retornos de carro antes de buscar.
  [ "$(tr -cd '\r' < "$f" | wc -c)" -eq 0 ] && ok "$name: finales de línea LF" || bad "$name: tiene finales CRLF"
done < <(find "$ROOT/skills" "$ROOT/tests" -name '*.sh' | sort)

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails pruebas fallaron."; exit 1; fi
