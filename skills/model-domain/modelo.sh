#!/usr/bin/env bash
# modelo.sh: creates docs/modelo.md, says what it holds and checks that it has the form its
# readers rely on. It reads text: it does not know whether a rule is true.
# Run it from inside the project.
#
#   modelo.sh [estado]    what the model holds. Writes nothing.
#   modelo.sh crear       creates docs/modelo.md from the skeleton. Never overwrites.
#   modelo.sh comprobar   checks the form of docs/modelo.md. Writes nothing.
#
# Contract:
# - The model has six sections, each a table: "Hechos" (Hecho | Qué pasó | Contexto | Origen),
#   "Términos" (Término | Contexto | Qué significa ahí | No confundir con | Origen), "Contextos"
#   (Contexto | De qué se ocupa | Reglas propias | Qué recibe de otros), "Reglas" (Código | Regla |
#   Datos que abarca | Contexto | Origen | Confirmó), "Preguntas abiertas" (Pregunta | A quién |
#   Qué frena) and "Historial" (Fecha | Cambio | Quién). A cell cannot hold a `|`. What is inside
#   a code fence is not read.
# - estado prints `modelo: no hay docs/modelo.md`, or `modelo: docs/modelo.md, N hechos, N
#   significados, N contextos, N reglas (N sin confirmar), N preguntas abiertas`, then
#   `contextos: a, b`, `siguiente regla: R-nn` (one more than the highest code the
#   file has or had in any committed version: a code is never reused), one
#   `sin confirmar: file:line: R-nn: rule` per rule marked (inferido) and one
#   `pregunta abierta: file:line: question (whom)` per open question.
# - crear prints `creado:`, `índice:` (whether docs/README.md names `modelo.md`), `fecha:`
#   (today) and `quién:` (git user.name).
# - comprobar prints `problema: file:line: text` and `aviso: file:line: text` lines and a last
#   line `comprobado: file, <the counts of estado>, N problemas, N avisos`.
#   Problems: a missing section; "Hechos", "Contextos" or "Historial" with no rows; neither a
#   rule nor a term; a row with fewer columns than its table; an example text (`<...>`) left in
#   a row; a fact or a term without Origen; a term without a meaning, or with two meanings in
#   one context; a context named in another table that is not in "Contextos"; a context twice;
#   "Reglas propias" empty or not starting with sí or no; a context that says no and owns a
#   rule; a rule whose code is not R-nn or is repeated, that is not written with "nunca" or
#   "siempre", or that lacks Datos que abarca, Origen or Confirmó; a Confirmó that is neither
#   (inferido) nor a name with a date; an open question without A quién; a date of "Historial"
#   that is not yyyy-mm-dd.
#   Warnings: a rule marked (inferido); a fact named like a create, update or delete; a context
#   that says sí and owns no rule; a term that is not in the glossary of docs/especificacion.md
#   (lines `**Term**:`), when that file exists.
# - Exit: 0 done (comprobar: no problems); 1 comprobar found problems; 2 the model exists
#   already (crear) or does not exist (comprobar); 5 wrong usage.

usage() {
  echo "Uso: modelo.sh [estado] | crear | comprobar (desde adentro del proyecto)"
  exit 5
}
cmd=${1:-estado}
case "$cmd" in
  estado | crear | comprobar) [ $# -le 1 ] || usage ;;
  *) usage ;;
esac

skel="$(cd "$(dirname "$0")" && pwd)/esqueleto.md"
git=1
root=$(git rev-parse --show-toplevel 2>/dev/null) || { root=$(pwd); git=0; }
cd "$root" || exit 1
file=docs/modelo.md

if [ "$cmd" = crear ]; then
  if [ -e "$file" ]; then
    echo "ya existe $file: no se toca"
    exit 2
  fi
  mkdir -p docs && cp "$skel" "$file" || exit 1
  echo "creado: $file"
  if [ ! -f docs/README.md ]; then echo "índice: no hay docs/README.md"
  elif grep -qF '`modelo.md`' docs/README.md; then echo 'índice: docs/README.md ya nombra `modelo.md`'
  else echo 'índice: docs/README.md no nombra `modelo.md`'; fi
  echo "fecha: $(date +%F)"
  who=""; [ "$git" = 1 ] && who=$(git config user.name)
  echo "quién: ${who:-no se sabe}"
  exit 0
fi

if [ ! -f "$file" ]; then
  if [ "$cmd" = estado ]; then echo "modelo: no hay $file"; exit 0; fi
  echo "no hay $file"
  exit 2
fi

# The highest rule code of the committed versions: a rule that was removed keeps its code.
used=0
if [ "$cmd" = estado ] && [ "$git" = 1 ] && git rev-parse -q --verify HEAD >/dev/null 2>&1; then
  used=$(git log --format="%H:$file" -- "$file" | git cat-file --batch 2>/dev/null | awk '
    /^[ \t]*\|[ \t]*R-[0-9]+[ \t]*\|/ { split($0, c, "|"); gsub(/[^0-9]/, "", c[2]); if (c[2] + 0 > m) m = c[2] + 0 }
    END { print m + 0 }')
fi

gloss=""; [ -f docs/especificacion.md ] && gloss=docs/especificacion.md

tr -d '\r' < "$file" | awk -v file="$file" -v mode="$cmd" -v gloss="$gloss" -v maxrule="$used" '
  function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
  function plural(n, one, many) { return n " " (n == 1 ? one : many) }
  function problem(ln, text) { problems++; if (mode == "comprobar") print "problema: " file (ln ? ":" ln : "") ": " text }
  function warn(ln, text) { warns++; if (mode == "comprobar") print "aviso: " file (ln ? ":" ln : "") ": " text }
  function hasdate(s) { return s ~ /[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ }
  # usectx: a row of another table names a context; it is checked at the end.
  function usectx(name, ln) { if (name != "") { nuse++; usename[nuse] = name; useline[nuse] = ln } }
  function counts() {
    return plural(nfacts + 0, "hecho", "hechos") ", " plural(nterms + 0, "significado", "significados") ", " plural(nctx + 0, "contexto", "contextos") ", " plural(nrules + 0, "regla", "reglas") " (" (nopen + 0) " sin confirmar), " plural(nquestions + 0, "pregunta abierta", "preguntas abiertas")
  }
  BEGIN {
    nneed = split("Hechos|Términos|Contextos|Reglas|Preguntas abiertas|Historial", need, "|")
    split("4|5|4|6|3|3", width, "|")
    split("Hecho|Término|Contexto|Código|Pregunta|Fecha", first, "|")
    for (i = 1; i <= nneed; i++) { cols[need[i]] = width[i]; head[need[i]] = first[i] }
    if (gloss != "") {
      hasgloss = 1
      while ((getline l < gloss) > 0) {
        sub(/\r$/, "", l)
        if (match(l, /^\*\*[^*]+\*\*/)) inglossary[tolower(substr(l, 3, RLENGTH - 4))] = 1
      }
    }
  }
  /^[ \t]*```/ { fence = !fence; next }
  fence { next }
  /^## / { sec = trim(substr($0, 4)); seen[sec] = 1; secline[sec] = NR; next }
  !(sec in cols) || !/^[ \t]*\|/ { next }
  {
    row = trim($0)
    n = split(row, c, "|")
    ncol = (substr(row, length(row)) == "|") ? n - 2 : n - 1
    for (i = 1; i <= 6; i++) v[i] = (i <= ncol) ? trim(c[i + 1]) : ""
    if (v[1] == head[sec] || v[1] ~ /^:?-+:?$/) next
    rows[sec]++
    if (row ~ /<[^ <>][^<>]*>/) { problem(NR, "quedó un texto de ejemplo"); next }
    if (ncol < cols[sec]) { problem(NR, "la fila tiene " ncol " columnas y \"" sec "\" lleva " cols[sec]); next }
  }
  sec == "Hechos" {
    nfacts++
    if (v[4] == "") problem(NR, "el hecho \"" v[1] "\" no dice su origen")
    usectx(v[3], NR)
    if (tolower(v[1]) ~ /(cread[oa]s?|actualizad[oa]s?|modificad[oa]s?|eliminad[oa]s?|borrad[oa]s?|created|updated|deleted|changed)$/)
      warn(NR, "el hecho \"" v[1] "\" tiene nombre de alta, baja o modificación: ¿qué pasó para el negocio?")
    next
  }
  sec == "Términos" {
    nterms++
    if (v[3] == "") problem(NR, "el término \"" v[1] "\" no dice qué significa en " v[2])
    if (v[5] == "") problem(NR, "el término \"" v[1] "\" no dice su origen")
    if ((v[1], v[2]) in termctx) problem(NR, "el término \"" v[1] "\" tiene dos significados en " v[2])
    termctx[v[1], v[2]] = 1
    usectx(v[2], NR)
    if (!(v[1] in termline)) { ndistinct++; termname[ndistinct] = v[1]; termline[v[1]] = NR }
    next
  }
  sec == "Contextos" {
    nctx++
    if (v[1] in ctxline) problem(NR, "el contexto \"" v[1] "\" está dos veces")
    else { ctxline[v[1]] = NR; ctxname[nctx] = v[1] }
    low = tolower(v[3])
    if (v[3] == "") problem(NR, "el contexto \"" v[1] "\" no dice si tiene reglas propias")
    else if (low ~ /^s(í|i)([^a-z]|$)/) ctxrules[v[1]] = "sí"
    else if (low ~ /^no([^a-z]|$)/) ctxrules[v[1]] = "no"
    else problem(NR, "\"Reglas propias\" de \"" v[1] "\" no empieza con sí ni con no")
    next
  }
  sec == "Reglas" {
    nrules++
    code = v[1]
    if (code !~ /^R-[0-9][0-9]+$/) problem(NR, "el código \"" code "\" no está escrito como R-01")
    else {
      if (code in ruleline) problem(NR, "el código " code " está dos veces")
      ruleline[code] = NR
      num = substr(code, 3) + 0; if (num > maxrule) maxrule = num
    }
    if (tolower(v[2]) !~ /(^|[^a-z])(nunca|siempre)([^a-z]|$)/) problem(NR, "la regla " code " no está escrita con \"nunca\" ni con \"siempre\"")
    if (v[3] == "") problem(NR, "la regla " code " no dice qué datos abarca")
    if (v[5] == "") problem(NR, "la regla " code " no dice su origen")
    if (v[6] == "") problem(NR, "la regla " code " no dice quién la confirmó: va un nombre con su fecha o (inferido)")
    else if (index(v[6], "(inferido)")) {
      nopen++; openline[nopen] = NR; opentext[nopen] = code ": " v[2]
      warn(NR, "la regla " code " está sin confirmar")
    }
    else if (!hasdate(v[6])) problem(NR, "la confirmación de la regla " code " no tiene una fecha aaaa-mm-dd")
    usectx(v[4], NR)
    if (v[4] != "" && !(v[4] in ownsrule)) ownsrule[v[4]] = code
    next
  }
  sec == "Preguntas abiertas" {
    nquestions++; qline[nquestions] = NR; qtext[nquestions] = v[1] (v[2] != "" ? " (" v[2] ")" : "")
    if (v[2] == "") problem(NR, "la pregunta abierta no dice a quién va")
    next
  }
  sec == "Historial" {
    nhistory++
    if (v[1] !~ /^[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]$/) problem(NR, "la fecha \"" v[1] "\" no está escrita como aaaa-mm-dd")
    next
  }
  END {
    for (i = 1; i <= nneed; i++) if (!(need[i] in seen)) problem(0, "falta la sección \"" need[i] "\"")
    if (("Hechos" in seen) && !rows["Hechos"]) problem(secline["Hechos"], "\"Hechos\" no tiene ninguna fila")
    if (("Contextos" in seen) && !rows["Contextos"]) problem(secline["Contextos"], "\"Contextos\" no tiene ninguna fila")
    if (("Reglas" in seen) && ("Términos" in seen) && !rows["Reglas"] && !rows["Términos"]) problem(secline["Reglas"], "no tiene ninguna regla ni ningún término: sin eso no hay qué modelar")
    if (("Historial" in seen) && !rows["Historial"]) problem(secline["Historial"], "\"Historial\" no tiene ninguna fila")
    if (rows["Contextos"]) for (i = 1; i <= nuse; i++) if (!(usename[i] in ctxline) && !(usename[i] in told)) { problem(useline[i], "el contexto \"" usename[i] "\" no está en \"Contextos\""); told[usename[i]] = 1 }
    for (i = 1; i <= nctx; i++) {
      name = ctxname[i]; if (name == "") continue
      if (ctxrules[name] == "no" && (name in ownsrule)) problem(ctxline[name], "el contexto \"" name "\" dice que no tiene reglas propias y la regla " ownsrule[name] " es suya")
      if (ctxrules[name] == "sí" && !(name in ownsrule)) warn(ctxline[name], "el contexto \"" name "\" dice que tiene reglas propias y no hay ninguna regla suya")
    }
    if (hasgloss) for (i = 1; i <= ndistinct; i++) if (!(tolower(termname[i]) in inglossary)) warn(termline[termname[i]], "el término \"" termname[i] "\" no está en el glosario de " gloss)
    if (mode == "estado") {
      print "modelo: " file ", " counts()
      list = ""; for (i = 1; i <= nctx; i++) if (ctxname[i] != "") list = list (list == "" ? "" : ", ") ctxname[i]
      print "contextos: " (list == "" ? "ninguno" : list)
      printf "siguiente regla: R-%02d\n", maxrule + 1
      for (i = 1; i <= nopen; i++) print "sin confirmar: " file ":" openline[i] ": " opentext[i]
      for (i = 1; i <= nquestions; i++) print "pregunta abierta: " file ":" qline[i] ": " qtext[i]
      exit 0
    }
    print "comprobado: " file ", " counts() ", " plural(problems + 0, "problema", "problemas") ", " plural(warns + 0, "aviso", "avisos")
    exit (problems > 0)
  }'
