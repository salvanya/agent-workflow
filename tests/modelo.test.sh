#!/usr/bin/env bash
# Prueba de comportamiento de modelo.sh, el script con el que model-domain crea docs/modelo.md,
# dice qué tiene escrito y comprueba que tenga la forma.
# Uso (en Windows, desde Git Bash): bash tests/modelo.test.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="${SCRIPT_A_PROBAR:-$ROOT/skills/model-domain/modelo.sh}"
SKEL="$ROOT/skills/model-domain/esqueleto.md"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0
F=docs/modelo.md

ok() { echo "ok    $1"; }
bad() { echo "FALLA $1"; fails=$((fails + 1)); }
has() { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1: falta '$3' en: $2" ;; esac; }
hasnt() { case "$2" in *"$3"*) bad "$1: sobra '$3' en: $2" ;; *) ok "$1" ;; esac; }
is() { if [ "$2" = "$3" ]; then ok "$1"; else bad "$1: se esperaba '$3' y salió '$2'"; fi; }
run() {  # run <carpeta> [argumentos...]
  local dir=$1; shift
  out=$(cd "$dir" && bash "$SCRIPT" "$@" 2>&1)
  code=$?
}
exits() { if [ "$code" -eq "$2" ]; then ok "$1"; else bad "$1: salió con $code y se esperaba $2: $out"; fi; }
line() { grep -n -F -- "$2" "$1/$F" | head -1 | cut -d: -f1; }   # line <repo> <texto>: número de línea
sum() { (cd "$1" && find . -type f -not -path './.git/*' | sort | xargs cat | cksum); }
new() {  # new <repo>: un repo de git con un commit.
  mkdir -p "$1/src"
  git -C "$1" init -q
  git -C "$1" config user.email prueba@example.com
  git -C "$1" config user.name "Ana Prueba"
  git -C "$1" config core.autocrlf false
  echo "# Proyecto" > "$1/README.md"
  git -C "$1" add -A && git -C "$1" commit -q -m "Arranca"
}
# sub <repo> <texto exacto de una línea> <reemplazo>: cambia esa línea del modelo.
sub() {
  awk -v a="$2" -v b="$3" '$0 == a { print b; n++; next } { print } END { exit n == 1 ? 0 : 1 }' "$1/$F" > "$TMP/sub" \
    || { bad "la prueba no encontró una sola línea '$2'"; return; }
  cp "$TMP/sub" "$1/$F"
}
del() {  # del <repo> <texto exacto de una línea>: borra esa línea del modelo.
  awk -v a="$2" '$0 == a { n++; next } { print } END { exit n == 1 ? 0 : 1 }' "$1/$F" > "$TMP/sub" \
    || { bad "la prueba no encontró una sola línea '$2'"; return; }
  cp "$TMP/sub" "$1/$F"
}
con() {  # con <nombre>: una carpeta nueva con el modelo bueno, sin git (el script usa la carpeta actual). Deja su ruta en R.
  R="$TMP/$1"; mkdir -p "$R/docs"; cp "$TMP/bueno.md" "$R/$F"
}

cat > "$TMP/bueno.md" <<'EOF'
# Modelo del negocio

Qué pasa en la biblioteca, qué significa cada palabra y qué reglas valen siempre.

## Para quien lo usa

Leé las reglas antes de escribir un criterio o código que las toque.

## Hechos

Lo que pasa, en pasado y en orden.

| Hecho | Qué pasó | Contexto | Origen |
|---|---|---|---|
| Libro prestado | Un socio se llevó un ejemplar | Préstamos | pedido, Marta |
| Libro devuelto | El ejemplar volvió al estante | Préstamos | pedido, Marta |
| Multa cobrada | El socio pagó la multa por atraso | Caja | `src/caja.js:12` |

## Términos

| Término | Contexto | Qué significa ahí | No confundir con | Origen |
|---|---|---|---|---|
| Libro | Préstamos | Un ejemplar físico, con su número de inventario | el título del catálogo | pedido, Marta |
| Libro | Catálogo | Un título, tenga los ejemplares que tenga | el ejemplar | pedido, Raúl |

## Contextos

| Contexto | De qué se ocupa | Reglas propias | Qué recibe de otros |
|---|---|---|---|
| Préstamos | Quién tiene cada ejemplar y hasta cuándo | sí | de Catálogo, el título de cada ejemplar |
| Catálogo | Los títulos que la biblioteca ofrece | no: alta, baja y modificación | nada |
| Caja | Las multas y su cobro | sí | de Préstamos, "Libro devuelto" con los días de atraso |

## Reglas

| Código | Regla | Datos que abarca | Contexto | Origen | Confirmó |
|---|---|---|---|---|---|
| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |
| R-02 | Un ejemplar siempre está en un solo lugar: en el estante o prestado a un socio | el ejemplar y su préstamo abierto | Préstamos | `src/prestamos.js:8` | (inferido) |
| R-03 | Una multa nunca se cobra dos veces | la multa y sus cobros | Caja | pedido, Raúl | Raúl, 2026-12-20 |

## Preguntas abiertas

| Pregunta | A quién | Qué frena |
|---|---|---|
| ¿Un socio con una multa impaga puede llevarse otro libro? | Marta | la regla de préstamos con multa |

## Historial

| Fecha | Cambio | Quién |
|---|---|---|
| 2026-12-20 | Primera versión: préstamos, catálogo y caja | Ana |
EOF

# --- uso ---
new "$TMP/uso"
run "$TMP/uso" otra;            exits "un comando que no existe es mal uso" 5; has "y muestra el uso" "$out" "Uso: modelo.sh"
run "$TMP/uso" crear de-mas;    exits "crear con un argumento de más es mal uso" 5
run "$TMP/uso" comprobar x y;   exits "comprobar con argumentos de más es mal uso" 5

# --- sin documento ---
run "$TMP/uso";            exits "sin documento, el estado termina bien" 0
has "y dice que no hay modelo" "$out" "modelo: no hay docs/modelo.md"
run "$TMP/uso" estado;     has "estado es el comando por defecto" "$out" "modelo: no hay docs/modelo.md"
run "$TMP/uso" comprobar;  exits "sin documento, comprobar sale con 2" 2
has "y dice que no hay modelo" "$out" "no hay docs/modelo.md"

# --- crear ---
R="$TMP/crear"; new "$R"
run "$R" crear;            exits "crear termina bien" 0
has "dice qué creó" "$out" "creado: docs/modelo.md"
has "sin docs/README.md lo dice" "$out" "índice: no hay docs/README.md"
has "da la fecha de hoy" "$out" "fecha: $(date +%F)"
has "da el nombre de git" "$out" "quién: Ana Prueba"
if cmp -s "$R/$F" "$SKEL"; then ok "el documento creado es el esqueleto"; else bad "el documento creado no es igual al esqueleto"; fi
echo "mío" >> "$R/$F"; antes=$(sum "$R")
run "$R" crear;            exits "crear no pisa un modelo que ya existe" 2
has "y lo dice" "$out" "ya existe docs/modelo.md"
is "y no lo toca" "$(sum "$R")" "$antes"

R="$TMP/indice-si"; new "$R"; mkdir -p "$R/docs"; printf '| `modelo.md` | El modelo del negocio |\n' > "$R/docs/README.md"
run "$R" crear;            has "el índice que ya lo nombra" "$out" 'índice: docs/README.md ya nombra `modelo.md`'
R="$TMP/indice-no"; new "$R"; mkdir -p "$R/docs"; printf '| `estado.md` | El estado |\n' > "$R/docs/README.md"
run "$R" crear;            has "el índice que no lo nombra" "$out" 'índice: docs/README.md no nombra `modelo.md`'

R="$TMP/fuera"; mkdir -p "$R"
run "$R" crear;            exits "fuera de un repo de git también crea" 0
has "y no sabe quién" "$out" "quién: no se sabe"

# --- el esqueleto recién creado todavía no es un modelo ---
R="$TMP/crear2"; new "$R"; run "$R" crear
run "$R" comprobar;        exits "el esqueleto vacío tiene problemas" 1
has "no tiene hechos" "$out" "\"Hechos\" no tiene ninguna fila"
has "no tiene contextos" "$out" "\"Contextos\" no tiene ninguna fila"
has "no tiene reglas ni términos" "$out" "no tiene ninguna regla ni ningún término"
has "no tiene historial" "$out" "\"Historial\" no tiene ninguna fila"
hasnt "y no le falta ninguna sección" "$out" "falta la sección"

# --- un modelo bien escrito ---
new "$TMP/bien"; con bien
run "$R" comprobar;        exits "el modelo bueno pasa" 0
has "cuenta lo que tiene" "$out" "comprobado: docs/modelo.md, 3 hechos, 2 significados, 3 contextos, 3 reglas (1 sin confirmar), 1 pregunta abierta, 0 problemas, 1 aviso"
has "avisa la regla sin confirmar, con su línea" "$out" "aviso: docs/modelo.md:$(line "$R" '| R-02 |'): la regla R-02 está sin confirmar"
hasnt "y no tiene problemas" "$out" "problema:"

run "$R";                  exits "el estado termina bien" 0
has "el estado cuenta lo mismo" "$out" "modelo: docs/modelo.md, 3 hechos, 2 significados, 3 contextos, 3 reglas (1 sin confirmar), 1 pregunta abierta"
has "dice el código que sigue" "$out" "siguiente regla: R-04"
has "lista la regla sin confirmar" "$out" "sin confirmar: docs/modelo.md:$(line "$R" '| R-02 |'): R-02: Un ejemplar siempre está en un solo lugar"
has "lista la pregunta abierta con a quién va" "$out" "pregunta abierta: docs/modelo.md:$(line "$R" '| ¿Un socio'): ¿Un socio con una multa impaga puede llevarse otro libro? (Marta)"
has "lista los contextos" "$out" "contextos: Préstamos, Catálogo, Caja"
hasnt "el estado no comprueba" "$out" "comprobado:"
hasnt "ni imprime avisos" "$out" "aviso:"

mkdir -p "$R/src/adentro"
run "$R/src/adentro" comprobar; exits "desde una subcarpeta encuentra el modelo" 0

# el código que sigue no reutiliza uno salteado
con salto; sub "$R" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |" "| R-07 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |"
run "$R";                  has "el código que sigue es el mayor más uno" "$out" "siguiente regla: R-08"

# ni uno que se usó y se sacó
R="$TMP/sacada"; new "$R"; mkdir -p "$R/docs"; cp "$TMP/bueno.md" "$R/$F"; git -C "$R" add -A; git -C "$R" commit -q -m "docs: Agrega el modelo"
grep -v '^| R-03 |' "$TMP/bueno.md" > "$R/$F"; git -C "$R" commit -q -am "docs: Saca R-03"
run "$R";                  has "el código de una regla que se sacó no vuelve a salir" "$out" "siguiente regla: R-04"

# --- secciones ---
con sin-seccion; del "$R" "## Preguntas abiertas"
run "$R" comprobar;        exits "una sección que falta es un problema" 1
has "y dice cuál" "$out" "problema: docs/modelo.md: falta la sección \"Preguntas abiertas\""

con ejemplo; sub "$R" "| Libro prestado | Un socio se llevó un ejemplar | Préstamos | pedido, Marta |" "| <hecho en pasado> | Un socio se llevó un ejemplar | Préstamos | pedido, Marta |"
run "$R" comprobar;        exits "un texto de ejemplo en una fila es un problema" 1
has "y dice dónde" "$out" "problema: docs/modelo.md:$(line "$R" '| <hecho en pasado>'): quedó un texto de ejemplo"

# --- hechos ---
con hecho-origen; sub "$R" "| Libro devuelto | El ejemplar volvió al estante | Préstamos | pedido, Marta |" "| Libro devuelto | El ejemplar volvió al estante | Préstamos | |"
run "$R" comprobar;        exits "un hecho sin origen es un problema" 1
has "y lo nombra" "$out" "problema: docs/modelo.md:$(line "$R" '| Libro devuelto |'): el hecho \"Libro devuelto\" no dice su origen"

con hecho-contexto; sub "$R" "| Multa cobrada | El socio pagó la multa por atraso | Caja | \`src/caja.js:12\` |" "| Multa cobrada | El socio pagó la multa por atraso | Tesorería | \`src/caja.js:12\` |"
run "$R" comprobar;        exits "un hecho de un contexto que no está en la tabla es un problema" 1
has "y dice cuál" "$out" "el contexto \"Tesorería\" no está en \"Contextos\""

con hecho-abm; sub "$R" "| Libro devuelto | El ejemplar volvió al estante | Préstamos | pedido, Marta |" "| Libro actualizado | El ejemplar volvió al estante | Préstamos | pedido, Marta |"
run "$R" comprobar;        exits "un hecho con nombre de ABM no es un problema" 0
has "pero avisa" "$out" "aviso: docs/modelo.md:$(line "$R" '| Libro actualizado |'): el hecho \"Libro actualizado\" tiene nombre de alta, baja o modificación"

con contexto-dos-veces; sub "$R" "| Multa cobrada | El socio pagó la multa por atraso | Caja | \`src/caja.js:12\` |" "| Multa cobrada | El socio pagó la multa por atraso | Tesorería | \`src/caja.js:12\` |"
sub "$R" "| Libro devuelto | El ejemplar volvió al estante | Préstamos | pedido, Marta |" "| Libro devuelto | El ejemplar volvió al estante | Tesorería | pedido, Marta |"
run "$R" comprobar;        is "el contexto que falta se dice una sola vez" "$(printf '%s\n' "$out" | grep -c 'Tesorería')" "1"

# --- términos ---
con termino-vacio; sub "$R" "| Libro | Catálogo | Un título, tenga los ejemplares que tenga | el ejemplar | pedido, Raúl |" "| Libro | Catálogo | | el ejemplar | pedido, Raúl |"
run "$R" comprobar;        exits "un término sin significado es un problema" 1
has "y lo nombra" "$out" "el término \"Libro\" no dice qué significa en Catálogo"

con termino-origen; sub "$R" "| Libro | Catálogo | Un título, tenga los ejemplares que tenga | el ejemplar | pedido, Raúl |" "| Libro | Catálogo | Un título, tenga los ejemplares que tenga | el ejemplar | |"
run "$R" comprobar;        exits "un término sin origen es un problema" 1
has "y lo nombra" "$out" "el término \"Libro\" no dice su origen"

con termino-repetido; sub "$R" "| Libro | Catálogo | Un título, tenga los ejemplares que tenga | el ejemplar | pedido, Raúl |" "| Libro | Préstamos | Un título, tenga los ejemplares que tenga | el ejemplar | pedido, Raúl |"
run "$R" comprobar;        exits "dos significados del mismo término en un contexto es un problema" 1
has "y lo dice" "$out" "el término \"Libro\" tiene dos significados en Préstamos"

con termino-contexto; sub "$R" "| Libro | Catálogo | Un título, tenga los ejemplares que tenga | el ejemplar | pedido, Raúl |" "| Libro | Depósito | Un título, tenga los ejemplares que tenga | el ejemplar | pedido, Raúl |"
run "$R" comprobar;        exits "un término de un contexto que no está en la tabla es un problema" 1
has "y dice cuál" "$out" "el contexto \"Depósito\" no está en \"Contextos\""

# --- contextos ---
con contexto-repetido; sub "$R" "| Caja | Las multas y su cobro | sí | de Préstamos, \"Libro devuelto\" con los días de atraso |" "| Catálogo | Las multas y su cobro | sí | de Préstamos, \"Libro devuelto\" con los días de atraso |"
run "$R" comprobar;        exits "un contexto repetido es un problema" 1
has "y lo dice" "$out" "el contexto \"Catálogo\" está dos veces"

con contexto-reglas; sub "$R" "| Catálogo | Los títulos que la biblioteca ofrece | no: alta, baja y modificación | nada |" "| Catálogo | Los títulos que la biblioteca ofrece | | nada |"
run "$R" comprobar;        exits "un contexto que no dice si tiene reglas propias es un problema" 1
has "y lo dice" "$out" "el contexto \"Catálogo\" no dice si tiene reglas propias"

con contexto-reglas2; sub "$R" "| Catálogo | Los títulos que la biblioteca ofrece | no: alta, baja y modificación | nada |" "| Catálogo | Los títulos que la biblioteca ofrece | pocas | nada |"
run "$R" comprobar;        exits "\"Reglas propias\" empieza con sí o con no" 1
has "y lo dice" "$out" "\"Reglas propias\" de \"Catálogo\" no empieza con sí ni con no"

con contexto-sin-regla; sub "$R" "| Catálogo | Los títulos que la biblioteca ofrece | no: alta, baja y modificación | nada |" "| Catálogo | Los títulos que la biblioteca ofrece | sí | nada |"
run "$R" comprobar;        exits "un contexto que dice tener reglas y no tiene ninguna no es un problema" 0
has "pero avisa" "$out" "aviso: docs/modelo.md:$(line "$R" '| Catálogo | Los títulos'): el contexto \"Catálogo\" dice que tiene reglas propias y no hay ninguna regla suya"

con contexto-con-regla; sub "$R" "| Caja | Las multas y su cobro | sí | de Préstamos, \"Libro devuelto\" con los días de atraso |" "| Caja | Las multas y su cobro | no | de Préstamos, \"Libro devuelto\" con los días de atraso |"
run "$R" comprobar;        exits "un contexto que dice no tener reglas y tiene una es un problema" 1
has "y lo dice" "$out" "el contexto \"Caja\" dice que no tiene reglas propias y la regla R-03 es suya"

# --- reglas ---
con regla-codigo; sub "$R" "| R-03 | Una multa nunca se cobra dos veces | la multa y sus cobros | Caja | pedido, Raúl | Raúl, 2026-12-20 |" "| Regla 3 | Una multa nunca se cobra dos veces | la multa y sus cobros | Caja | pedido, Raúl | Raúl, 2026-12-20 |"
run "$R" comprobar;        exits "un código que no es R-nn es un problema" 1
has "y lo dice" "$out" "el código \"Regla 3\" no está escrito como R-01"

con regla-repetida; sub "$R" "| R-03 | Una multa nunca se cobra dos veces | la multa y sus cobros | Caja | pedido, Raúl | Raúl, 2026-12-20 |" "| R-01 | Una multa nunca se cobra dos veces | la multa y sus cobros | Caja | pedido, Raúl | Raúl, 2026-12-20 |"
run "$R" comprobar;        exits "un código repetido es un problema" 1
has "y lo dice" "$out" "el código R-01 está dos veces"

con regla-forma; sub "$R" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |" "| R-01 | Un socio tiene hasta tres ejemplares prestados | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |"
run "$R" comprobar;        exits "una regla sin nunca ni siempre es un problema" 1
has "y lo dice" "$out" "problema: docs/modelo.md:$(line "$R" '| R-01 |'): la regla R-01 no está escrita con \"nunca\" ni con \"siempre\""

run "$R";                  exits "el estado de un modelo con problemas termina bien" 0
hasnt "y no imprime problemas" "$out" "problema:"

con regla-mayus; sub "$R" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |" "| R-01 | Nunca hay más de tres ejemplares prestados a un mismo socio | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |"
run "$R" comprobar;        exits "\"Nunca\" con mayúscula vale" 0

con regla-datos; sub "$R" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | | Préstamos | pedido, Marta | Marta, 2026-12-20 |"
run "$R" comprobar;        exits "una regla sin los datos que abarca es un problema" 1
has "y lo dice" "$out" "la regla R-01 no dice qué datos abarca"

con regla-origen; sub "$R" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | | Marta, 2026-12-20 |"
run "$R" comprobar;        exits "una regla sin origen es un problema" 1
has "y lo dice" "$out" "la regla R-01 no dice su origen"

con regla-confirmo; sub "$R" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | |"
run "$R" comprobar;        exits "una regla que no dice quién la confirmó es un problema" 1
has "y dice qué va" "$out" "la regla R-01 no dice quién la confirmó: va un nombre con su fecha o (inferido)"

con regla-sin-fecha; sub "$R" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta, 2026-12-20 |" "| R-01 | Un socio nunca tiene más de tres ejemplares prestados a la vez | los préstamos abiertos del socio | Préstamos | pedido, Marta | Marta |"
run "$R" comprobar;        exits "una confirmación sin fecha es un problema" 1
has "y lo dice" "$out" "la confirmación de la regla R-01 no tiene una fecha aaaa-mm-dd"

con regla-inferido-texto; sub "$R" "| R-02 | Un ejemplar siempre está en un solo lugar: en el estante o prestado a un socio | el ejemplar y su préstamo abierto | Préstamos | \`src/prestamos.js:8\` | (inferido) |" "| R-02 | Un ejemplar siempre está en un solo lugar: en el estante o prestado a un socio | el ejemplar y su préstamo abierto | Préstamos | \`src/prestamos.js:8\` | (inferido): falta saber si es una regla o quedó así |"
run "$R" comprobar;        exits "(inferido) seguido de lo que falta confirmar vale" 0
has "y sigue contando como sin confirmar" "$out" "3 reglas (1 sin confirmar)"

con regla-contexto; sub "$R" "| R-03 | Una multa nunca se cobra dos veces | la multa y sus cobros | Caja | pedido, Raúl | Raúl, 2026-12-20 |" "| R-03 | Una multa nunca se cobra dos veces | la multa y sus cobros | Cobranzas | pedido, Raúl | Raúl, 2026-12-20 |"
run "$R" comprobar;        exits "una regla de un contexto que no está en la tabla es un problema" 1
has "y dice cuál" "$out" "el contexto \"Cobranzas\" no está en \"Contextos\""

con regla-corta; sub "$R" "| R-03 | Una multa nunca se cobra dos veces | la multa y sus cobros | Caja | pedido, Raúl | Raúl, 2026-12-20 |" "| R-03 | Una multa nunca se cobra dos veces | la multa y sus cobros | Caja |"
run "$R" comprobar;        exits "una fila de regla con columnas de menos es un problema" 1
has "y lo dice" "$out" "problema: docs/modelo.md:$(line "$R" '| R-03 |'): la fila tiene 4 columnas y \"Reglas\" lleva 6"

# --- preguntas abiertas e historial ---
con pregunta-quien; sub "$R" "| ¿Un socio con una multa impaga puede llevarse otro libro? | Marta | la regla de préstamos con multa |" "| ¿Un socio con una multa impaga puede llevarse otro libro? | | la regla de préstamos con multa |"
run "$R" comprobar;        exits "una pregunta abierta que no dice a quién va es un problema" 1
has "y lo dice" "$out" "la pregunta abierta no dice a quién va"

con sin-preguntas; del "$R" "| ¿Un socio con una multa impaga puede llevarse otro libro? | Marta | la regla de préstamos con multa |"
run "$R" comprobar;        exits "sin preguntas abiertas pasa" 0
has "y cuenta cero" "$out" "0 preguntas abiertas"

con historial-fecha; sub "$R" "| 2026-12-20 | Primera versión: préstamos, catálogo y caja | Ana |" "| 20/12/2026 | Primera versión: préstamos, catálogo y caja | Ana |"
run "$R" comprobar;        exits "una fecha del historial mal escrita es un problema" 1
has "y lo dice" "$out" "la fecha \"20/12/2026\" no está escrita como aaaa-mm-dd"

con sin-historial; del "$R" "| 2026-12-20 | Primera versión: préstamos, catálogo y caja | Ana |"
run "$R" comprobar;        exits "un historial sin filas es un problema" 1
has "y lo dice" "$out" "\"Historial\" no tiene ninguna fila"

# --- el glosario de la especificación ---
con glosario-si; printf '## Glosario\n\n**Libro**: un ejemplar o un título, según el contexto (ver `modelo.md`).\n' > "$R/docs/especificacion.md"
run "$R" comprobar;        hasnt "un término que está en el glosario no avisa" "$out" "glosario"
con glosario-no; printf '## Glosario\n\n**Socio**: quien se lleva libros.\n' > "$R/docs/especificacion.md"
run "$R" comprobar;        exits "un término que no está en el glosario no es un problema" 0
has "pero avisa, una vez por término" "$out" "2 avisos"
has "y dice cuál" "$out" "el término \"Libro\" no está en el glosario de docs/especificacion.md"
con glosario-min; printf '## Glosario\n\n**libro**: un ejemplar.\n' > "$R/docs/especificacion.md"
run "$R" comprobar;        hasnt "el glosario se compara sin mirar mayúsculas" "$out" "glosario"

con menor; sub "$R" "$(grep '^| R-02 |' "$TMP/bueno.md")" "| R-02 | Un ejemplar siempre pesa < 10 kg y mide > 5 cm | los ejemplares | Préstamos | pedido | (inferido) |"
run "$R" comprobar;        hasnt "un menor que y un mayor que no son un texto de ejemplo" "$out" "texto de ejemplo"

# --- lo que no cuenta como fila ---
con cerca; cat >> "$R/$F" <<'EOF'

```markdown
## Reglas

| Código | Regla | Datos que abarca | Contexto | Origen | Confirmó |
|---|---|---|---|---|---|
| R-99 | Esto es un ejemplo | | | | |
```
EOF
run "$R" comprobar;        exits "lo que está en un bloque de código no se lee" 0
has "y no cuenta" "$out" "3 reglas (1 sin confirmar)"

con crlf; sed 's/$/\r/' "$TMP/bueno.md" > "$R/$F"
run "$R" comprobar;        exits "un modelo con finales de línea de Windows pasa igual" 0
has "y cuenta lo mismo" "$out" "3 hechos, 2 significados, 3 contextos, 3 reglas (1 sin confirmar), 1 pregunta abierta, 0 problemas, 1 aviso"
run "$R";                  has "y el estado no arrastra el retorno de carro" "$out" "contextos: Préstamos, Catálogo, Caja"

# --- estado y comprobar no escriben nada; el script no tiene finales de línea de Windows ---
con quieto
antes=$(sum "$R")
run "$R"; run "$R" comprobar
is "no cambian ningún archivo" "$(sum "$R")" "$antes"
is "el script no tiene retornos de carro" "$(tr -cd '\r' < "$SCRIPT" 2>/dev/null | wc -c | tr -d ' ')" "0"
is "el esqueleto no tiene retornos de carro" "$(tr -cd '\r' < "$SKEL" 2>/dev/null | wc -c | tr -d ' ')" "0"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; fi
[ "$fails" -eq 0 ]
