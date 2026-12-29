#!/usr/bin/env bash
# runbook.sh: creates a runbook in docs/runbooks/, lists the ones the project has and checks
# that a written one has the form its readers rely on.
# Run it from inside the project.
#
#   runbook.sh [lista]             the runbooks, each with its state, steps and dates. Writes nothing.
#   runbook.sh nuevo <nombre>      creates docs/runbooks/<nombre>.md from the skeleton. Never overwrites.
#   runbook.sh comprobar <nombre>  checks the form of that runbook. Writes nothing.
#
# Contract:
# - <nombre>: lowercase letters, digits and hyphens, at most 40 characters.
# - nuevo prints `creado:`, `índice:` (whether docs/README.md names the folder `runbooks/`),
#   `fecha:` (today), `quién:` (git user.name) and `otros:` (the other runbooks).
# - lista prints `runbooks: N` and one line per runbook:
#   `file: state, N pasos, última corrida real <date>, última prueba de huecos <date>`.
# - comprobar prints `problema: file:line: text` and `aviso: file:line: text` lines and a last
#   line `comprobado: file, N pasos (N fijos, N decisiones), N controles humanos, N problemas,
#   N avisos`.
#   Problems: a missing section; a state that is not borrador, probado or retirado; probado with
#   no date of a real run; an example text (`<...>`) left in the header or in the name of a step;
#   no steps, or a step out of order; a step without Tipo, Qué se hace or Comprobación; a
#   decision without Por defecto; a row of "Dónde se traba" without a date.
#   A field may carry `(inferido)` before its colon (`- Si falla (inferido): ...`).
#   Warnings: a step that publishes or deletes with no Control humano; a step without Si falla;
#   no date of a gap test; a line that looks like a copied credential (its value is not printed).
# - Exit: 0 done (comprobar: no problems); 1 comprobar found problems; 2 the runbook exists
#   already (nuevo) or does not exist (comprobar); 5 wrong usage.

usage() {
  echo "Uso: runbook.sh [lista] | nuevo <nombre> | comprobar <nombre> (desde adentro del proyecto)"
  echo "El nombre lleva minúsculas, números y guiones, hasta 40 caracteres."
  exit 5
}
cmd=${1:-lista}
case "$cmd" in
  lista) [ $# -le 1 ] || usage ;;
  nuevo | comprobar)
    [ $# -eq 2 ] || usage
    printf '%s' "$2" | grep -Eq '^[a-z0-9][a-z0-9-]{0,39}$' || usage ;;
  *) usage ;;
esac

skel="$(cd "$(dirname "$0")" && pwd)/esqueleto.md"
git=1
root=$(git rev-parse --show-toplevel 2>/dev/null) || { root=$(pwd); git=0; }
cd "$root" || exit 1
dir=docs/runbooks

# field <file> <name>: the value of the `- name:` line of the header (before the first section).
field() {
  tr -d '\r' < "$1" | awk -v name="- $2:" '
    /^## / { exit }
    index($0, name) == 1 { v = substr($0, length(name) + 1); gsub(/^[ \t]+|[ \t]+$/, "", v); print v; exit }'
}
date_of() { printf '%s' "$1" | grep -Eo '[0-9]{4}-[0-9]{2}-[0-9]{2}' | head -1; }
steps_of() {
  tr -d '\r' < "$1" | awk '
    /^[ \t]*```/ { fence = !fence; next }
    fence { next }
    /^## / { inside = ($0 ~ /^## Pasos[ \t]*$/) }
    inside && /^### [0-9]+\. / { n++ }
    END { print n + 0 }'
}

if [ "$cmd" = lista ]; then
  n=0; lines=""
  for f in "$dir"/*.md; do
    [ -f "$f" ] || continue
    n=$((n + 1))
    real=$(date_of "$(field "$f" "Última corrida real")"); test=$(date_of "$(field "$f" "Última prueba de huecos")")
    state=$(field "$f" "Estado")
    lines="$lines$f: ${state:-sin estado}, $(steps_of "$f") pasos, última corrida real ${real:-sin fecha}, última prueba de huecos ${test:-sin fecha}
"
  done
  echo "runbooks: $n"
  printf '%s' "$lines"
  exit 0
fi

file="$dir/$2.md"

if [ "$cmd" = nuevo ]; then
  if [ -e "$file" ]; then
    echo "ya existe $file: no se toca"
    exit 2
  fi
  others=$(for f in "$dir"/*.md; do [ -f "$f" ] && basename "$f" .md; done | sort | tr '\n' ',' | sed 's/,$//; s/,/, /g')
  mkdir -p "$dir" && cp "$skel" "$file" || exit 1
  echo "creado: $file"
  if [ ! -f docs/README.md ]; then echo "índice: no hay docs/README.md"
  elif grep -qF '`runbooks/' docs/README.md; then echo 'índice: docs/README.md ya nombra `runbooks/`'
  else echo 'índice: docs/README.md no nombra `runbooks/`'; fi
  echo "fecha: $(date +%F)"
  who=""; [ "$git" = 1 ] && who=$(git config user.name)
  echo "quién: ${who:-no se sabe}"
  echo "otros: ${others:-ninguno}"
  exit 0
fi

if [ ! -f "$file" ]; then
  echo "no hay $file"
  exit 2
fi

tr -d '\r' < "$file" | awk -v file="$file" '
  function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
  function plural(n, one, many) { return n " " (n == 1 ? one : many) }
  function problem(ln, text) { print "problema: " file (ln ? ":" ln : "") ": " text; problems++ }
  function warn(ln, text) { print "aviso: " file (ln ? ":" ln : "") ": " text; warns++ }
  function hasdate(s) { return s ~ /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ }
  # endstep: what a finished step lacks.
  function endstep(   k) {
    if (step == "") return
    if (type == "") { if (!badtype) problem(stepline, "el paso " step " no dice Tipo") }
    else if (type == "decisión") { ndecision++; if (!val["Por defecto"]) problem(stepline, "el paso " step " es una decisión y no dice Por defecto") }
    else nfixed++
    if (!val["Qué se hace"]) problem(stepline, "el paso " step " no dice Qué se hace")
    if (!val["Comprobación"]) problem(stepline, "el paso " step " no dice Comprobación")
    if (!val["Si falla"]) warn(stepline, "el paso " step " no dice Si falla")
    if (risky != "" && !val["Control humano"]) warn(stepline, "el paso " step " publica o borra (" risky ") y no tiene Control humano")
    if (val["Control humano"]) ncontrol++
    for (k in val) delete val[k]
    step = ""; cur = ""; type = ""; badtype = 0; risky = ""
  }
  BEGIN {
    nneed = split("Para quien lo sigue|Cuándo se usa y qué hace falta|Pasos|Qué sale|Dónde se traba|Preguntas abiertas", need, "|")
    nrisk = split("git push|npm publish|gh release|gh pr merge|docker push|rm -rf|--force|drop table|delete from|terraform apply|terraform destroy|kubectl apply|kubectl delete|deploy", risk, "|")
    nfield = split("Tipo|Qué se hace|Por defecto|Comprobación|Si falla|Control humano", fields, "|")
    header = 1
  }
  {
    # A copied credential, anywhere: a known prefix, or a secret-like name given a long value.
    low = tolower($0)
    if (low ~ /(ghp_|npm_)[a-z0-9]{20,}|sk-[a-z0-9_-]{16,}|akia[0-9a-z]{12,}|xox[abp]-[a-z0-9-]{10,}/) secret = 1
    else if (match(low, /(token|password|passwd|secret|api_key|apikey|api-key|contraseña)[a-z_]*["\047 \t]*[:=]["\047 \t]*[a-z0-9_\/+.-]{16,}/) && substr(low, RSTART, RLENGTH) ~ /[0-9]/) secret = 1
    else secret = 0
    if (secret) warn(NR, "parece una credencial copiada: se nombra dónde está y quién la da, no se copia")
  }
  /^[ \t]*```/ { fence = !fence; if (step != "" && cur != "") val[cur] = 1; next }
  fence {
    if (step != "" && cur != "" && trim($0) != "") val[cur] = 1
    if (step != "" && cur == "Qué se hace" && risky == "") { low = tolower($0); for (i = 1; i <= nrisk; i++) if (index(low, risk[i])) { risky = risk[i]; break } }
    next
  }
  /^## / {
    endstep(); header = 0
    sec = trim(substr($0, 4)); seen[sec] = 1
    if (sec == "Pasos") stepsline = NR
    next
  }
  header {
    if ($0 ~ /<[^>]+>/) problem(NR, "quedó un texto de ejemplo")
    if (index($0, "- Estado:") == 1) { state = trim(substr($0, 10)); stateline = NR }
    if (index($0, "- Última corrida real:") == 1) real = $0
    if (index($0, "- Última prueba de huecos:") == 1) { gapseen = 1; if (!hasdate($0)) warn(NR, "todavía no pasó la prueba de huecos") }
    next
  }
  sec == "Pasos" && /^### / {
    endstep()
    nsteps++
    num = $2; sub(/\..*$/, "", num)
    if ($0 !~ /^### [0-9]+\. /) problem(NR, "el título del paso no es \"### " nsteps ". nombre\"")
    else if (num + 0 != nsteps) problem(NR, "el paso dice " num " y le toca " nsteps)
    if ($0 ~ /<[^>]+>/) problem(NR, "quedó un texto de ejemplo")
    step = nsteps; stepline = NR
    next
  }
  step != "" {
    isfield = 0
    for (i = 1; i <= nfield; i++) {
      tag = "- " fields[i] ":"
      if (index($0, tag) != 1) tag = "- " fields[i] " (inferido):"
      if (index($0, tag) == 1) {
        cur = fields[i]; rest = trim(substr($0, length(tag) + 1)); val[cur] = (rest != ""); isfield = 1
        if (cur == "Tipo") {
          if (rest == "fijo" || rest == "decisión") type = rest
          else if (rest != "") { problem(NR, "el tipo \"" rest "\" no es fijo ni decisión"); badtype = 1 }
        }
        break
      }
    }
    if (!isfield && cur != "" && trim($0) != "") val[cur] = 1
    if (cur == "Qué se hace" && risky == "") { low = tolower($0); for (i = 1; i <= nrisk; i++) if (index(low, risk[i])) { risky = risk[i]; break } }
    next
  }
  sec == "Dónde se traba" && /^\|/ {
    n = split($0, c, "|"); c1 = trim(c[2])
    if (c1 == "Fecha" || c1 ~ /^:?-+:?$/) next
    if (c1 !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) problem(NR, "la fecha \"" c1 "\" no está escrita como aaaa-mm-dd")
  }
  END {
    endstep()
    if (!stateline) problem(0, "falta la línea \"- Estado:\"")
    else if (state != "borrador" && state != "probado" && state != "retirado") problem(stateline, "el estado \"" state "\" no es borrador, probado ni retirado")
    else if (state == "probado" && !hasdate(real)) problem(stateline, "dice probado y \"Última corrida real\" no tiene una fecha")
    if (!gapseen) warn(0, "todavía no pasó la prueba de huecos")
    for (i = 1; i <= nneed; i++) if (!(need[i] in seen)) problem(0, "falta la sección \"" need[i] "\"")
    if (("Pasos" in seen) && nsteps == 0) problem(stepsline, "no tiene ningún paso")
    print "comprobado: " file ", " plural(nsteps + 0, "paso", "pasos") " (" plural(nfixed + 0, "fijo", "fijos") ", " plural(ndecision + 0, "decisión", "decisiones") "), " plural(ncontrol + 0, "control humano", "controles humanos") ", " plural(problems + 0, "problema", "problemas") ", " plural(warns + 0, "aviso", "avisos")
    exit (problems > 0)
  }'
