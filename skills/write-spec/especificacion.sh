#!/usr/bin/env bash
# especificacion.sh: what docs/especificacion.md already has, which CA-xx code comes next, and
# whether what was written has the form the document asks for.
# Run it from inside the project.
#
#   especificacion.sh [estado]   what is written. Writes nothing.
#   especificacion.sh crear      creates docs/especificacion.md from the skeleton. Never overwrites.
#   especificacion.sh comprobar  checks the form. Writes nothing.
#
# Contract:
# - estado prints, in this order: `archivo:`; one line per `## ` section as
#   `file:line: Title: escrita | sin escribir | propia` (sin escribir: its text is still the one of
#   the skeleton; propia: the skeleton has no such section); `falta: Title` for each section of
#   the skeleton that the file lacks; `pasos: N` and one line per step with its codes;
#   `supuestos: N` and `preguntas abiertas: N` (list items); `versión:` (last row of Historial),
#   `siguiente versión:` and `siguiente código:`.
# - The next code is one more than the highest CA-xx ever used: in the file, in every committed
#   version of it, and in the other files of the repo (a test names the criterion it proves).
#   A code inside a fenced block of the specification is an example and does not count.
# - comprobar prints `problema: file:line: text` and `aviso: file:line: text` lines and a last
#   line `comprobado: N pasos, N criterios, N problemas, N avisos`.
#   Problems: a step without criteria or with a repeated number; a title of a step not written as
#   `### Paso N: name`, or a criterion outside every step, which nothing would read; a row without its 6 columns,
#   with a malformed or repeated code, or without Dado, Cuando, Entonces or Cómo se verifica;
#   a new code that is not higher than every code used before; a file that differs from the
#   committed one with no new row in Historial.
#   Warnings: a vague word in Entonces or No debe with no number next to it; a code that the
#   committed version had and is gone; a section of the skeleton that is missing.
# - Exit: 0 done (comprobar: no problems); 1 comprobar found problems; 2 there is no
#   docs/especificacion.md (estado, comprobar) or there is one already (crear); 5 wrong usage.

cmd=${1:-estado}
case "$cmd" in estado|crear|comprobar) ;; *) cmd="" ;; esac
if [ $# -gt 1 ] || [ -z "$cmd" ]; then
  echo "Uso: especificacion.sh [estado | crear | comprobar] (desde adentro del proyecto)"
  exit 5
fi

skel="$(cd "$(dirname "$0")" && pwd)/esqueleto.md"
git=1
root=$(git rev-parse --show-toplevel 2>/dev/null) || { root=$(pwd); git=0; }
cd "$root" || exit 1
S=docs/especificacion.md

if [ "$cmd" = crear ]; then
  if [ -e "$S" ]; then
    echo "ya existe $S: no se toca"
    exit 2
  fi
  mkdir -p docs && cp "$skel" "$S" || exit 1
  echo "creado: $S"
  exit 0
fi

if [ ! -f "$S" ]; then
  echo "no hay $S"
  exit 2
fi

# codes: the number of every CA-xx of a specification read from stdin, outside fenced blocks. It also
# reads several versions one after the other, as `git cat-file --batch` prints them.
codes() {
  tr -d '\r' | awk '
    /^[0-9a-f]+ blob [0-9]+$/ { fence = 0; next }
    /^[ \t]*```/ { fence = !fence; next }
    fence { next }
    { s = $0; while (match(s, /CA-[0-9]+/)) { print substr(s, RSTART + 3, RLENGTH - 3) + 0; s = substr(s, RSTART + RLENGTH) } }'
}
# rowcodes: the same, only for the codes that head a row of a table: the criteria themselves.
rowcodes() {
  tr -d '\r' | awk '
    /^[ \t]*```/ { fence = !fence; next }
    !fence && /^\|[ \t]*CA-[0-9]+[ \t]*\|/ { split($0, f, "|"); gsub(/[^0-9]/, "", f[2]); print f[2] + 0 }'
}
# elsewhere <tree or empty>: the number of every CA-xx in the other files of the repo: those of
# that commit, or with no argument those in the folder now, tracked or new.
elsewhere() {
  if [ -n "$1" ]; then git grep -I -o -E 'CA-[0-9]+' "$1" 2>/dev/null
  else git grep --untracked -I -o -E 'CA-[0-9]+' 2>/dev/null; fi | grep -v "^${1:+$1:}$S:" | sed 's/.*CA-//'
}
# used_before: every code that a committed version of the specification, or another committed
# file, has. A code that was written and later removed is still used.
used_before() {
  [ "$git" = 1 ] || return 0
  git rev-parse -q --verify HEAD >/dev/null 2>&1 || return 0
  git log --format="%H:$S" -- "$S" | git cat-file --batch 2>/dev/null | codes
  elsewhere HEAD
}
highest() { awk '{ v = $1 + 0; if (v > m) m = v } END { print m + 0 }'; }
last_version() {
  tr -d '\r' | awk '
    /^## / { h = ($0 ~ /^## Historial[ \t]*$/) }
    h && /^\|/ { split($0, f, "|"); c = f[2]; gsub(/^[ \t]+|[ \t]+$/, "", c); if (c != "Versión" && c !~ /^:?-+:?$/) v = c }
    END { print v }'
}

changed=nuevo; headversion=""; headcodes=""; havehead=0; prior=0
if [ "$cmd" = comprobar ] && [ "$git" = 1 ] && git cat-file -e "HEAD:$S" 2>/dev/null; then
  havehead=1
  if [ "$(git show "HEAD:$S" | tr -d '\r' | cksum)" = "$(tr -d '\r' < "$S" | cksum)" ]; then changed=no; else changed=si; fi
  headversion=$(git show "HEAD:$S" | last_version)
  headcodes=$(git show "HEAD:$S" | rowcodes | sort -n -u | tr '\n' ' ')
  prior=$(used_before | highest)
fi

awk -v mode="$cmd" -v file="$S" -v changed="$changed" -v headversion="$headversion" \
    -v headcodes="$headcodes" -v havehead="$havehead" -v prior="$prior" '
  function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
  function plural(n, one, many) { return n " " (n == 1 ? one : many) }
  function code(n) { return sprintf("CA-%02d", n) }
  function problem(ln, text) { print "problema: " file (ln ? ":" ln : "") ": " text; problems++ }
  function warn(ln, text) { print "aviso: " file (ln ? ":" ln : "") ": " text; warns++ }
  function endstep() {
    if (step != "" && rowsinstep == 0 && mode == "comprobar") problem(stepline, "el paso no tiene criterios")
    step = ""
  }
  function endsec(   st) {
    endstep()
    if (sec == "") return
    if (!(sec in skelbody)) st = "propia"
    else if (sec == "Pasos") st = (nsteps > 0 ? "escrita" : "sin escribir")
    else st = (body == skelbody[sec] ? "sin escribir" : "escrita")
    seclines[++nsec] = file ":" secline ": " sec ": " st
    sec = ""
  }
  # vague(ln, c, cell): a word that says nothing measurable, in a cell with no number.
  function vague(ln, c, cell,   t, i) {
    if (cell ~ /[0-9]/) return
    t = " " tolower(cell) " "
    gsub(/[.,;:()"`?!]/, " ", t)
    for (i = 1; i <= nvague; i++)
      if (index(t, " " vaguew[i] " ")) warn(ln, c ": \"" vaguew[i] "\" no dice cómo se mide")
  }
  BEGIN {
    nvague = split("rápido rápida rápidos rápidas rápidamente seguro segura seguros seguras correctamente correcto correcta adecuado adecuada adecuadamente eficiente eficientemente intuitivo intuitiva robusto robusta amigable fácil fácilmente bien", vaguew, " ")
    nhead = split(headcodes, hc, " ")
    for (i = 1; i <= nhead; i++) headcode[hc[i] + 0] = 1
    need[2] = "Dado"; need[3] = "Cuando"; need[4] = "Entonces"; need[6] = "Cómo se verifica"
  }

  # The skeleton: the titles of its sections and the text each one brings.
  skel == 1 {
    if ($0 ~ /^[ \t]*```/) fence = !fence
    else if (!fence && /^## /) { ksec = trim(substr($0, 4)); order[++nskel] = ksec; skelbody[ksec] = ""; next }
    if (ksec != "" && trim($0) != "") skelbody[ksec] = skelbody[ksec] "\n" trim($0)
    next
  }

  # The specification.
  FNR == 1 { fence = 0 }
  /^[ \t]*```/ { fence = !fence }
  fence || /^[ \t]*```/ { if (sec != "") body = body "\n" trim($0); next }
  /^## / {
    endsec()
    sec = trim(substr($0, 4)); secline = FNR; body = ""; seen[sec] = 1
    if (sec == "Historial") histline = FNR
    next
  }
  { if (sec != "" && trim($0) != "") body = body "\n" trim($0) }
  sec == "Pasos" && /^### Paso [0-9]+:/ {
    endstep()
    num = $3; sub(/:.*$/, "", num)
    name = $0; sub(/^### Paso [0-9]+:[ \t]*/, "", name)
    step = num; stepline = FNR; rowsinstep = 0; nsteps++; badtitle = 0
    if ((num in stepseen) && mode == "comprobar") problem(FNR, "Paso " num " está repetido")
    stepseen[num] = 1
    steptext[nsteps] = file ":" FNR ": Paso " num ": " name; stepcodes[nsteps] = ""
    next
  }
  sec == "Pasos" && tolower($0) ~ /^### +paso([^a-záéíóú]|$)/ {
    endstep(); badtitle = 1
    if (mode == "comprobar") { num = $3; gsub(/[^0-9]/, "", num); problem(FNR, "el título del paso va como \"### Paso " (num == "" ? "N" : num) ": nombre\"") }
    next
  }
  (sec == "Supuestos" || sec == "Preguntas abiertas") && /^- / { items[sec]++ }
  /^\|/ {
    row = $0; gsub(/[\\][|]/, "\001", row)
    n = split(row, f, "|"); ncol = (row ~ /\|[ \t]*$/) ? n - 2 : n - 1
    c1 = trim(f[2])
    if (c1 ~ /^:?-+:?$/) next
    if (sec == "Historial") { if (c1 != "Versión") { hrows++; version = c1 } next }
    if (step == "" && sec == "Pasos" && !badtitle && c1 ~ /^CA-/ && mode == "comprobar") problem(FNR, c1 " no está en ningún paso: va debajo de un título \"### Paso N: nombre\"")
    if (step == "" || c1 == "Código") next
    rowsinstep++; ncrit++
    if (c1 ~ /^CA-[0-9][0-9]+$/) stepcodes[nsteps] = stepcodes[nsteps] (stepcodes[nsteps] == "" ? "" : ", ") c1
    if (mode != "comprobar") next
    if (ncol != 6) { problem(FNR, "la fila tiene " ncol " columnas y van 6"); next }
    if (c1 !~ /^CA-[0-9][0-9]+$/) { problem(FNR, "\"" c1 "\" no es un código CA-NN"); next }
    if (c1 in codeline) problem(FNR, c1 " está repetido (también en la línea " codeline[c1] ")")
    else codeline[c1] = FNR
    rowcode[substr(c1, 4) + 0] = 1
    for (i = 2; i <= 6; i++) if ((i in need) && trim(f[i + 1]) == "") problem(FNR, c1 " no dice " need[i])
    v = substr(c1, 4) + 0
    if (havehead && !(v in headcode) && v <= prior)
      problem(FNR, c1 " es nuevo y el mayor ya usado es " code(prior) ": le toca " code(prior + 1) " o mayor")
    vague(FNR, c1, f[5]); vague(FNR, c1, f[6])
  }

  END {
    endsec()
    if (mode == "estado") {
      print "archivo: " file
      for (i = 1; i <= nsec; i++) print seclines[i]
      for (i = 1; i <= nskel; i++) if (!(order[i] in seen)) print "falta: " order[i]
      print "pasos: " nsteps + 0
      for (i = 1; i <= nsteps; i++) print steptext[i] " (" (stepcodes[i] == "" ? "sin criterios" : stepcodes[i]) ")"
      print "supuestos: " items["Supuestos"] + 0
      print "preguntas abiertas: " items["Preguntas abiertas"] + 0
      if (hrows == 0) { print "versión: ninguna"; print "siguiente versión: 0.1" }
      else {
        print "versión: " version
        if (version ~ /^[0-9]+\.[0-9]+$/) { split(version, p, "."); print "siguiente versión: " p[1] "." p[2] + 1 }
        else print "siguiente versión: no se pudo calcular (la última es " version ")"
      }
      exit 0
    }
    if (changed == "si" && version == headversion)
      problem(histline, "la especificación cambió y el historial no tiene una fila nueva")
    else if (changed == "nuevo" && nsteps > 0 && hrows == 0)
      problem(histline, "la especificación tiene pasos y el historial no tiene ninguna fila")
    for (i = 1; i <= nhead; i++)
      if (!((hc[i] + 0) in rowcode)) warn(0, code(hc[i]) " estaba en la versión commiteada y ya no está")
    for (i = 1; i <= nskel; i++) if (!(order[i] in seen)) warn(0, "falta la sección \"" order[i] "\"")
    print "comprobado: " plural(nsteps + 0, "paso", "pasos") ", " plural(ncrit + 0, "criterio", "criterios") ", " plural(problems + 0, "problema", "problemas") ", " plural(warns + 0, "aviso", "avisos")
    exit (problems > 0)
  }
' skel=1 <(tr -d '\r' < "$skel") skel=0 <(tr -d '\r' < "$S")
status=$?
[ "$cmd" = comprobar ] && exit "$status"

max=$({ used_before; codes < "$S"; [ "$git" = 1 ] && elsewhere ""; } | highest)
printf 'siguiente código: CA-%02d\n' $((max + 1))
exit 0
