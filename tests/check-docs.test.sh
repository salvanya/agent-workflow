#!/usr/bin/env bash
# Prueba de comportamiento de check-docs.sh: arma repos temporales con el docs/ de la plantilla,
# les rompe una cosa por vez y revisa el código de salida y lo que imprime.
# Uso (en Windows, desde Git Bash): bash tests/check-docs.test.sh

set -u
TEMPLATE="$(cd "$(dirname "$0")/.." && pwd)/skills/setup-repo/template"
SCRIPT="$TEMPLATE/.claude/agent-workflow/check-docs.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0
HOY=$(date +%F)

ok() { echo "ok    $1"; }
bad() { echo "FALLA $1"; fails=$((fails + 1)); }
# has <descripción> <salida> <texto>   /   hasnt <descripción> <salida> <texto>
has() { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1: falta '$3' en: $2" ;; esac; }
hasnt() { case "$2" in *"$3"*) bad "$1: sobra '$3' en: $2" ;; *) ok "$1" ;; esac; }

# run <repo> [subcarpeta]: deja la salida en $out y el código en $code.
run() {
  out=$(cd "$1/${2:-.}" && bash "$SCRIPT" 2>&1)
  code=$?
}
passes() { if [ "$code" -eq 0 ]; then ok "$1"; else bad "$1: salió con $code: $out"; fi; }
rejects() { if [ "$code" -eq 1 ]; then ok "$1"; else bad "$1: salió con $code: $out"; fi; }

# Repo como lo deja setup-repo: el docs/ de la plantilla sin las filas de ejemplo.
new_repo() {
  git init -q -b main "$1"
  cp -r "$TEMPLATE/docs" "$1/docs"
  sed -i '/^|.*<[^>]*>.*|[[:space:]]*$/d' "$1/docs/estado.md" "$1/docs/decisiones.md"
}
# row <archivo> <título de la sección> <fila>: agrega la fila al final de la tabla de esa sección.
row() {
  SEC="$2" FILA="$3" awk '
    BEGIN { sec = ENVIRON["SEC"]; fila = ENVIRON["FILA"] }   # -v se comería la barra de "\|"
    { sub(/\r$/, "") }
    /^#+ / { if (insec && !done) { print fila; print ""; done = 1 } insec = (index($0, sec) > 0) }
    insec && !done && $0 == "" && seen { print fila; done = 1 }
    insec && /^\|/ { seen = 1 }
    { print }
    END { if (insec && !done) print fila }
  ' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

# --- Recién instalado ---
new_repo "$TMP/limpio"
run "$TMP/limpio"
passes "el docs/ de la plantilla, sin las filas de ejemplo, pasa"
has "cuando pasa, lo dice" "$out" "sin problemas"

# --- La plantilla sin completar ---
git init -q -b main "$TMP/cruda"
cp -r "$TEMPLATE/docs" "$TMP/cruda/docs"
run "$TMP/cruda"
rejects "las filas de ejemplo de la plantilla no pasan"
has "nombra estado.md" "$out" "docs/estado.md:"
has "nombra decisiones.md" "$out" "docs/decisiones.md:"

# --- Sin docs/README.md ---
new_repo "$TMP/sin-indice"
rm "$TMP/sin-indice/docs/README.md"
run "$TMP/sin-indice"
rejects "sin docs/README.md, falla"
has "dice que falta el índice" "$out" "docs/README.md"

# --- Índice: archivos de docs/ ---
new_repo "$TMP/archivos"
echo "# API" > "$TMP/archivos/docs/api.md"
run "$TMP/archivos"
rejects "un archivo de docs/ que el índice no nombra, falla"
has "nombra el archivo que falta en el índice" "$out" "api.md"
has "dice dónde agregarlo" "$out" "Archivos de"

new_repo "$TMP/fantasma"
row "$TMP/fantasma/docs/README.md" "Archivos de" '| `viejo.md` | Algo que ya no está |'
run "$TMP/fantasma"
rejects "un archivo que el índice nombra y no existe, falla"
has "nombra el archivo que no existe" "$out" "viejo.md"
has "da la línea del índice" "$out" "docs/README.md:"
hasnt "una carpeta del índice que todavía no existe no es un problema" "$out" "superpowers"

new_repo "$TMP/subcarpeta"
mkdir "$TMP/subcarpeta/docs/adr" "$TMP/subcarpeta/docs/superpowers"
run "$TMP/subcarpeta"
rejects "una subcarpeta de docs/ que el índice no nombra, falla"
has "nombra la subcarpeta" "$out" "adr/"
hasnt "una subcarpeta nombrada en el índice pasa" "$out" "superpowers"

# --- Índice: secciones de la especificación ---
new_repo "$TMP/secciones"
printf '\n## Riesgos\n\nLo que puede salir mal.\n\n```markdown\n## Falso\n```\n' >> "$TMP/secciones/docs/especificacion.md"
run "$TMP/secciones"
rejects "una sección de la especificación que el índice no nombra, falla"
has "nombra la sección que falta" "$out" "Riesgos"
hasnt "un título dentro de un bloque de código no cuenta como sección" "$out" "Falso"

new_repo "$TMP/seccion-de-mas"
row "$TMP/seccion-de-mas/docs/README.md" "Secciones de la especificaci" '| Arquitectura | Cómo se organiza el código |'
run "$TMP/seccion-de-mas"
rejects "una sección que el índice nombra y la especificación no tiene, falla"
has "nombra la sección de más" "$out" "Arquitectura"

# --- Índice: carpetas del código ---
new_repo "$TMP/carpetas"
mkdir -p "$TMP/carpetas/src" "$TMP/carpetas/tests" "$TMP/carpetas/node_modules/x" "$TMP/carpetas/.oculta"
echo x > "$TMP/carpetas/src/a.py"; echo x > "$TMP/carpetas/tests/t.py"
echo x > "$TMP/carpetas/node_modules/x/i.js"; echo x > "$TMP/carpetas/.oculta/f"
echo "node_modules/" > "$TMP/carpetas/.gitignore"
row "$TMP/carpetas/docs/README.md" "Carpetas del c" '| `src/` | El código de la aplicación |'
run "$TMP/carpetas"
rejects "una carpeta con archivos que el índice no nombra, falla"
has "nombra la carpeta que falta" "$out" "tests"
hasnt "una carpeta nombrada en el índice pasa" "$out" "src"
hasnt "una carpeta ignorada por git no se exige" "$out" "node_modules"
hasnt "una carpeta oculta no se exige" "$out" ".oculta"
hasnt "docs/ no se exige como carpeta del código" "$out" '"docs"'
row "$TMP/carpetas/docs/README.md" "Carpetas del c" '| `tests/` | Los tests |'
run "$TMP/carpetas"
passes "con todas las carpetas nombradas, pasa"

new_repo "$TMP/carpeta-fantasma"
row "$TMP/carpeta-fantasma/docs/README.md" "Carpetas del c" '| `lib/` | Código compartido |'
run "$TMP/carpeta-fantasma"
rejects "una carpeta que el índice nombra y no existe, falla"
has "nombra la carpeta que no existe" "$out" "lib"

# --- decisiones.md ---
new_repo "$TMP/dec"
D="$TMP/dec/docs/decisiones.md"
row "$D" "Decisiones" '| DEC-01 | 2026-11-01 | Usar SQLite | porque sí | vigente | Ana |'
row "$D" "Decisiones" '| DEC-02 | 2026-11-02 | Sin caché | motivo | vigente | Ana |'
run "$TMP/dec"
passes "decisiones con código y fecha pasan"

row "$D" "Decisiones" '| | 2026-11-03 | Sin ORM | motivo | vigente | Ana |'
linea=$(grep -n 'Sin ORM' "$D" | cut -d: -f1)
run "$TMP/dec"
rejects "una decisión sin código, falla"
has "da archivo y línea" "$out" "docs/decisiones.md:$linea:"
has "dice qué código escribir" "$out" "DEC-03"

new_repo "$TMP/dec-fecha"
row "$TMP/dec-fecha/docs/decisiones.md" "Decisiones" '| DEC-01 | 1/11/2026 | Usar SQLite | motivo | vigente | Ana |'
run "$TMP/dec-fecha"
rejects "una decisión con la fecha en otro formato, falla"
has "dice el formato de la fecha" "$out" "aaaa-mm-dd"
has "da la fecha de hoy como ejemplo" "$out" "$HOY"

new_repo "$TMP/dec-repetida"
row "$TMP/dec-repetida/docs/decisiones.md" "Decisiones" '| DEC-01 | 2026-11-01 | Usar SQLite | motivo | vigente | Ana |'
row "$TMP/dec-repetida/docs/decisiones.md" "Decisiones" '| DEC-01 | 2026-11-02 | Sin ORM | motivo | vigente | Ana |'
run "$TMP/dec-repetida"
rejects "un código de decisión repetido, falla"
has "dice que está repetido" "$out" "DEC-01 ya"
has "propone el siguiente libre" "$out" "DEC-02"

# --- estado.md ---
new_repo "$TMP/estado"
E="$TMP/estado/docs/estado.md"
row "$E" "## Pasos" '| Paso 1: login | hecho | `a1b2c3d` | Ana | 2026-12-01 | |'
row "$E" "## Descartado" '| Cache en disco | lento | nada | 2026-12-02 | Ana |'
row "$E" "## Atajos" '| A-01 | Clave fija | apuro | leerla del entorno | Ana | 2026-12-03 |'
row "$E" "## Pasos" '| Paso 0: filtro a \| b | hecho | `c3d4e5f` | Ana | 2026-12-01 | |'
run "$TMP/estado"
passes "un estado con todas las fechas pasa (y una barra escapada no corre las columnas)"

row "$E" "## Pasos" '| Paso 2: lector de QR | en curso | `feat/lector-qr` | Beto | | falta el modo oscuro |'
linea=$(grep -n 'lector de QR' "$E" | cut -d: -f1)
run "$TMP/estado"
rejects "un paso sin fecha en Actualizado, falla"
has "da archivo y línea del paso" "$out" "docs/estado.md:$linea:"
has "nombra la columna" "$out" "Actualizado"

new_repo "$TMP/estado-descartado"
row "$TMP/estado-descartado/docs/estado.md" "## Descartado" '| Cache en disco | lento | nada | ayer | Ana |'
run "$TMP/estado-descartado"
rejects "un descartado sin fecha válida, falla"
has "nombra la columna Fecha" "$out" "Fecha"

new_repo "$TMP/estado-atajo"
row "$TMP/estado-atajo/docs/estado.md" "## Atajos" '| atajo-1 | Clave fija | apuro | leerla del entorno | Ana | 2026-12-03 |'
run "$TMP/estado-atajo"
rejects "un atajo sin código A-xx, falla"
has "dice qué código escribir en el atajo" "$out" "A-01"

# --- Finales de línea CRLF ---
new_repo "$TMP/crlf"
row "$TMP/crlf/docs/decisiones.md" "Decisiones" '| DEC-01 | 2026-11-01 | Usar SQLite | motivo | vigente | Ana |'
row "$TMP/crlf/docs/estado.md" "## Pasos" '| Paso 1: login | hecho | `a1b2c3d` | Ana | 2026-12-01 | |'
for f in "$TMP/crlf"/docs/*.md; do sed -i 's/$/\r/' "$f"; done
run "$TMP/crlf"
passes "con finales de línea CRLF, pasa"

# --- Desde una subcarpeta y con una ruta difícil ---
new_repo "$TMP/repo con ñ & espacio"
mkdir -p "$TMP/repo con ñ & espacio/docs/superpowers/plans"
run "$TMP/repo con ñ & espacio" "docs/superpowers/plans"
passes "corre desde una subcarpeta, en una ruta con espacios, ñ y &"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails pruebas fallaron."; exit 1; fi
