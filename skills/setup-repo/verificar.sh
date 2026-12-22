#!/usr/bin/env bash
# verificar.sh: checks an installation made by the setup-repo skill.
# Run it from inside the target repo, before committing: bash "<skill folder>/verificar.sh"
#
# Contract:
# - Exit: 0 when no check fails, 1 otherwise. One line per check: PASS, FAIL or NO CORRIDO
#   (the check could not run here), then the detail of each failure and a summary line.
# - Writes: nothing in the repo. It creates two empty git repos in a temporary folder to see
#   what guard-git.sh answers on the main branch and on another one, and what
#   test-reminder.sh answers to an edit of a code file, and deletes them.
# - "Nothing was lost" compares with HEAD: for each file the repo already had there, every
#   non-blank line must still be in the file (for settings.json, every key and string).
# - Limits: once the installation is committed, HEAD is the installation and that comparison
#   finds nothing. A file that existed but was never committed has nothing to compare with.
#   The JSON check needs node or python; without them it reports NO CORRIDO.

here=$(cd "$(dirname "$0")" && pwd)
template="$here/template"
root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "FAIL        No es un repositorio git."; exit 1; }
cd "$root" || exit 1

npass=0; nfail=0; nskip=0
detail() { [ -n "$1" ] && printf '%s\n' "$1" | sed -e '/^$/d' -e 's/^/            /'; }
PASS() { echo "PASS        $1"; npass=$((npass + 1)); }
FAIL() { echo "FAIL        $1"; detail "${2:-}"; nfail=$((nfail + 1)); }
SKIP() { echo "NO CORRIDO  $1"; nskip=$((nskip + 1)); }

SCRIPTS=".claude/hooks/session-start.sh .claude/hooks/guard-git.sh .claude/hooks/test-reminder.sh .claude/agent-workflow/check-docs.sh"

# The keys and strings of a JSON text, one per line, as they are written.
tokens() { tr -d '\r' | grep -oE '"([^"\\]|\\.)*"' | LC_ALL=C sort -u; }
# The non-blank lines of a text, one of each.
lines() { tr -d '\r' | grep -v '^[[:space:]]*$' | LC_ALL=C sort -u; }
# absent <sorted list> <sorted list>: what is in the first and not in the second.
absent() { LC_ALL=C comm -23 <(printf '%s\n' "$1") <(printf '%s\n' "$2"); }

# --- 1. Nothing left to fill in ---
found=""
for f in CLAUDE.md docs/README.md docs/estado.md docs/decisiones.md; do
  if [ ! -f "$f" ]; then found+="$f: no existe"$'\n'; continue; fi
  m=$(sed 's/<archivo>//g' "$f" | grep -n '<[^>]*>' | sed "s|^|$f:|")
  [ -n "$m" ] && found+="$m"$'\n'
done
if [ -z "$found" ]; then PASS "No queda texto entre < > por completar en CLAUDE.md ni en docs/"
else FAIL "Queda texto entre < > por completar o faltan archivos" "$(printf '%s' "$found" | head -20)"; fi

# --- 2 and 3. The scripts ---
found=""; crlf=""
for f in $SCRIPTS; do
  if [ ! -f "$f" ]; then found+="$f: no existe"$'\n'; continue; fi
  err=$(bash -n "$f" 2>&1) || found+="$f: $err"$'\n'
  # Count the carriage returns with tr: on Windows, grep drops them before matching.
  [ "$(tr -cd '\r' < "$f" | wc -c)" -gt 0 ] && crlf+="$f"$'\n'
done
if [ -z "$found" ]; then PASS "Los cuatro scripts existen y bash los puede leer"
else FAIL "Falta un script o tiene un error de sintaxis" "$found"; fi
if [ -z "$crlf" ]; then PASS "Los scripts tienen finales de línea LF"
else FAIL "Scripts con finales de línea CRLF (bash falla en Windows): convertirlos a LF" "$crlf"; fi

# --- 4 and 5. settings.json ---
settings=.claude/settings.json
json_valid() {  # 0 valid, 1 not valid, 2 nothing to check it with
  local py
  if node -e "" 2>/dev/null; then
    node -e "JSON.parse(require('fs').readFileSync(process.argv[1], 'utf8'))" "$1" 2>/dev/null
    return
  fi
  for py in python python3; do
    if "$py" -c "" 2>/dev/null; then
      "$py" -c "import json, sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$1" 2>/dev/null
      return
    fi
  done
  return 2
}
if [ ! -f "$settings" ]; then
  FAIL "$settings no existe"
else
  json_valid "$settings"
  case $? in
    0) PASS "$settings es JSON válido" ;;
    2) SKIP "$settings es JSON válido: no hay node ni python para comprobarlo" ;;
    *) FAIL "$settings no es JSON válido" ;;
  esac
  missing=$(absent "$(tokens < "$template/.claude/settings.json")" "$(tokens < "$settings")")
  if [ -z "$missing" ]; then PASS "$settings tiene las reglas, los hooks y los plugins de la plantilla"
  else FAIL "A $settings le falta esto de la plantilla" "$missing"; fi
fi

# --- 6 and 7. The main branch and the guard ---
main_of() { [ -f "$1" ] && sed -n 's/^MAIN=//p' "$1" | head -1; }
m1=$(main_of .claude/hooks/session-start.sh)
m2=$(main_of .claude/hooks/guard-git.sh)
m3=$(main_of .claude/hooks/test-reminder.sh)
if [ -n "$m1" ] && [ "$m1" = "$m2" ] && [ "$m1" = "$m3" ]; then PASS "Los tres hooks usan la misma rama principal: $m1"
else FAIL "Los hooks no coinciden en la rama principal (MAIN=)" "session-start.sh: ${m1:-sin MAIN}"$'\n'"guard-git.sh: ${m2:-sin MAIN}"$'\n'"test-reminder.sh: ${m3:-sin MAIN}"; fi

if [ -f .claude/hooks/guard-git.sh ] && [ -n "$m2" ]; then
  guard="$root/.claude/hooks/guard-git.sh"
  t=$(mktemp -d)
  git init -q "$t/principal" && git -C "$t/principal" symbolic-ref HEAD "refs/heads/$m2"
  git init -q "$t/otra" && git -C "$t/otra" symbolic-ref HEAD refs/heads/chore/prueba
  answer() { (cd "$1" && printf '%s' "$2" | bash "$guard" >/dev/null 2>&1); echo $?; }
  a=$(answer "$t/principal" '{"tool_input":{"command":"git commit -m x"}}')
  b=$(answer "$t/otra" '{"tool_input":{"command":"git commit -m x"}}')
  c=$(answer "$t/otra" '{"tool_input":{"command":"git commit --no-verify -m x"}}')
  rm -rf "$t"
  if [ "$a" = 2 ] && [ "$b" = 0 ] && [ "$c" = 2 ]; then
    PASS "guard-git.sh bloquea el commit en $m2 y --no-verify, y deja commitear en otra rama"
  else
    FAIL "guard-git.sh no responde lo esperado" "commit en $m2: código $a (se espera 2)"$'\n'"commit en otra rama: código $b (se espera 0)"$'\n'"commit --no-verify: código $c (se espera 2)"
  fi
else
  FAIL "guard-git.sh no se pudo probar: falta el script o su línea MAIN="
fi

# The reminder: an edit of a code file on a branch without tests gets the reminder, and exit 0.
if [ -f .claude/hooks/test-reminder.sh ]; then
  reminder="$root/.claude/hooks/test-reminder.sh"
  t=$(mktemp -d)
  git init -q "$t/r" && git -C "$t/r" symbolic-ref HEAD refs/heads/feat/prueba && mkdir -p "$t/r/src"
  said=$(cd "$t/r" && printf '%s' '{"session_id":"verificar","tool_name":"Edit","tool_input":{"file_path":"src/prueba.js"}}' | bash "$reminder" 2>&1); a=$?
  rm -rf "$t"
  case "$said" in *'"additionalContext"'*) b=si ;; *) b=no ;; esac
  if [ "$a" = 0 ] && [ "$b" = si ]; then
    PASS "test-reminder.sh avisa sin bloquear cuando se edita código en una rama sin tests cambiados"
  else
    FAIL "test-reminder.sh no responde lo esperado" "código $a (se espera 0)"$'\n'"aviso en la salida: $b (se espera si)"
  fi
else
  FAIL "test-reminder.sh no se pudo probar: falta el script"
fi

# --- 8. The session index ---
if [ -f .claude/hooks/session-start.sh ] && bash .claude/hooks/session-start.sh --indice >/dev/null 2>&1; then
  PASS "session-start.sh --indice termina sin error"
else
  FAIL "session-start.sh --indice no termina con código 0"
fi

# --- 9. docs/ ---
if [ -f .claude/agent-workflow/check-docs.sh ]; then
  if found=$(bash .claude/agent-workflow/check-docs.sh 2>&1); then PASS "check-docs.sh: docs/ sin problemas"
  else FAIL "check-docs.sh encontró problemas en docs/" "$found"; fi
else
  FAIL "check-docs.sh no se pudo correr: no existe"
fi

# --- 10. Base copy of the template ---
base=.claude/agent-workflow/CLAUDE.md.base
version=.claude/agent-workflow/version
found=""
if [ ! -f "$base" ]; then found+="$base: no existe"$'\n'
elif ! diff -q <(tr -d '\r' < "$base") <(tr -d '\r' < "$template/CLAUDE.md.template") >/dev/null; then
  found+="$base: no es igual a la plantilla de esta versión del plugin"$'\n'
fi
if [ ! -f "$version" ]; then found+="$version: no existe"$'\n'
elif [ "$(tr -d '\r\n' < "$version")" != "$(tr -d '\r\n' < "$template/$version")" ]; then
  found+="$version: dice $(tr -d '\r\n' < "$version") y la plantilla es $(tr -d '\r\n' < "$template/$version")"$'\n'
fi
if [ -z "$found" ]; then PASS "Copia base de la plantilla y versión guardadas ($(tr -d '\r\n' < "$version"))"
else FAIL "Falta la copia base de la plantilla o su versión, o no coinciden con el plugin" "$found"; fi

# --- 11. Nothing the repo already had was lost ---
if git rev-parse --verify -q HEAD >/dev/null; then
  compared=""; lost=""
  for f in CLAUDE.md .gitignore .gitattributes docs/README.md docs/especificacion.md docs/estado.md docs/decisiones.md; do
    git cat-file -e "HEAD:$f" 2>/dev/null || continue
    compared+=" $f"
    gone=$(absent "$(git show "HEAD:$f" | lines)" "$([ -f "$f" ] && lines < "$f")")
    [ -n "$gone" ] && lost+=$(printf '%s\n' "$gone" | sed "s|^|$f: |")$'\n'
  done
  if git cat-file -e "HEAD:$settings" 2>/dev/null; then
    compared+=" $settings"
    gone=$(absent "$(git show "HEAD:$settings" | tokens)" "$([ -f "$settings" ] && tokens < "$settings")")
    [ -n "$gone" ] && lost+=$(printf '%s\n' "$gone" | sed "s|^|$settings: |")$'\n'
  fi
  if [ -z "$compared" ]; then PASS "No se perdió nada: ningún destino existía en HEAD"
  elif [ -z "$lost" ]; then PASS "No se perdió nada de lo que había en HEAD:$compared"
  else FAIL "Estas líneas estaban en HEAD y ya no están (restaurarlas, o decir cuáles pidió quitar el usuario)" "$lost"; fi
else
  PASS "No se perdió nada: el repo no tenía commits"
fi

echo "verificar: $npass PASS, $nfail FAIL, $nskip NO CORRIDO"
[ "$nfail" -eq 0 ]
