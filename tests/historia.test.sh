#!/usr/bin/env bash
# Prueba de comportamiento de historia.sh, el script con el que weigh-decision lista, con su
# archivo y su línea, lo que el proyecto ya decidió, descartó y midió.
# Uso (en Windows, desde Git Bash): bash tests/historia.test.sh

set -u
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/skills/weigh-decision/historia.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0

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
# cited <repo>: cada línea "archivo:N: texto" de $out tiene que ser la línea N de ese archivo.
cited() {
  local repo=$1 wrong=0 line file n text
  while IFS= read -r line; do
    case "$line" in docs/*:[0-9]*:\ *) ;; *) continue ;; esac
    file=${line%%:*}; n=${line#*:}; n=${n%%:*}; text=${line#*: }
    [ "$(sed -n "${n}p" "$repo/$file" | tr -d '\r')" = "$text" ] || wrong=$((wrong + 1))
  done <<EOF
$out
EOF
  echo "$wrong"
}
docs() {  # docs <repo>: un proyecto con decisiones, descartes, experimentos y atajos.
  mkdir -p "$1/docs" "$1/src"
  cat > "$1/docs/decisiones.md" <<'EOF'
# Decisiones técnicas

Una fila por decisión que cumpla las tres condiciones.

| Código | Fecha | Decisión | Motivo y alternativas descartadas | Estado | Registró |
|---|---|---|---|---|---|
| DEC-01 | 2026-11-02 | Los turnos viven en memoria | Alcanza para un consultorio; se descartó Postgres | superada por DEC-03 | Ana |
| DEC-02 | 2026-11-10 | Todas las horas en UTC | El consultorio atiende en dos husos | vigente | Ana |
| DEC-03 | 2026-12-01 | Los turnos se guardan en un archivo JSON | Reemplaza a DEC-01: se perdían al reiniciar | vigente | Beto |
EOF
  cat > "$1/docs/estado.md" <<'EOF'
# Estado del proyecto

## Pasos

| Paso | Estado | Rama o commit | Quién | Actualizado | Pendiente |
|---|---|---|---|---|---|
| 1: reservar un turno | hecho | `main` | Ana | 2026-12-17 | |

## Resultados de experimentos

| Experimento | Fecha | Resultado medido | Quién |
|---|---|---|---|
| ¿reservar tarda menos de 50 ms con 50.000 turnos? (`exp/indice @ abc1234`) | 2026-12-20 | Sí: 0,3 ms | Ana |

## Descartado

Lo que se borró a propósito o se probó y no funcionó.

| Qué | Por qué | Qué lo reemplaza | Fecha | Quién |
|---|---|---|---|---|
| SQLite con better-sqlite3 | No compiló en la máquina del consultorio | El archivo JSON de DEC-03 | 2026-11-28 | Beto |
| Marcar turno.recordado adentro de la función | La vista previa marcaba turnos sin enviar | DEC-04 | 2026-12-20 | Ana |

## Atajos provisorios

| Código | Atajo | Por qué | Cómo se resuelve | Quién | Actualizado |
|---|---|---|---|---|---|
| A-01 | Ids recordados en memoria | Alcanza por ahora | Guardarlos con los turnos | Ana | 2026-12-20 |
EOF
}

# --- Uso ---
mkdir "$TMP/uso"
run "$TMP/uso" algo
exits "con un argumento termina con 5" 5
has "y muestra cómo se usa" "$out" "Uso:"

# --- Sin docs/ ---
mkdir "$TMP/vacio"
run "$TMP/vacio"
exits "sin docs/ termina con 0" 0
has "dice que no hay decisiones" "$out" "decisiones: no hay docs/decisiones.md"
has "dice que no hay descartes" "$out" "descartado: no hay docs/estado.md"
has "dice que no hay experimentos" "$out" "experimentos: no hay docs/estado.md"
has "y que no hay nada para leer" "$out" "total: 0 filas"

# --- Con historia ---
R="$TMP/repo ñ con espacios"
mkdir -p "$R"; git init -q -b main "$R"
docs "$R"
run "$R"
exits "con historia termina con 0" 0
has "cuenta las decisiones vigentes y las superadas" "$out" "decisiones: docs/decisiones.md, 2 vigentes y 1 superada"
has "lista una decisión vigente con su archivo y su línea" "$out" "docs/decisiones.md:8: | DEC-02 | 2026-11-10 | Todas las horas en UTC |"
has "lista también la superada" "$out" "docs/decisiones.md:7: | DEC-01 |"
has "cuenta los descartes" "$out" "descartado: docs/estado.md, 2 filas"
has "lista un descarte con su línea" "$out" "docs/estado.md:21: | SQLite con better-sqlite3 |"
has "cuenta los experimentos" "$out" "experimentos: docs/estado.md, 1 fila"
has "lista el experimento con su línea" "$out" "docs/estado.md:13: | ¿reservar tarda menos de 50 ms"
has "dice cuántas filas hay para leer" "$out" "total: 6 filas"
hasnt "no lista los atajos" "$out" "A-01"
hasnt "ni los pasos" "$out" "reservar un turno"
hasnt "ni los encabezados de las tablas" "$out" "| Código |"
hasnt "ni las líneas que separan" "$out" "|---|"
hasnt "ni el texto de la sección" "$out" "Lo que se borró"
is "cada cita es la línea que dice ser" "$(cited "$R")" "0"

mkdir -p "$R/src/dominio"
run "$R/src/dominio"
has "desde una subcarpeta encuentra el mismo docs/" "$out" "decisiones: docs/decisiones.md, 2 vigentes y 1 superada"

# --- Con finales de línea de Windows ---
W="$TMP/crlf"; mkdir -p "$W"; docs "$W"
sed -i 's/$/\r/' "$W/docs/decisiones.md" "$W/docs/estado.md"
run "$W"
has "con CRLF cuenta lo mismo" "$out" "decisiones: docs/decisiones.md, 2 vigentes y 1 superada"
has "y lista lo mismo" "$out" "docs/estado.md:21: | SQLite con better-sqlite3 |"
is "sin retornos de carro en la salida" "$(printf '%s' "$out" | tr -cd '\r' | wc -c | tr -d ' ')" "0"
is "cada cita sigue siendo su línea" "$(cited "$W")" "0"

# --- El esqueleto de la plantilla: solo filas de ejemplo ---
E="$TMP/esqueleto"; mkdir -p "$E/docs"
cat > "$E/docs/decisiones.md" <<'EOF'
# Decisiones técnicas

| Código | Fecha | Decisión | Motivo y alternativas descartadas | Estado | Registró |
|---|---|---|---|---|---|
| DEC-01 | <aaaa-mm-dd> | <decisión> | <motivo> | <vigente / superada por DEC-yy> | <nombre> |
EOF
cat > "$E/docs/estado.md" <<'EOF'
# Estado del proyecto

## Resultados de experimentos

| Experimento | Fecha | Resultado medido | Quién |
|---|---|---|---|

## Descartado

| Qué | Por qué | Qué lo reemplaza | Fecha | Quién |
|---|---|---|---|---|

## Atajos provisorios

| Código | Atajo | Por qué | Cómo se resuelve | Quién | Actualizado |
|---|---|---|---|---|---|
| A-01 | <atajo> | <motivo> | <qué hay que hacer> | <nombre> | <aaaa-mm-dd> |
EOF
run "$E"
has "el esqueleto no tiene decisiones" "$out" "decisiones: docs/decisiones.md, 0 vigentes y 0 superadas"
has "ni descartes" "$out" "descartado: docs/estado.md, 0 filas"
has "ni experimentos" "$out" "experimentos: docs/estado.md, 0 filas"
hasnt "y la fila de ejemplo no se lista" "$out" "DEC-01"
has "total en cero" "$out" "total: 0 filas"

# --- Singular, mayúsculas y una sección que falta ---
U="$TMP/uno"; mkdir -p "$U/docs"
cat > "$U/docs/decisiones.md" <<'EOF'
| Código | Fecha | Decisión | Motivo | Estado | Registró |
|---|---|---|---|---|---|
| DEC-01 | 2026-11-02 | En memoria | Alcanza | Superada por DEC-02 | Ana |
| DEC-02 | 2026-12-01 | En un archivo | Se perdían | vigente | Ana |
EOF
cat > "$U/docs/estado.md" <<'EOF'
# Estado del proyecto

## Descartado

| Qué | Por qué | Qué lo reemplaza | Fecha | Quién |
|---|---|---|---|---|
| Un índice por fecha | No hizo falta | Nada | 2026-12-20 | Ana |
EOF
run "$U"
has "una vigente y una superada, en singular" "$out" "decisiones: docs/decisiones.md, 1 vigente y 1 superada"
has "superada con mayúscula también cuenta" "$out" "docs/decisiones.md:3: | DEC-01 |"
has "un descarte, en singular" "$out" "descartado: docs/estado.md, 1 fila"
hasnt "sin la ese del plural" "$out" "1 filas"
has "dice que falta la sección de experimentos" "$out" 'experimentos: docs/estado.md no tiene la sección "Resultados de experimentos"'
has "y cuenta bien el total" "$out" "total: 3 filas"

# --- El script no escribe nada ni deja finales de línea de Windows ---
antes=$(cd "$R" && find . -type f -not -path './.git/*' | sort | xargs cat | cksum)
run "$R"
is "no cambia ningún archivo" "$(cd "$R" && find . -type f -not -path './.git/*' | sort | xargs cat | cksum)" "$antes"
is "el script no tiene retornos de carro" "$(tr -cd '\r' < "$SCRIPT" 2>/dev/null | wc -c | tr -d ' ')" "0"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; fi
[ "$fails" -eq 0 ]
