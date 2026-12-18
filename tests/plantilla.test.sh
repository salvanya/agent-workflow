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

while IFS= read -r f; do
  name=${f#"$ROOT/"}
  bash -n "$f" 2>/dev/null && ok "$name: bash lo puede leer" || bad "$name: error de sintaxis"
  # tr y no grep: en Windows, grep descarta los retornos de carro antes de buscar.
  [ "$(tr -cd '\r' < "$f" | wc -c)" -eq 0 ] && ok "$name: finales de línea LF" || bad "$name: tiene finales CRLF"
done < <(find "$ROOT/skills" "$ROOT/tests" -name '*.sh' | sort)

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails pruebas fallaron."; exit 1; fi
