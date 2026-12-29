#!/usr/bin/env bash
# Prueba de comportamiento de session-start.sh: lo corre en repos temporales sin remoto
# (no usa la red) y revisa lo que imprime.
# Uso (en Windows, desde Git Bash): bash tests/session-start.test.sh

set -u
HOOK="$(cd "$(dirname "$0")/.." && pwd)/skills/setup-repo/template/.claude/hooks/session-start.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0

new_repo() { git init -q -b main "$1" && mkdir -p "$1/docs"; }
run() { (cd "$1" && shift && bash "$HOOK" "$@" 2>&1); }

ok() { echo "ok    $1"; }
bad() { echo "FALLA $1"; fails=$((fails + 1)); }
# has <descripción> <salida> <texto>   /   hasnt <descripción> <salida> <texto>
has() { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1: falta '$3'" ;; esac; }
hasnt() { case "$2" in *"$3"*) bad "$1: sobra '$3'" ;; *) ok "$1" ;; esac; }

estado() {  # estado <repo> <filas de la tabla Pasos...>
  local repo=$1; shift
  {
    echo "# Estado del proyecto"; echo
    echo "## Pasos"; echo
    echo "| Paso | Estado | Rama o commit | Quién | Actualizado | Pendiente |"
    echo "|---|---|---|---|---|---|"
    printf '%s\n' "$@"
    echo; echo "## Descartado"; echo
    echo "| Qué | Por qué | Qué lo reemplaza | Fecha | Quién |"
    echo "|---|---|---|---|---|"
    echo "| Cache en disco | en curso de revisión | nada | 2026-12-01 | Ana |"
  } > "$repo/docs/estado.md"
}

decisiones() {  # decisiones <repo> <filas...>
  local repo=$1; shift
  {
    echo "# Decisiones técnicas"; echo
    echo "| Código | Fecha | Decisión | Motivo y alternativas descartadas | Estado | Registró |"
    echo "|---|---|---|---|---|---|"
    printf '%s\n' "$@"
  } > "$repo/docs/decisiones.md"
}

# --- Sin documentos ---
new_repo "$TMP/sin-docs"; rmdir "$TMP/sin-docs/docs"
out=$(run "$TMP/sin-docs")
has "sin docs/, informa el estado del clon" "$out" "Sin remoto origin"
hasnt "sin docs/, no imprime índice" "$out" "En curso"

# --- Tablas vacías ---
new_repo "$TMP/vacio"
estado "$TMP/vacio"
decisiones "$TMP/vacio"
out=$(run "$TMP/vacio")
hasnt "con tablas vacías, no imprime pasos en curso" "$out" "En curso"
hasnt "con tablas vacías, no imprime decisiones" "$out" "decisiones"

# --- Filas de ejemplo de la plantilla ---
new_repo "$TMP/plantilla"
estado "$TMP/plantilla" "| <paso> | <sin empezar / en curso / hecho> | <rama o hash> | <nombre> | <aaaa-mm-dd> | <qué falta> |"
out=$(run "$TMP/plantilla")
hasnt "la fila de ejemplo de la plantilla no cuenta como en curso" "$out" "En curso"

# --- Pasos en curso ---
new_repo "$TMP/pasos"
estado "$TMP/pasos" \
  "| Paso 1: login | hecho | \`main\` | Ana | 2026-12-01 | |" \
  "| Paso 2: lector de QR | en curso | \`feat/lector-qr\` | Beto | 2026-12-10 | falta el modo oscuro |" \
  "| Paso 3: reportes | sin empezar | | | | |" \
  "| Paso 4: filtro a \\| b | En curso | \`feat/filtro\` | Ana | 2026-12-11 | |"
out=$(run "$TMP/pasos")
has "imprime el paso en curso" "$out" "Paso 2: lector de QR"
has "imprime su rama" "$out" "feat/lector-qr"
has "imprime quién lo tiene" "$out" "Beto"
has "imprime cuándo se actualizó" "$out" "2026-12-10"
hasnt "no imprime el paso hecho" "$out" "Paso 1: login"
hasnt "no imprime el paso sin empezar" "$out" "Paso 3: reportes"
hasnt "no imprime lo pendiente (el detalle queda en estado.md)" "$out" "modo oscuro"
hasnt "no lee filas de otras tablas" "$out" "Cache en disco"
has "acepta 'En curso' con mayúscula" "$out" "Paso 4: filtro a"
has "una barra escapada en una celda no corre las columnas" "$out" "feat/filtro"
has "sigue informando el estado del clon" "$out" "Sin remoto origin"

# --- Últimas decisiones ---
new_repo "$TMP/dec"
decisiones "$TMP/dec" \
  "| DEC-01 | 2026-11-01 | Usar SQLite | motivo | vigente | Ana |" \
  "| DEC-02 | 2026-11-02 | Sin ORM | motivo | vigente | Ana |" \
  "| DEC-03 | 2026-11-03 | Colas con Redis | motivo | superada por DEC-07 | Ana |" \
  "| DEC-04 | 2026-11-04 | API REST | motivo | vigente | Ana |" \
  "| DEC-05 | 2026-11-05 | Tokens JWT | motivo con mucho detalle que no va al índice | vigente | Ana |" \
  "| DEC-06 | 2026-11-06 | Fechas en UTC | motivo | vigente | Ana |" \
  "| DEC-07 | 2026-11-07 | Colas en la base | motivo | vigente | Ana |" \
  "| DEC-08 | 2026-11-08 | Logs en JSON | motivo | vigente | Ana |"
out=$(run "$TMP/dec")
has "imprime la última decisión" "$out" "DEC-08: Logs en JSON"
has "imprime la quinta desde el final entre las vigentes" "$out" "DEC-04: API REST"
hasnt "no imprime la sexta desde el final" "$out" "DEC-02"
hasnt "no imprime una decisión superada" "$out" "DEC-03"
hasnt "no imprime el motivo" "$out" "mucho detalle"

# --- Solo el índice (después de compactar) ---
out=$(run "$TMP/pasos" --indice)
has "con --indice, imprime el paso en curso" "$out" "Paso 2: lector de QR"
hasnt "con --indice, no informa el fetch ni el estado del clon" "$out" "origin"
hasnt "con --indice, no imprime señales de otra sesión" "$out" "señales"
out=$(run "$TMP/vacio" --indice)
[ -z "$out" ] && ok "con --indice y sin nada en curso, no imprime nada" || bad "con --indice y sin nada en curso, imprimió: $out"

# --- En una sesión en la nube: cada una tiene su propia máquina ---
g_switch() { git -C "$1" symbolic-ref HEAD refs/heads/feat/otra; }
g_switch "$TMP/sin-docs"; echo x > "$TMP/sin-docs/suelto.txt"
out=$(run "$TMP/sin-docs")
has "en la máquina de la persona, una rama y cambios sueltos son señales de otra sesión" "$out" "Posibles señales de otra sesión: el clon no está en main, hay cambios sin commitear"
out=$(CLAUDE_CODE_REMOTE=true run "$TMP/sin-docs")
hasnt "en la nube, no se buscan señales de otra sesión" "$out" "otra sesión"
hasnt "ni se manda a crear un worktree" "$out" "worktree nuevo"
has "pero informa el estado del clon" "$out" "Rama feat/otra"
out=$(CLAUDE_CODE_REMOTE=false run "$TMP/sin-docs")
has "con otro valor de la variable, vale lo de siempre" "$out" "Posibles señales de otra sesión"

# --- Límite de 10.000 caracteres ---
new_repo "$TMP/largo"
filas=()
relleno=$(printf 'x%.0s' $(seq 1 150))
for i in $(seq 1 200); do
  filas+=("| Paso $i: $relleno | en curso | \`feat/rama-$i\` | Ana | 2026-12-10 | |")
done
estado "$TMP/largo" "${filas[@]}"
out=$(run "$TMP/largo")
if [ "${#out}" -le 10000 ]; then ok "una salida larga queda dentro de 10.000 caracteres (${#out})"; else bad "la salida mide ${#out} caracteres"; fi
has "una salida larga avisa que el índice está recortado" "$out" "recortado"
has "una salida larga conserva el estado del clon" "$out" "Sin remoto origin"
has "una salida larga conserva las primeras filas" "$out" "Paso 1: x"

# --- Un traspaso sin retomar (HANDOFF.md en la raíz) ---
out=$(run "$TMP/pasos")
hasnt "sin HANDOFF.md, no habla de traspasos" "$out" "traspaso"
printf '# Traspaso: lector de QR\n\nEscrito el 2026-12-19 18:05 en la rama `feat/qr`, commit `abc1234`.\n\n## Objetivo\n' > "$TMP/pasos/HANDOFF.md"
out=$(run "$TMP/pasos")
has "con HANDOFF.md, avisa que hay un traspaso sin retomar" "$out" "Hay un traspaso sin retomar: HANDOFF.md."
has "y muestra cuándo y dónde se escribió" "$out" 'Escrito el 2026-12-19 18:05 en la rama `feat/qr`, commit `abc1234`.'
has "y manda a leerlo antes de trabajar" "$out" "Leerlo antes de trabajar"
has "un traspaso de otra rama no cambia el consejo del worktree" "$(git -C "$TMP/pasos" symbolic-ref HEAD refs/heads/feat/otra; run "$TMP/pasos")" "usar un worktree nuevo"
git -C "$TMP/pasos" symbolic-ref HEAD refs/heads/feat/qr
out=$(run "$TMP/pasos")
hasnt "un traspaso de esta rama no manda a un worktree nuevo" "$out" "usar un worktree nuevo"
has "dice que se retoma acá" "$out" "se retoma en esta carpeta"
has "y sigue nombrando lo que vio" "$out" "el clon no está en main"
git -C "$TMP/pasos" symbolic-ref HEAD refs/heads/main
out=$(run "$TMP/pasos" --indice)
hasnt "con --indice, no repite el aviso del traspaso" "$out" "traspaso"
echo "notas sueltas" > "$TMP/pasos/HANDOFF.md"
out=$(run "$TMP/pasos")
has "un HANDOFF.md sin encabezado se avisa igual" "$out" "Hay un traspaso sin retomar: HANDOFF.md."
hasnt "y no copia su contenido" "$out" "notas sueltas"
printf 'Escrito el 2026-12-19 %s fin\n' "$relleno$relleno" > "$TMP/pasos/HANDOFF.md"
out=$(run "$TMP/pasos")
has "un encabezado largo se muestra" "$out" "Escrito el 2026-12-19"
hasnt "pero cortado" "$out" " fin"
rm "$TMP/pasos/HANDOFF.md"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails pruebas fallaron."; exit 1; fi
