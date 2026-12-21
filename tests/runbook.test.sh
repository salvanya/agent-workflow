#!/usr/bin/env bash
# Prueba de comportamiento de runbook.sh, el script con el que write-runbook crea un runbook en
# docs/runbooks/, lista los que hay y comprueba que el que quedó escrito tenga la forma.
# Uso (en Windows, desde Git Bash): bash tests/runbook.test.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/skills/write-runbook/runbook.sh"
SKEL="$ROOT/skills/write-runbook/esqueleto.md"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0
F=docs/runbooks/release.md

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
line() { grep -n -- "$2" "$1/$F" | head -1 | cut -d: -f1; }   # line <repo> <patrón>: número de línea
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
# sub <repo> <texto exacto de una línea> <reemplazo>: cambia esa línea del runbook.
sub() {
  awk -v a="$2" -v b="$3" '$0 == a { print b; n++; next } { print } END { exit n == 1 ? 0 : 1 }' "$1/$F" > "$TMP/sub" \
    || { bad "la prueba no encontró una sola línea '$2'"; return; }
  cp "$TMP/sub" "$1/$F"
}
del() {  # del <repo> <texto exacto de una línea>: borra esa línea del runbook.
  awk -v a="$2" '$0 == a { n++; next } { print } END { exit n == 1 ? 0 : 1 }' "$1/$F" > "$TMP/sub" \
    || { bad "la prueba no encontró una sola línea '$2'"; return; }
  cp "$TMP/sub" "$1/$F"
}

cat > "$TMP/release.md" <<'EOF'
# Runbook: sacar una versión

- Estado: borrador
- Última corrida real: 2026-12-10, Ana (v0.2.0)
- Última prueba de huecos: 2026-12-21, 2 preguntas
- Dueño: Ana

## Para quien lo sigue

Hacé los pasos en orden. Un control humano es una parada obligatoria.

## Cuándo se usa y qué hace falta

- Disparador: se terminó un paso de la especificación y está en `main`.
- Antes de empezar: permiso de push y el árbol limpio.

## Pasos

### 1. Correr las pruebas

- Tipo: fijo
- Qué se hace:

  ```bash
  node --test
  ```

- Comprobación: termina con `fail 0`.
- Si falla: no se sigue; se arregla en una rama.

### 2. Elegir el número de versión

- Tipo: decisión
- Qué se hace: mirar qué entró desde la última etiqueta con `git log v0.2.0..HEAD --oneline`.
- Por defecto: sube el parche. Sube la menor si entró un paso nuevo de la especificación.
- Comprobación: el número elegido es mayor que el de la última etiqueta.
- Si falla: si no hay etiqueta anterior, se pregunta.

### 3. Publicar la etiqueta

- Tipo: fijo
- Qué se hace:

  ```bash
  git tag -a v0.3.0 -m "Versión 0.3.0"
  git push origin main --follow-tags
  ```

- Comprobación: `git ls-remote --tags origin` muestra la etiqueta.
- Si falla: si el remoto rechaza, no se fuerza: se avisa.
- Control humano: antes del push, la persona mira `git log -3 --stat` y dice que sí.

## Qué sale

La etiqueta `vX.Y.Z` en el remoto y `CHANGELOG.md` con la versión.

## Dónde se traba

| Fecha | Paso | Qué pasó | Qué se cambió |
|---|---|---|---|
| 2026-11-20 | 1 | Se etiquetó con una prueba en rojo | El paso 1 ahora va antes de elegir la versión |

## Preguntas abiertas

- ¿Qué se hace si el consultorio no contesta el aviso? La contesta Ana.
EOF
bueno() { new "$1"; mkdir -p "$1/docs/runbooks"; cp "$TMP/release.md" "$1/$F"; }   # bueno <repo>: un runbook en regla

# --- Uso ---
R="$TMP/uso"; bueno "$R"
run "$R" borrar release
exits "un comando que no existe es un error de uso" 5
has "y dice cómo se usa" "$out" "Uso:"
run "$R" nuevo
exits "nuevo sin nombre es un error de uso" 5
run "$R" comprobar
exits "comprobar sin nombre es un error de uso" 5
run "$R" lista de-mas
exits "lista con un argumento es un error de uso" 5
run "$R" nuevo otro de-mas
exits "nuevo con un argumento de más es un error de uso" 5
[ -e "$R/docs/runbooks/otro.md" ] && bad "y aun así creó el runbook" || ok "y no crea nada"
for n in "Con Mayúsculas" "con espacio" "../afuera" "a/b" "-empieza" "$(printf 'x%.0s' {1..41})"; do
  run "$R" nuevo "$n"
  exits "nombre inválido: '$n'" 5
done
[ -z "$(find "$TMP" -name 'afuera*')" ] && ok "un nombre con ../ no crea nada afuera" || bad "se creó un archivo afuera de docs/runbooks"

# --- nuevo ---
R="$TMP/nuevo"; new "$R"
run "$R" nuevo release
exits "nuevo sale con 0" 0
has "dice qué creó" "$out" "creado: $F"
[ "$(tr -d '\r' < "$R/$F" | cksum)" = "$(tr -d '\r' < "$SKEL" | cksum)" ] && ok "lo creado es el esqueleto" || bad "lo creado no es el esqueleto"
has "sin docs/README.md, lo dice" "$out" "índice: no hay docs/README.md"
has "dice la fecha de hoy" "$out" "fecha: $(date +%F)"
has "dice quién, por git" "$out" "quién: Ana Prueba"
has "no hay otros runbooks" "$out" "otros: ninguno"
echo "una línea mía" >> "$R/$F"
antes=$(sum "$R")
run "$R" nuevo release
exits "nuevo no pisa un runbook que existe: sale con 2" 2
has "y dice que ya existe" "$out" "ya existe $F"
is "y no lo toca" "$(sum "$R")" "$antes"
printf '# Mapa\n\n## Archivos de `docs/`\n\n| Archivo | Qué tiene |\n|---|---|\n| `estado.md` | Estado |\n' > "$R/docs/README.md"
run "$R" nuevo deploy
has "con un índice que no nombra la carpeta, lo dice" "$out" 'índice: docs/README.md no nombra `runbooks/`'
has "y lista los otros runbooks" "$out" "otros: release"
printf '| `runbooks/` | Procesos repetidos |\n' >> "$R/docs/README.md"
run "$R" nuevo alta-de-consultorio
has "con un índice que la nombra, lo dice" "$out" 'índice: docs/README.md ya nombra `runbooks/`'
has "y lista los otros dos, en orden" "$out" "otros: deploy, release"
(cd "$R/src" && bash "$SCRIPT" nuevo desde-src) > "$TMP/desde-src" 2>&1
[ -f "$R/docs/runbooks/desde-src.md" ] && ok "desde una subcarpeta crea en la raíz del repo" || bad "desde src/ no creó docs/runbooks/desde-src.md: $(cat "$TMP/desde-src")"
R="$TMP/sin-git"; mkdir -p "$R"
run "$R" nuevo release
exits "afuera de git, nuevo funciona" 0
has "y sin git no sabe quién" "$out" "quién: no se sabe"

# --- lista ---
R="$TMP/lista"; new "$R"
run "$R" lista
exits "lista sale con 0 sin runbooks" 0
has "y dice que no hay" "$out" "runbooks: 0"
mkdir -p "$R/docs/runbooks"; cp "$TMP/release.md" "$R/$F"
sed -e 's/^- Estado: borrador/- Estado: probado/' -e 's/^- Última prueba de huecos: .*/- Última prueba de huecos: ninguna/' "$TMP/release.md" > "$R/docs/runbooks/deploy.md"
echo "notas sueltas" > "$R/docs/runbooks/LEEME.txt"
run "$R" lista
has "cuenta los runbooks" "$out" "runbooks: 2"
has "uno con su estado, sus pasos y sus fechas" "$out" "$F: borrador, 3 pasos, última corrida real 2026-12-10, última prueba de huecos 2026-12-21"
has "otro, sin prueba de huecos" "$out" "docs/runbooks/deploy.md: probado, 3 pasos, última corrida real 2026-12-10, última prueba de huecos sin fecha"
hasnt "no lista lo que no es .md" "$out" "LEEME"
sed -e 's/^- Última corrida real: .*/- Última corrida real: ninguna registrada/' -e 's/^  node --test$/### 4. Un título adentro de un bloque/' "$TMP/release.md" > "$R/docs/runbooks/alta.md"
run "$R" lista
has "sin corrida real dice sin fecha, y un título en un bloque de código no cuenta como paso" "$out" "docs/runbooks/alta.md: borrador, 3 pasos, última corrida real sin fecha, última prueba de huecos 2026-12-21"
rm "$R/docs/runbooks/alta.md"
run "$R"
has "sin argumentos es lista" "$out" "runbooks: 2"

# --- comprobar: un runbook en regla ---
R="$TMP/bien"; bueno "$R"
run "$R" comprobar release
exits "comprobar sale con 0 si no hay problemas" 0
has "y cuenta lo que miró" "$out" "comprobado: $F, 3 pasos (2 fijos, 1 decisión), 1 control humano, 0 problemas, 0 avisos"
hasnt "sin líneas de problema" "$out" "problema:"
hasnt "ni de aviso" "$out" "aviso:"
antes=$out
sed 's/$/\r/' "$R/$F" > "$TMP/crlf" && cp "$TMP/crlf" "$R/$F"
run "$R" comprobar release
is "con finales de línea de Windows da lo mismo" "$out" "$antes"
cp "$TMP/release.md" "$R/$F"
(cd "$R/src" && bash "$SCRIPT" comprobar release) > "$TMP/desde-src" 2>&1
is "desde una subcarpeta da lo mismo" "$(cat "$TMP/desde-src")" "$antes"
run "$R" comprobar no-existe
exits "comprobar uno que no existe sale con 2" 2
has "y lo dice" "$out" "no hay docs/runbooks/no-existe.md"
R="$TMP/c-sin-git"; mkdir -p "$R/docs/runbooks"; cp "$TMP/release.md" "$R/$F"
run "$R" comprobar release
exits "afuera de git, comprobar funciona" 0

# --- comprobar: el esqueleto recién creado no pasa ---
R="$TMP/nuevo"; cp "$SKEL" "$R/$F"
run "$R" comprobar release
exits "el esqueleto sin llenar tiene problemas" 1
has "por el texto de ejemplo del título" "$out" "problema: $F:1: quedó un texto de ejemplo"

# --- comprobar: problemas ---
problema() {  # problema <nombre> <línea a cambiar> <reemplazo, o BORRAR> <texto esperado> <dónde: MISMA, NINGUNA o un patrón>
  R="$TMP/p-$RANDOM$RANDOM"; bueno "$R"
  case "$5" in
    MISMA) n=$(grep -n -F -x -- "$2" "$R/$F" | head -1 | cut -d: -f1) ;;
    NINGUNA) n="" ;;
    *) n=$(line "$R" "$5") ;;
  esac
  if [ "$3" = BORRAR ]; then del "$R" "$2"; else sub "$R" "$2" "$3"; fi
  run "$R" comprobar release
  exits "$1: sale con 1" 1
  has "$1: lo dice con su línea" "$out" "problema: $F${n:+:$n}: $4"
}
problema "estado que no existe" "- Estado: borrador" "- Estado: listo" 'el estado "listo" no es borrador, probado ni retirado' MISMA
problema "sin estado" "- Estado: borrador" BORRAR "falta la línea \"- Estado:\"" NINGUNA
problema "texto de ejemplo en el encabezado" "- Dueño: Ana" "- Dueño: <quién contesta las dudas>" "quedó un texto de ejemplo" MISMA
problema "texto de ejemplo en el nombre de un paso" "### 2. Elegir el número de versión" "### 2. <nombre del paso>" "quedó un texto de ejemplo" MISMA
problema "falta una sección" "## Dónde se traba" "## Historial de fallas" 'falta la sección "Dónde se traba"' NINGUNA
problema "número de paso salteado" "### 3. Publicar la etiqueta" "### 4. Publicar la etiqueta" "el paso dice 4 y le toca 3" MISMA
problema "paso sin tipo" "- Tipo: decisión" BORRAR "el paso 2 no dice Tipo" '^### 2\.'
problema "tipo que no existe" "- Tipo: decisión" "- Tipo: manual" 'el tipo "manual" no es fijo ni decisión' MISMA
problema "decisión sin opción por defecto" "- Por defecto: sube el parche. Sube la menor si entró un paso nuevo de la especificación." BORRAR "el paso 2 es una decisión y no dice Por defecto" '^### 2\.'
problema "paso sin comprobación" "- Comprobación: el número elegido es mayor que el de la última etiqueta." BORRAR "el paso 2 no dice Comprobación" '^### 2\.'
problema "comprobación vacía" "- Comprobación: el número elegido es mayor que el de la última etiqueta." "- Comprobación:" "el paso 2 no dice Comprobación" '^### 2\.'
problema "paso sin qué se hace" "- Qué se hace: mirar qué entró desde la última etiqueta con \`git log v0.2.0..HEAD --oneline\`." BORRAR "el paso 2 no dice Qué se hace" '^### 2\.'
problema "fila de fallas sin fecha" "| 2026-11-20 | 1 | Se etiquetó con una prueba en rojo | El paso 1 ahora va antes de elegir la versión |" "| noviembre | 1 | Se etiquetó con una prueba en rojo | El paso 1 ahora va antes de elegir la versión |" 'la fecha "noviembre" no está escrita como aaaa-mm-dd' MISMA

R="$TMP/p-probado"; bueno "$R"
sub "$R" "- Estado: borrador" "- Estado: probado"
run "$R" comprobar release
exits "probado con su corrida real pasa" 0

RI="$TMP/p-inferido"; bueno "$RI"
sub "$RI" "- Qué se hace: mirar qué entró desde la última etiqueta con \`git log v0.2.0..HEAD --oneline\`." "- Qué se hace (inferido): mirar qué entró desde la última etiqueta con \`git log v0.2.0..HEAD --oneline\`."
sub "$RI" "- Por defecto: sube el parche. Sube la menor si entró un paso nuevo de la especificación." "- Por defecto (inferido): sube el parche. Sube la menor si entró un paso nuevo de la especificación."
run "$RI" comprobar release
exits "un campo con (inferido) antes de los dos puntos sigue siendo ese campo" 0
has "y no suma problemas" "$out" "3 pasos (2 fijos, 1 decisión), 1 control humano, 0 problemas"
sub "$R" "- Última corrida real: 2026-12-10, Ana (v0.2.0)" "- Última corrida real: ninguna registrada"
run "$R" comprobar release
exits "probado sin fecha de corrida real es un problema" 1
has "lo dice" "$out" "problema: $F:$(line "$R" '^- Estado'): dice probado y \"Última corrida real\" no tiene una fecha"

R="$TMP/p-sin-pasos"; bueno "$R"
awk '/^### / { skip = 1 } /^## Qué sale/ { skip = 0 } !skip { print }' "$R/$F" > "$TMP/sub" && cp "$TMP/sub" "$R/$F"
run "$R" comprobar release
exits "un runbook sin pasos es un problema" 1
has "lo dice en la sección" "$out" "problema: $F:$(line "$R" '^## Pasos'): no tiene ningún paso"
has "en singular y plural" "$out" "0 pasos (0 fijos, 0 decisiones), 0 controles humanos, 1 problema, 0 avisos"

R="$TMP/p-bloque"; bueno "$R"
sub "$R" '  git tag -a v0.3.0 -m "Versión 0.3.0"' '### 9. Esto es un comentario adentro del bloque'
run "$R" comprobar release
exits "un título adentro de un bloque de código no es un paso" 0

# --- comprobar: avisos ---
R="$TMP/a-control"; bueno "$R"
del "$R" '- Control humano: antes del push, la persona mira `git log -3 --stat` y dice que sí.'
run "$R" comprobar release
exits "un paso que publica sin control humano es un aviso, no un problema" 0
has "nombra el paso y por qué" "$out" "aviso: $F:$(line "$R" '^### 3\.'): el paso 3 publica o borra (git push) y no tiene Control humano"
has "en singular, y ya no cuenta controles" "$out" "0 controles humanos, 0 problemas, 1 aviso"

R="$TMP/a-si-falla"; bueno "$R"
del "$R" "- Si falla: no se sigue; se arregla en una rama."
run "$R" comprobar release
has "un paso sin Si falla es un aviso" "$out" "aviso: $F:$(line "$R" '^### 1\.'): el paso 1 no dice Si falla"

R="$TMP/a-huecos"; bueno "$R"
sub "$R" "- Última prueba de huecos: 2026-12-21, 2 preguntas" "- Última prueba de huecos: ninguna"
run "$R" comprobar release
has "sin prueba de huecos es un aviso" "$out" "aviso: $F:$(line "$R" '^- Última prueba'): todavía no pasó la prueba de huecos"

R="$TMP/a-secreto"; bueno "$R"
sub "$R" "- Antes de empezar: permiso de push y el árbol limpio." "- Antes de empezar: el token del registro, NPM_TOKEN=npm_a1B2c3D4e5F6g7H8i9J0k1L2"
run "$R" comprobar release
exits "algo que parece una credencial es un aviso" 0
has "dice la línea" "$out" "aviso: $F:$(line "$R" '^- Antes de empezar'): parece una credencial copiada"
hasnt "y no repite el valor" "$out" "a1B2c3D4"
sub "$R" "- Antes de empezar: el token del registro, NPM_TOKEN=npm_a1B2c3D4e5F6g7H8i9J0k1L2" "- Antes de empezar: entrar a GitHub con ghp_a1B2c3D4e5F6g7H8i9J0k1L2m3N4"
run "$R" comprobar release
has "una credencial con prefijo conocido avisa aunque no tenga nombre" "$out" "parece una credencial copiada"
sub "$R" "- Antes de empezar: entrar a GitHub con ghp_a1B2c3D4e5F6g7H8i9J0k1L2m3N4" "- Antes de empezar: el token del registro, NPM_TOKEN=npm_a1B2c3D4e5F6g7H8i9J0k1L2"
sub "$R" "- Antes de empezar: el token del registro, NPM_TOKEN=npm_a1B2c3D4e5F6g7H8i9J0k1L2" '- Antes de empezar: el token del registro está en la variable `NPM_TOKEN`; lo da Ana.'
run "$R" comprobar release
has "nombrar dónde está la credencial no avisa" "$out" "0 problemas, 0 avisos"

# --- lista y comprobar no escriben nada; el script no tiene finales de línea de Windows ---
R="$TMP/bien"
antes=$(sum "$R")
run "$R" lista; run "$R" comprobar release
is "no cambian ningún archivo" "$(sum "$R")" "$antes"
is "el script no tiene retornos de carro" "$(tr -cd '\r' < "$SCRIPT" 2>/dev/null | wc -c | tr -d ' ')" "0"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; fi
[ "$fails" -eq 0 ]
