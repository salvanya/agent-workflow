#!/usr/bin/env bash
# scripts/check.sh: every check that has to pass before a pull request.
# The same command for a person, for the Stop hook of a cloud session and for CI.
#
# Contract:
# - Runs on Ubuntu from a fresh clone: installs and starts what it needs, only when it is missing.
# - Runs every check even when one fails, ends with the list of the ones that failed, and exits
#   with 1. Exit 0: all of them passed.
# - Keep it around two minutes: it runs every time Claude ends its turn. What takes longer goes
#   only in .github/workflows/checks.yml.
cd "$(dirname "$0")/.." || exit 1

failed=()
run() {  # run NAME COMMAND...
  local name=$1; shift
  echo "== $name"
  "$@" < /dev/null || failed+=("$name")
}

<instalar dependencias, solo si faltan> || { echo "No se pudieron instalar las dependencias."; exit 1; }
<levantar los servicios que los tests necesitan, solo si no están andando>

run "tests" <comando de tests>
run "lint" <comando de lint>
run "tipos" <comando de chequeo de tipos>
run "docs" bash .claude/agent-workflow/check-docs.sh

echo
if [ "${#failed[@]}" -gt 0 ]; then
  echo "Falló:"
  printf '  %s\n' "${failed[@]}"
  exit 1
fi
echo "Todo pasó."
