#!/usr/bin/env bash
# probar-piezas.sh: tries scripts/check.sh and .claude/hooks/on-stop.sh in a clean copy of the repo.
# Run it from inside the target repo:
#   bash "<skill folder>/probar-piezas.sh" --romper '<command that breaks a test>'
#
# Contract:
# - The clean copy has what git tracks and what it would track, as it is now, committed or not. It
#   has nothing git ignores: no .env, no installed dependencies. A check that leans on those fails
#   here, as it would in the cloud and in CI.
# - Three checks, one line each (PASS or FAIL): check.sh ends with 0; the hook, as in a cloud
#   session, lets Claude stop; after --romper runs in the copy, the hook sends Claude back (2).
# - Exit: 0 when the three pass; 1 when one fails or a piece is missing; 5 wrong usage.
# - Writes: nothing in the repo. The copy is a temporary folder that is deleted, and /tmp/check.log
#   and /tmp/check.tries, which are the hook's, are deleted too. check.sh runs for real, on this
#   machine: it installs what it installs.
# - Limits: this machine is not Ubuntu unless it is. What passes here can fail there.

[ "${1:-}" = "--romper" ] && [ -n "${2:-}" ] && [ $# -eq 2 ] || {
  echo "Uso: probar-piezas.sh --romper '<comando que rompe un test, corrido en la copia>'"; exit 5; }
break_it=$2
root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "No es un repositorio git."; exit 1; }
cd "$root" || exit 1
for f in scripts/check.sh .claude/hooks/on-stop.sh; do
  [ -f "$f" ] || { echo "FAIL        falta $f"; exit 1; }
done

work=$(mktemp -d)
trap 'rm -rf "$work"; rm -f /tmp/check.log /tmp/check.tries' EXIT
copy="$work/copia"
mkdir -p "$copy"
# Tracked files deleted from the working tree are listed too: tar skips them with a warning.
git ls-files -co --exclude-standard -z | tar --null --ignore-failed-read -cf - -T - 2>/dev/null | tar -xf - -C "$copy"
git init -q "$copy" && git -C "$copy" add -A 2>/dev/null &&
  git -C "$copy" -c user.name=prueba -c user.email=prueba@example.com commit -q --no-verify -m copia

nfail=0
report() {  # report <0 or 1> <what> [file with the output]
  if [ "$1" -eq 0 ]; then echo "PASS        $2"; return; fi
  echo "FAIL        $2"; nfail=$((nfail + 1))
  [ -n "${3:-}" ] && tail -n 30 "$3" | sed 's/^/            /'
}
stop() { rm -f /tmp/check.tries; CLAUDE_CODE_REMOTE=true CLAUDE_PROJECT_DIR="$copy" bash "$copy/.claude/hooks/on-stop.sh" > "$work/hook" 2>&1 < /dev/null; }

start=$SECONDS
(cd "$copy" && bash scripts/check.sh) > "$work/check" 2>&1 < /dev/null; code=$?
report "$((code != 0))" "check.sh termina con 0 en una copia limpia (salió con $code, $((SECONDS - start)) s con la instalación)" "$work/check"
if [ "$code" -ne 0 ]; then echo "Los otros dos no se corrieron: dependen de este."; exit 1; fi

start=$SECONDS
stop; code=$?
report "$((code != 0))" "on-stop.sh deja terminar con todo en verde (salió con $code, $((SECONDS - start)) s)" "$work/hook"

(cd "$copy" && bash -c "$break_it") > "$work/romper" 2>&1 || { report 1 "con el test roto: el comando de --romper falló" "$work/romper"; exit 1; }
stop; code=$?
report "$((code != 2))" "con el test roto, on-stop.sh devuelve a Claude al trabajo (salió con $code, se espera 2)" "$work/hook"
[ "$nfail" -eq 0 ]
