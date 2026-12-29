#!/usr/bin/env bash
# Prueba de comportamiento de contrato.sh, el script con el que contract-first lee las fronteras
# de docs/contratos.md y mira, en una rama, si el contrato cambió antes que el código: arma
# proyectos temporales, rompe una cosa por vez y mira el código de salida y lo que imprime.
# Uso (en Windows, desde Git Bash): bash tests/contrato.test.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/skills/contract-first/contrato.sh"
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
sum() { (cd "$1" && find . -type f -not -path './.git/*' | sort | xargs -d '\n' cat | cksum; git -C "$1" status --short | cksum); }

# doc <repo>: los contratos de un proyecto con una frontera.
doc() {
  cat > "$1/docs/contratos.md" <<'EOF'
# Contratos

## Fronteras

| Frontera | Contrato | Proveedor | Consumidores | Verificación del proveedor | Verificación del consumidor |
|---|---|---|---|---|---|
| API de turnos | `api/turnos.schema.json` | `src/servidor.js` | `web`; la app de la secretaria (otro repo) | `tests/contrato.test.js` | `web/tests/contrato.test.js` |
EOF
}
# new <repo>: un proyecto con su contrato, sus dos lados y la verificación de cada uno, en main.
new() {
  mkdir -p "$1/api" "$1/src" "$1/web/tests" "$1/tests" "$1/docs"
  git init -q -b main "$1"
  git -C "$1" config user.email prueba@example.com
  git -C "$1" config user.name "Ana Prueba"
  git -C "$1" config core.autocrlf false
  printf '%s\n' '{' '  "type": "object",' '  "required": ["id", "fecha", "estado"],' '  "properties": {' \
    '    "id": { "type": "integer" },' '    "fecha": { "type": "string" },' \
    '    "estado": { "enum": ["reservado", "cancelado"] }' '  }' '}' > "$1/api/turnos.schema.json"
  printf '%s\n' '// Las rutas.' 'export const rutas = ["/turnos"];' > "$1/src/servidor.js"
  printf '%s\n' '// Reglas.' 'export const DOS_HORAS = 2;' > "$1/src/turnos.js"
  printf '%s\n' '// La lista de la web.' 'export const fila = (t) => t.id;' > "$1/web/turnos.js"
  printf '%s\n' '// Compara la respuesta real con api/turnos.schema.json.' 'const contrato = "../api/turnos.schema.json";' > "$1/tests/contrato.test.js"
  printf '%s\n' '// Compara los datos de prueba de la web con el contrato.' 'const contrato = "../../api/turnos.schema.json";' > "$1/web/tests/contrato.test.js"
  doc "$1"
  git -C "$1" add -A
  git -C "$1" commit -q -m "feat: Proyecto con su contrato"
}
commit() { git -C "$1" add -A && git -C "$1" commit -q -m "$2"; }
# row <repo> <fila nueva>: cambia la fila de la frontera por otra.
row() {
  awk -v r="$2" '/^\| API de turnos / { print r; next } { print }' "$1/docs/contratos.md" > "$1/docs/c.tmp" && mv "$1/docs/c.tmp" "$1/docs/contratos.md"
}
CONTRATO='`api/turnos.schema.json`'; PROV='`src/servidor.js`'; CONS='`web`; la app de la secretaria (otro repo)'
VP='`tests/contrato.test.js`'; VC='`web/tests/contrato.test.js`'

if [ ! -f "$SCRIPT" ]; then echo "FALLA no existe $SCRIPT"; echo "1 falla."; exit 1; fi

echo "== uso =="
mkdir "$TMP/sin-git"
run "$TMP/sin-git"
exits "afuera de un repo sale con 4" 4
has "afuera de un repo lo dice" "$out" "No es un repositorio git"
new "$TMP/uso"
run "$TMP/uso" nada
exits "un comando que no existe sale con 5" 5
has "un comando que no existe muestra el uso" "$out" "Uso: contrato.sh"
run "$TMP/uso" comprobar de-mas
exits "un argumento de más sale con 5" 5
run "$TMP/uso" rama --base
exits "--base sin rama sale con 5" 5

echo "== estado sin documento =="
new "$TMP/sin-doc"; rm "$TMP/sin-doc/docs/contratos.md"
printf 'openapi: 3.1.0\n' > "$TMP/sin-doc/api/openapi.yaml"
before=$(sum "$TMP/sin-doc")
run "$TMP/sin-doc"
exits "estado sin documento sale con 0" 0
has "estado sin documento lo dice" "$out" "no existe docs/contratos.md"
has "estado sin documento nombra crear" "$out" "contrato.sh crear"
has "estado sin documento lista lo que parece un contrato" "$out" "api/openapi.yaml"
has "estado sin documento lista el esquema" "$out" "api/turnos.schema.json"
is "estado no escribe nada" "$(sum "$TMP/sin-doc")" "$before"
run "$TMP/sin-doc" comprobar
exits "comprobar sin documento sale con 2" 2
has "comprobar sin documento lo dice" "$out" "no hay nada que comprobar"

echo "== crear =="
run "$TMP/sin-doc" crear
exits "crear sale con 0" 0
has "crear dice qué creó" "$out" "creado: docs/contratos.md"
made=$(cat "$TMP/sin-doc/docs/contratos.md")
has "el esqueleto tiene la sección de fronteras" "$made" "## Fronteras"
has "el esqueleto tiene la tabla de fronteras" "$made" "| Frontera | Contrato | Proveedor | Consumidores | Verificación del proveedor | Verificación del consumidor |"
has "el esqueleto tiene la sección de compatibilidad" "$made" "## Compatibilidad"
has "el esqueleto dice cómo se marca lo que queda por quitar" "$made" "marcado \`deprecated\` en el contrato"
is "el esqueleto termina en LF" "$(tr -cd '\r' < "$TMP/sin-doc/docs/contratos.md" | wc -c | tr -d ' ')" "0"
run "$TMP/sin-doc" comprobar
exits "comprobar con el esqueleto vacío sale con 2" 2
has "comprobar con el esqueleto vacío dice que no hay filas" "$out" "no tiene filas"
run "$TMP/sin-doc"
exits "estado con el esqueleto vacío sale con 0" 0
has "estado con el esqueleto vacío dice cero" "$out" "fronteras: 0"
before=$(sum "$TMP/sin-doc")
run "$TMP/sin-doc" crear
exits "crear con el documento ya escrito sale con 3" 3
has "crear con el documento ya escrito lo dice" "$out" "ya existe"
is "crear no pisa el documento" "$(sum "$TMP/sin-doc")" "$before"
new "$TMP/sin-docs"; rm -rf "$TMP/sin-docs/docs"
run "$TMP/sin-docs" crear
exits "crear sin la carpeta docs sale con 0" 0
[ -f "$TMP/sin-docs/docs/contratos.md" ] && ok "crear sin la carpeta docs escribe el archivo" || bad "crear sin la carpeta docs no escribió el archivo"

echo "== estado =="
new "$TMP/estado"
printf 'syntax = "proto3";\n' > "$TMP/estado/api/viejo.proto"
before=$(sum "$TMP/estado")
run "$TMP/estado" estado
exits "estado sale con 0" 0
has "estado nombra el documento" "$out" "contratos: docs/contratos.md"
has "estado cuenta las fronteras" "$out" "fronteras: 1"
has "estado nombra la frontera con su contrato y sus líneas" "$out" 'API de turnos: `api/turnos.schema.json` (9 líneas)'
has "estado dice quién provee" "$out" 'proveedor: `src/servidor.js`'
has "estado dice quién consume, también lo de afuera" "$out" 'la app de la secretaria (otro repo)'
hasnt "estado sin nada marcado no habla de quitar" "$out" "por quitar"
has "estado lista lo que parece un contrato y nadie nombra" "$out" "ninguna frontera los nombra: api/viejo.proto"
hasnt "estado no lista como suelto el contrato de una frontera" "$out" "nombra: api/turnos.schema.json"
is "estado con documento no escribe nada" "$(sum "$TMP/estado")" "$before"
rm "$TMP/estado/api/turnos.schema.json"
run "$TMP/estado"
has "estado dice que el contrato no existe" "$out" '`api/turnos.schema.json` (no existe)'

echo "== estado: lo marcado para quitar =="
new "$TMP/marcado"
sed -i 's/    "fecha": { "type": "string" },/    "fecha": { "type": "string", "deprecated": true, "description": "Se quita cuando la app publique su versión 3" },/' "$TMP/marcado/api/turnos.schema.json"
run "$TMP/marcado"
has "estado lista la línea marcada deprecated" "$out" 'API de turnos: 1 línea marcada `deprecated`, por quitar (api/turnos.schema.json:6)'
sed -i 's/    "id": { "type": "integer" },/    "id": { "type": "integer", "Deprecated": true },/' "$TMP/marcado/api/turnos.schema.json"
run "$TMP/marcado"
has "estado cuenta dos líneas marcadas, sin mirar mayúsculas" "$out" '2 líneas marcadas `deprecated`, por quitar (api/turnos.schema.json:5, api/turnos.schema.json:6)'
run "$TMP/marcado" comprobar
exits "lo marcado para quitar no es un problema" 0

echo "== comprobar =="
new "$TMP/bien"
before=$(sum "$TMP/bien")
run "$TMP/bien" comprobar
exits "un proyecto que cumple sale con 0" 0
has "un proyecto que cumple lo dice" "$out" "contratos: sin problemas (1 frontera)"
hasnt "un proyecto que cumple no da problemas" "$out" "problema:"
is "comprobar no escribe nada" "$(sum "$TMP/bien")" "$before"

new "$TMP/sin-contrato"; row "$TMP/sin-contrato" "| API de turnos | el esquema de la API | $PROV | $CONS | $VP | $VC |"
run "$TMP/sin-contrato" comprobar
exits "una frontera sin ruta de contrato sale con 1" 1
has "una frontera sin ruta de contrato se nombra" "$out" "problema: docs/contratos.md: la frontera API de turnos no nombra su contrato"
has "con problemas, los cuenta" "$out" "1 problema."

new "$TMP/dos-contratos"; row "$TMP/dos-contratos" "| API de turnos | $CONTRATO y \`docs/contratos.md\` | $PROV | $CONS | $VP | $VC |"
run "$TMP/dos-contratos" comprobar
exits "una frontera con dos contratos sale con 1" 1
has "una frontera con dos contratos se nombra" "$out" "nombra más de un contrato"

new "$TMP/contrato-falta"; rm "$TMP/contrato-falta/api/turnos.schema.json"
run "$TMP/contrato-falta" comprobar
exits "un contrato que no existe sale con 1" 1
has "un contrato que no existe se nombra" "$out" 'el contrato de la frontera API de turnos, `api/turnos.schema.json`, no existe'

new "$TMP/sin-proveedor"; row "$TMP/sin-proveedor" "| API de turnos | $CONTRATO | | $CONS | $VP | $VC |"
run "$TMP/sin-proveedor" comprobar
exits "una frontera sin proveedor sale con 1" 1
has "una frontera sin proveedor se nombra" "$out" "la frontera API de turnos no dice quién provee"

new "$TMP/sin-consumidor"; row "$TMP/sin-consumidor" "| API de turnos | $CONTRATO | $PROV | | $VP | $VC |"
run "$TMP/sin-consumidor" comprobar
exits "una frontera sin consumidores sale con 1" 1
has "una frontera sin consumidores se nombra" "$out" "la frontera API de turnos no dice quién consume"

new "$TMP/proveedor-falta"; row "$TMP/proveedor-falta" "| API de turnos | $CONTRATO | \`src/api.js\` | $CONS | $VP | $VC |"
run "$TMP/proveedor-falta" comprobar
exits "un proveedor que no existe sale con 1" 1
has "un proveedor que no existe se nombra" "$out" 'la frontera API de turnos nombra `src/api.js`, que no existe'

new "$TMP/consumidor-falta"; row "$TMP/consumidor-falta" "| API de turnos | $CONTRATO | $PROV | \`web\`; \`acme/turnos-secretaria\` | $VP | $VC |"
run "$TMP/consumidor-falta" comprobar
exits "un consumidor que no existe sale con 1" 1
has "un consumidor que no existe se nombra" "$out" 'nombra `acme/turnos-secretaria`, que no existe'
has "un consumidor que no existe dice cómo va lo de afuera" "$out" "sin comillas invertidas"

new "$TMP/afuera"; row "$TMP/afuera" "| API de turnos | $CONTRATO | $PROV | la app de la secretaria (otro repo) | $VP | la corre el equipo de la app en su repo |"
run "$TMP/afuera" comprobar
exits "un consumidor de afuera, con su verificación en texto, sale con 0" 0

new "$TMP/sin-vp"; row "$TMP/sin-vp" "| API de turnos | $CONTRATO | $PROV | $CONS | | $VC |"
run "$TMP/sin-vp" comprobar
exits "sin verificación del proveedor sale con 1" 1
has "sin verificación del proveedor se nombra" "$out" "la frontera API de turnos no dice cómo se verifica el proveedor"

new "$TMP/sin-vc"; row "$TMP/sin-vc" "| API de turnos | $CONTRATO | $PROV | $CONS | $VP | |"
run "$TMP/sin-vc" comprobar
exits "sin verificación del consumidor sale con 1" 1
has "sin verificación del consumidor se nombra" "$out" "la frontera API de turnos no dice cómo se verifica el consumidor"

new "$TMP/vp-falta"; rm "$TMP/vp-falta/tests/contrato.test.js"
run "$TMP/vp-falta" comprobar
exits "una verificación que todavía no existe sale con 1" 1
has "una verificación que todavía no existe se nombra" "$out" 'nombra `tests/contrato.test.js`, que no existe'
hasnt "una verificación que no existe no se busca adentro" "$out" "no nombra el archivo del contrato"

new "$TMP/vp-copia"; printf '%s\n' '// Compara con una copia del esquema.' 'const esquema = { type: "object" };' > "$TMP/vp-copia/tests/contrato.test.js"
run "$TMP/vp-copia" comprobar
exits "una verificación del proveedor que no nombra el contrato sale con 1" 1
has "una verificación del proveedor que no nombra el contrato se nombra" "$out" 'la verificación del proveedor de la frontera API de turnos no nombra el archivo del contrato (`turnos.schema.json`)'
has "dice en qué archivos buscó" "$out" '`tests/contrato.test.js`'

new "$TMP/vc-copia"; printf '%s\n' '// Compara con el mock de siempre.' > "$TMP/vc-copia/web/tests/contrato.test.js"
run "$TMP/vc-copia" comprobar
exits "una verificación del consumidor que no nombra el contrato sale con 1" 1
has "una verificación del consumidor que no nombra el contrato se nombra" "$out" "la verificación del consumidor de la frontera API de turnos no nombra el archivo del contrato"

new "$TMP/vp-apoyo"
printf '%s\n' 'import { validar } from "./apoyo/validar.js";' > "$TMP/vp-apoyo/tests/contrato.test.js"
mkdir "$TMP/vp-apoyo/tests/apoyo"; printf '%s\n' 'const contrato = "../../api/turnos.schema.json";' > "$TMP/vp-apoyo/tests/apoyo/validar.js"
run "$TMP/vp-apoyo" comprobar
exits "un test que valida con un archivo de apoyo que la celda no nombra sale con 1" 1
row "$TMP/vp-apoyo" "| API de turnos | $CONTRATO | $PROV | $CONS | \`tests/contrato.test.js\`, con \`tests/apoyo/validar.js\` | $VC |"
run "$TMP/vp-apoyo" comprobar
exits "alcanza con que uno de los archivos de la celda nombre el contrato" 0

new "$TMP/vp-carpeta"; row "$TMP/vp-carpeta" "| API de turnos | $CONTRATO | $PROV | $CONS | \`tests\` | \`web/tests\` |"
run "$TMP/vp-carpeta" comprobar
exits "una verificación dada como carpeta se busca adentro" 0

new "$TMP/repetido"
awk -v r="| Avisos | $CONTRATO | \`src/turnos.js\` | \`web\` | $VP | $VC |" '{ print } /^\| API de turnos / { print r }' "$TMP/repetido/docs/contratos.md" > "$TMP/repetido/docs/c.tmp" && mv "$TMP/repetido/docs/c.tmp" "$TMP/repetido/docs/contratos.md"
run "$TMP/repetido" comprobar
exits "un contrato en dos fronteras sale con 1" 1
has "un contrato en dos fronteras se nombra" "$out" '`api/turnos.schema.json` es el contrato de dos fronteras: API de turnos y Avisos'

new "$TMP/sin-columnas"
sed -i 's/| Frontera | Contrato | Proveedor |/| Frontera | Archivo | Proveedor |/' "$TMP/sin-columnas/docs/contratos.md"
run "$TMP/sin-columnas" comprobar
exits "una tabla sin sus columnas sale con 2" 2
has "una tabla sin sus columnas lo dice" "$out" "no tiene una tabla de Fronteras con las columnas"
run "$TMP/sin-columnas"
exits "estado con una tabla sin sus columnas sale con 0" 0

new "$TMP/cerca"
cat > "$TMP/cerca/docs/contratos.md" <<'EOF'
# Contratos

## Fronteras

Un ejemplo, que no es la regla:

```markdown
| Frontera | Contrato | Proveedor | Consumidores | Verificación del proveedor | Verificación del consumidor |
|---|---|---|---|---|---|
| Ejemplo | `no/existe.json` | `nada` | `nadie` | `x` | `y` |
```
EOF
run "$TMP/cerca" comprobar
exits "una tabla adentro de un bloque de código no es la regla" 2

new "$TMP/crlf"
sed -i 's/$/\r/' "$TMP/crlf/docs/contratos.md"
run "$TMP/crlf" comprobar
exits "un documento con CRLF se lee igual" 0
has "un documento con CRLF cuenta su frontera" "$out" "1 frontera"

new "$TMP/columnas-en-otro-orden"
cat > "$TMP/columnas-en-otro-orden/docs/contratos.md" <<'EOF'
## Fronteras

| Contrato | Frontera | Notas | Consumidores | Proveedor | Verificación del consumidor | Verificación del proveedor |
|---|---|---|---|---|---|---|
| `api/turnos.schema.json` | API de turnos | la primera | `web` | `src/servidor.js` | `web/tests/contrato.test.js` | `tests/contrato.test.js` |
EOF
run "$TMP/columnas-en-otro-orden" comprobar
exits "las columnas se encuentran por su título, en cualquier orden" 0

echo "== instalar =="
new "$TMP/instalar"
run "$TMP/instalar" instalar
exits "instalar sale con 0" 0
has "instalar dice dónde lo copió" "$out" "copiado: .claude/agent-workflow/contrato.sh"
has "instalar da el comando para CLAUDE.md" "$out" "bash .claude/agent-workflow/contrato.sh comprobar"
cmp -s "$SCRIPT" "$TMP/instalar/.claude/agent-workflow/contrato.sh" && ok "la copia es igual al script" || bad "la copia no es igual al script"
run "$TMP/instalar" instalar
has "instalar dos veces dice que ya está" "$out" "ya está: .claude/agent-workflow/contrato.sh"
echo "# viejo" > "$TMP/instalar/.claude/agent-workflow/contrato.sh"
run "$TMP/instalar" instalar
has "instalar sobre una copia vieja la actualiza" "$out" "actualizado: .claude/agent-workflow/contrato.sh"
cmp -s "$SCRIPT" "$TMP/instalar/.claude/agent-workflow/contrato.sh" && ok "la copia actualizada es igual al script" || bad "la copia actualizada no es igual al script"
out=$(cd "$TMP/instalar" && bash .claude/agent-workflow/contrato.sh comprobar 2>&1); code=$?
exits "la copia instalada comprueba el proyecto" 0
has "la copia instalada dice que no hay problemas" "$out" "contratos: sin problemas (1 frontera)"

echo "== rama: dónde no hay nada que mirar =="
new "$TMP/en-main"
run "$TMP/en-main" rama
exits "en la rama principal sale con 2" 2
has "en la rama principal lo dice" "$out" "Estás en la rama base (main)"
git -C "$TMP/en-main" checkout -q --detach
run "$TMP/en-main" rama
exits "con HEAD suelto sale con 2" 2
has "con HEAD suelto lo dice" "$out" "HEAD no está en una rama"
new "$TMP/sin-base"; git -C "$TMP/sin-base" branch -q -m main tronco; git -C "$TMP/sin-base" checkout -q -b feat/x
run "$TMP/sin-base" rama
exits "sin poder resolver la base sale con 6" 6
has "sin poder resolver la base dice cómo pasarla" "$out" "rama --base"
run "$TMP/sin-base" rama --base tronco
exits "con --base sale con 0" 0
run "$TMP/sin-base" rama --base no-existe
exits "con una base que no existe sale con 6" 6
mkdir -p "$TMP/sin-base/.claude/hooks"; printf '%s\n' '#!/usr/bin/env bash' 'MAIN=tronco' > "$TMP/sin-base/.claude/hooks/guard-git.sh"
run "$TMP/sin-base" rama
exits "la base sale de MAIN= de guard-git.sh" 0
has "dice contra qué rama mira" "$out" "contra tronco"
new "$TMP/rama-sin-doc"; git -C "$TMP/rama-sin-doc" checkout -q -b feat/x; rm "$TMP/rama-sin-doc/docs/contratos.md"
run "$TMP/rama-sin-doc" rama
exits "rama sin documento sale con 2" 2

echo "== rama: el orden =="
# branch <repo>: un proyecto bueno, parado en una rama nueva.
branch() { new "$1"; git -C "$1" checkout -q -b feat/x; }
contract_change() { sed -i 's/"required": \["id", "fecha", "estado"\]/"required": ["id", "fecha", "estado", "profesional"]/' "$1/api/turnos.schema.json"; }

branch "$TMP/no-cambio"
echo '// otra ruta' >> "$TMP/no-cambio/src/servidor.js"; commit "$TMP/no-cambio" "feat: Suma una ruta"
before=$(sum "$TMP/no-cambio")
run "$TMP/no-cambio" rama
exits "si el contrato no cambió, sale con 0" 0
has "si el contrato no cambió, lo dice" "$out" "API de turnos: el contrato no cambió en esta rama"
has "si el contrato no cambió, cuenta el código de la frontera que sí" "$out" "1 archivo de código de sus dos lados sí"
is "rama no escribe nada" "$(sum "$TMP/no-cambio")" "$before"

branch "$TMP/nada"
echo '// reglas' >> "$TMP/nada/src/turnos.js"; commit "$TMP/nada" "feat: Cambia una regla"
run "$TMP/nada" rama
has "si no cambió ni el contrato ni la frontera, lo dice sin más" "$out" "API de turnos: el contrato no cambió en esta rama."
hasnt "el código de afuera de la frontera no cuenta" "$out" "de sus dos lados"

branch "$TMP/primero"
contract_change "$TMP/primero"; commit "$TMP/primero" "docs: Suma profesional al contrato"
c1=$(git -C "$TMP/primero" rev-parse --short HEAD)
echo '// profesional' >> "$TMP/primero/src/servidor.js"; commit "$TMP/primero" "feat: Manda el profesional"
echo '// profesional' >> "$TMP/primero/web/turnos.js"; commit "$TMP/primero" "feat: Muestra el profesional"
run "$TMP/primero" rama
exits "contrato primero y código después sale con 0" 0
has "contrato primero: lo dice con su commit" "$out" "API de turnos: el contrato cambió primero ($c1)"
has "contrato primero: cuenta los commits de código que vinieron después" "$out" "2 commits de código de la frontera después"
has "sin problemas, lo dice" "$out" "rama: sin problemas de orden"
has "dice la rama y la base" "$out" "feat/x contra main"

branch "$TMP/despues"
echo '// profesional' >> "$TMP/despues/src/servidor.js"; commit "$TMP/despues" "feat: Manda el profesional"
c1=$(git -C "$TMP/despues" rev-parse --short HEAD)
contract_change "$TMP/despues"; commit "$TMP/despues" "docs: Suma profesional al contrato"
c2=$(git -C "$TMP/despues" rev-parse --short HEAD)
run "$TMP/despues" rama
exits "código primero y contrato después sale con 1" 1
has "código primero: nombra el commit, su mensaje y el del contrato" "$out" "problema: API de turnos: el commit $c1 (feat: Manda el profesional) cambió código de la frontera antes que el contrato ($c2)"
has "código primero: nombra el archivo" "$out" "src/servidor.js"
has "con problemas de orden, los cuenta" "$out" "1 problema."

branch "$TMP/consumidor-antes"
echo '// profesional' >> "$TMP/consumidor-antes/web/turnos.js"; commit "$TMP/consumidor-antes" "fix: Muestra el profesional"
contract_change "$TMP/consumidor-antes"; commit "$TMP/consumidor-antes" "docs: Suma profesional al contrato"
run "$TMP/consumidor-antes" rama
exits "el código del consumidor antes que el contrato también sale con 1" 1
has "el código del consumidor antes que el contrato se nombra" "$out" "web/turnos.js"

for tipo in "refactor: Ordena las rutas" "refactor(api): Ordena las rutas" "test: Fija lo que hace hoy" "chore: Ajusta el formato" "docs: Comenta las rutas" "style: Espacios" "build: Script" "ci: Flujo"; do
  d="$TMP/antes-$(printf '%s' "$tipo" | tr -c 'a-z' '-')"
  branch "$d"
  echo '// orden' >> "$d/src/servidor.js"; commit "$d" "$tipo"
  contract_change "$d"; commit "$d" "docs: Suma profesional al contrato"
  run "$d" rama
  exits "un commit '${tipo%%:*}' antes del contrato no es un problema" 0
done

for tipo in "feat!: Cambia las rutas" "Ordena las rutas" "refactorizar: Ordena" "perf: Más rápido"; do
  d="$TMP/malo-$(printf '%s' "$tipo" | tr -c 'a-z' '-')"
  branch "$d"
  echo '// orden' >> "$d/src/servidor.js"; commit "$d" "$tipo"
  contract_change "$d"; commit "$d" "docs: Suma profesional al contrato"
  run "$d" rama
  exits "un commit '$tipo' antes del contrato es un problema" 1
done

branch "$TMP/mezclado"
contract_change "$TMP/mezclado"; echo '// profesional' >> "$TMP/mezclado/src/servidor.js"; commit "$TMP/mezclado" "feat: Suma el profesional"
c1=$(git -C "$TMP/mezclado" rev-parse --short HEAD)
run "$TMP/mezclado" rama
exits "el contrato y el código en el mismo commit sale con 1" 1
has "el contrato y el código en el mismo commit se nombra" "$out" "problema: API de turnos: el commit $c1 cambia el contrato junto con código de la frontera (src/servidor.js): el contrato va solo, antes"

branch "$TMP/con-docs"
contract_change "$TMP/con-docs"; echo 'nota' >> "$TMP/con-docs/docs/contratos.md"; echo '{}' > "$TMP/con-docs/package.json"
commit "$TMP/con-docs" "docs: Suma profesional al contrato"
echo '// profesional' >> "$TMP/con-docs/src/servidor.js"; commit "$TMP/con-docs" "feat: Manda el profesional"
run "$TMP/con-docs" rama
exits "el contrato junto con documentos y configuración no es un problema" 0

branch "$TMP/afuera-antes"
echo '// reglas' >> "$TMP/afuera-antes/src/turnos.js"; commit "$TMP/afuera-antes" "feat: Cambia una regla"
contract_change "$TMP/afuera-antes"; commit "$TMP/afuera-antes" "docs: Suma profesional al contrato"
run "$TMP/afuera-antes" rama
exits "código de afuera de la frontera antes del contrato no es un problema" 0

branch "$TMP/no-codigo-antes"
echo 'notas' > "$TMP/no-codigo-antes/web/LEEME.md"; commit "$TMP/no-codigo-antes" "feat: Notas de la web"
contract_change "$TMP/no-codigo-antes"; commit "$TMP/no-codigo-antes" "docs: Suma profesional al contrato"
run "$TMP/no-codigo-antes" rama
exits "un archivo que no es código, en la carpeta de un lado, no cuenta" 0

new "$TMP/contrato-adentro"
git -C "$TMP/contrato-adentro" mv api/turnos.schema.json src/turnos.schema.json
sed -i 's#api/turnos.schema.json#src/turnos.schema.json#; s#`src/servidor.js`#`src`#' "$TMP/contrato-adentro/docs/contratos.md"
commit "$TMP/contrato-adentro" "chore: Mueve el contrato"
git -C "$TMP/contrato-adentro" checkout -q -b feat/x
sed -i 's/"required": \["id", "fecha", "estado"\]/"required": ["id"]/' "$TMP/contrato-adentro/src/turnos.schema.json"; commit "$TMP/contrato-adentro" "docs: Cambia el contrato"
echo '// x' >> "$TMP/contrato-adentro/src/servidor.js"; commit "$TMP/contrato-adentro" "feat: Sigue al contrato"
run "$TMP/contrato-adentro" rama
exits "el contrato adentro de la carpeta del proveedor no cuenta como código" 0
has "el contrato adentro de la carpeta del proveedor: cambió primero" "$out" "el contrato cambió primero"

branch "$TMP/solo-contrato"
contract_change "$TMP/solo-contrato"; commit "$TMP/solo-contrato" "docs: Suma profesional al contrato"
run "$TMP/solo-contrato" rama
exits "el contrato cambiado y ningún código después sale con 0" 0
has "el contrato cambiado y ningún código después lo dice" "$out" "ningún commit posterior toca código de la frontera"

branch "$TMP/merge"
git -C "$TMP/merge" checkout -q main
echo '// en main' >> "$TMP/merge/src/servidor.js"; commit "$TMP/merge" "feat: Otra cosa, en main"
git -C "$TMP/merge" checkout -q feat/x
git -C "$TMP/merge" merge -q --no-edit main
contract_change "$TMP/merge"; commit "$TMP/merge" "docs: Suma profesional al contrato"
echo '// profesional' >> "$TMP/merge/web/turnos.js"; commit "$TMP/merge" "feat: Muestra el profesional"
run "$TMP/merge" rama
exits "lo que llega de la base por un merge no cuenta como código de la rama" 0

echo "== rama: sin commitear =="
branch "$TMP/sc-los-dos"
contract_change "$TMP/sc-los-dos"; echo '// profesional' >> "$TMP/sc-los-dos/src/servidor.js"
run "$TMP/sc-los-dos" rama
exits "el contrato y el código cambiados sin commitear sale con 1" 1
has "el contrato y el código cambiados sin commitear se nombra" "$out" "problema: API de turnos: el contrato y código de la frontera (src/servidor.js) están cambiados sin commitear: el contrato se commitea solo, antes"

branch "$TMP/sc-contrato"
contract_change "$TMP/sc-contrato"
run "$TMP/sc-contrato" rama
exits "solo el contrato sin commitear sale con 0" 0
has "solo el contrato sin commitear avisa" "$out" "aviso: API de turnos: el contrato tiene cambios sin commitear"

branch "$TMP/sc-nuevo"
contract_change "$TMP/sc-nuevo"; printf '%s\n' '// nuevo' > "$TMP/sc-nuevo/web/detalle.js"
run "$TMP/sc-nuevo" rama
exits "el contrato sin commitear y un archivo nuevo de un lado sale con 1" 1
has "el archivo nuevo de un lado se nombra" "$out" "web/detalle.js"

branch "$TMP/sc-codigo-antes"
echo '// profesional' >> "$TMP/sc-codigo-antes/src/servidor.js"; commit "$TMP/sc-codigo-antes" "feat: Manda el profesional"
contract_change "$TMP/sc-codigo-antes"
run "$TMP/sc-codigo-antes" rama
exits "código commiteado y el contrato sin commitear sale con 1" 1
has "código commiteado y el contrato sin commitear se nombra" "$out" "cambió código de la frontera antes que el contrato (sin commitear)"

branch "$TMP/sc-codigo-despues"
contract_change "$TMP/sc-codigo-despues"; commit "$TMP/sc-codigo-despues" "docs: Suma profesional al contrato"
echo '// profesional' >> "$TMP/sc-codigo-despues/src/servidor.js"
run "$TMP/sc-codigo-despues" rama
exits "el contrato commiteado y el código sin commitear sale con 0" 0
has "el código sin commitear cuenta como posterior" "$out" "el contrato cambió primero"

echo "== rama: lo quitado =="
branch "$TMP/quitado"
sed -i 's/"estado": { "enum": \["reservado", "cancelado"\] }/"estado": { "enum": ["reservado"] }/' "$TMP/quitado/api/turnos.schema.json"
sed -i '/"fecha": { "type": "string" },/d' "$TMP/quitado/api/turnos.schema.json"
commit "$TMP/quitado" "docs: Cambia el contrato"
run "$TMP/quitado" rama
exits "líneas quitadas con el orden bien sale con 0" 0
has "cuenta las líneas quitadas o cambiadas" "$out" "API de turnos: 2 líneas del contrato quitadas o cambiadas desde main"
has "pide decir de cada una si es compatible" "$out" "compatible o incompatible"
has "nombra la línea quitada con su número de antes" "$out" 'api/turnos.schema.json:6:     "fecha": { "type": "string" },'
has "nombra la línea cambiada con su texto de antes" "$out" 'api/turnos.schema.json:7:     "estado": { "enum": ["reservado", "cancelado"] }'

branch "$TMP/agregado"
sed -i 's/    "fecha": { "type": "string" },/    "fecha": { "type": "string" },\n    "profesional": { "type": "string" },/' "$TMP/agregado/api/turnos.schema.json"
commit "$TMP/agregado" "docs: Suma profesional al contrato"
run "$TMP/agregado" rama
has "si solo se agregó, lo dice" "$out" "API de turnos: ninguna línea del contrato quitada ni cambiada desde main"
hasnt "si solo se agregó, no lista nada" "$out" "api/turnos.schema.json:"

branch "$TMP/blanco"
awk 'NR == 1 { print; print ""; next } { print }' "$TMP/blanco/api/turnos.schema.json" > "$TMP/blanco/api/c.tmp" && mv "$TMP/blanco/api/c.tmp" "$TMP/blanco/api/turnos.schema.json"; commit "$TMP/blanco" "docs: Línea en blanco"
git -C "$TMP/blanco" checkout -q main; git -C "$TMP/blanco" merge -q --ff-only feat/x; git -C "$TMP/blanco" checkout -q -b feat/y
sed -i '2d' "$TMP/blanco/api/turnos.schema.json"; commit "$TMP/blanco" "docs: Saca la línea en blanco"
run "$TMP/blanco" rama
has "una línea en blanco quitada no se lista" "$out" "ninguna línea del contrato quitada ni cambiada"

branch "$TMP/nuevo"
git -C "$TMP/nuevo" checkout -q main
git -C "$TMP/nuevo" rm -q api/turnos.schema.json; commit "$TMP/nuevo" "chore: Todavía sin contrato"
git -C "$TMP/nuevo" checkout -q -b feat/z
mkdir -p "$TMP/nuevo/api"; echo '{ "type": "object" }' > "$TMP/nuevo/api/turnos.schema.json"; commit "$TMP/nuevo" "docs: Escribe el contrato"
run "$TMP/nuevo" rama
exits "un contrato nuevo en la rama sale con 0" 0
has "un contrato nuevo en la rama lo dice" "$out" "API de turnos: el contrato es nuevo en esta rama"
hasnt "un contrato nuevo con un solo commit no se compara con nada" "$out" "primera versión"
hasnt "un contrato nuevo con un solo commit no se compara con la base" "$out" "quitada"
first=$(git -C "$TMP/nuevo" rev-parse --short HEAD)
printf '%s\n' '{' '  "title": "Turno",' '  "type": "object"' '}' > "$TMP/nuevo/api/turnos.schema.json"
run "$TMP/nuevo" rama
has "un contrato nuevo cambiado sin commitear se compara con su primera versión" "$out" "API de turnos: 1 línea del contrato quitada o cambiada desde su primera versión ($first)"
has "un contrato nuevo cambiado sin commitear lista la línea de la primera versión" "$out" '  api/turnos.schema.json:1: { "type": "object" }'
commit "$TMP/nuevo" "docs: Parte el contrato en líneas"
run "$TMP/nuevo" rama
exits "un contrato nuevo que cambió en la rama sale con 0" 0
has "un contrato nuevo que cambió en otro commit se compara con su primera versión" "$out" "API de turnos: 1 línea del contrato quitada o cambiada desde su primera versión ($first)"
has "un contrato nuevo que cambió sigue diciendo que es nuevo" "$out" "API de turnos: el contrato es nuevo en esta rama"

git -C "$TMP/nuevo" checkout -q main; git -C "$TMP/nuevo" checkout -q -b feat/w
mkdir -p "$TMP/nuevo/api"; printf '%s\n' '{' '  "title": "Turno",' '  "type": "object"' '}' > "$TMP/nuevo/api/turnos.schema.json"; commit "$TMP/nuevo" "docs: Escribe el contrato"
first=$(git -C "$TMP/nuevo" rev-parse --short HEAD)
sed -i '1a\  "description": "Un turno",' "$TMP/nuevo/api/turnos.schema.json"; commit "$TMP/nuevo" "docs: Suma la descripción"
run "$TMP/nuevo" rama
has "un contrato nuevo al que solo se le agregó dice que no se quitó nada" "$out" "API de turnos: ninguna línea del contrato quitada ni cambiada desde su primera versión ($first)"
sed -i 's/"title": "Turno",/"title": "Un turno",/; s/"type": "object"/"type": ["object"]/' "$TMP/nuevo/api/turnos.schema.json"; commit "$TMP/nuevo" "docs: Cambia dos líneas"
run "$TMP/nuevo" rama
has "un contrato nuevo con dos líneas cambiadas las cuenta contra su primera versión" "$out" "API de turnos: 2 líneas del contrato quitadas o cambiadas desde su primera versión ($first): cada una"

git -C "$TMP/nuevo" checkout -q main; git -C "$TMP/nuevo" checkout -q -b feat/v
mkdir -p "$TMP/nuevo/api"; echo '{ "type": "object" }' > "$TMP/nuevo/api/turnos.schema.json"
run "$TMP/nuevo" rama
has "un contrato nuevo sin commitear lo dice" "$out" "API de turnos: el contrato es nuevo en esta rama"
hasnt "un contrato nuevo sin commitear no se compara con nada" "$out" "primera versión"

branch "$TMP/sc-quitado"
sed -i '/"fecha": { "type": "string" },/d' "$TMP/sc-quitado/api/turnos.schema.json"
run "$TMP/sc-quitado" rama
has "lo quitado sin commitear también se lista" "$out" 'api/turnos.schema.json:6:     "fecha": { "type": "string" },'

branch "$TMP/muchas"
for n in $(seq 1 45); do echo "  linea $n"; done > "$TMP/muchas/api/turnos.schema.json"; commit "$TMP/muchas" "docs: Contrato largo"
git -C "$TMP/muchas" checkout -q main; git -C "$TMP/muchas" merge -q --ff-only feat/x; git -C "$TMP/muchas" checkout -q -b feat/y
echo "  una sola" > "$TMP/muchas/api/turnos.schema.json"; commit "$TMP/muchas" "docs: Contrato corto"
run "$TMP/muchas" rama
has "con muchas líneas quitadas, las cuenta todas" "$out" "45 líneas del contrato quitadas o cambiadas"
has "con muchas líneas quitadas, lista cuarenta y cuenta el resto" "$out" "y 5 más"
hasnt "con muchas líneas quitadas, no lista la 41" "$out" "linea 41"

echo "== rama: dos fronteras =="
branch "$TMP/dos"
git -C "$TMP/dos" checkout -q main
mkdir -p "$TMP/dos/avisos"; echo '{ "type": "object" }' > "$TMP/dos/api/avisos.schema.json"; echo '// avisos' > "$TMP/dos/avisos/enviar.js"
printf '%s\n' '// usa avisos.schema.json' > "$TMP/dos/tests/avisos.test.js"
awk -v r='| Avisos | `api/avisos.schema.json` | `avisos` | el servicio de correo (otro equipo) | `tests/avisos.test.js` | la corre el otro equipo |' '{ print } /^\| API de turnos / { print r }' "$TMP/dos/docs/contratos.md" > "$TMP/dos/docs/c.tmp" && mv "$TMP/dos/docs/c.tmp" "$TMP/dos/docs/contratos.md"
commit "$TMP/dos" "feat: Suma la frontera de avisos"
git -C "$TMP/dos" checkout -q feat/x; git -C "$TMP/dos" merge -q --ff-only main
echo '// cambia' >> "$TMP/dos/avisos/enviar.js"; commit "$TMP/dos" "feat: Cambia el envío"
echo '{ "type": "array" }' > "$TMP/dos/api/avisos.schema.json"; commit "$TMP/dos" "docs: Cambia el contrato de avisos"
contract_change "$TMP/dos"; commit "$TMP/dos" "docs: Suma profesional al contrato"
echo '// profesional' >> "$TMP/dos/src/servidor.js"; commit "$TMP/dos" "feat: Manda el profesional"
run "$TMP/dos" comprobar
exits "dos fronteras que cumplen salen con 0" 0
has "dos fronteras se cuentan" "$out" "2 fronteras"
run "$TMP/dos" rama
exits "con una frontera bien y otra mal sale con 1" 1
has "la frontera que está bien se dice" "$out" "API de turnos: el contrato cambió primero"
has "la frontera que está mal se dice" "$out" "problema: Avisos: el commit"
hasnt "el código de una frontera no cuenta para la otra" "$out" "problema: API de turnos"

echo "== más bordes =="
run "$TMP/uso" rama cualquier-cosa
exits "rama con un argumento que no conoce sale con 5" 5

new "$TMP/subcarpeta"
out=$(cd "$TMP/subcarpeta/src" && bash "$SCRIPT" comprobar 2>&1); code=$?
exits "desde una subcarpeta comprueba el proyecto entero" 0
has "desde una subcarpeta encuentra el documento" "$out" "sin problemas (1 frontera)"

new "$TMP/segunda-tabla"
cat >> "$TMP/segunda-tabla/docs/contratos.md" <<'EOF'

Fronteras que se pensaron y no se hicieron:

| Frontera | Contrato | Proveedor | Consumidores | Verificación del proveedor | Verificación del consumidor |
|---|---|---|---|---|---|
| Pagos | `api/pagos.json` | `src/pagos.js` | `web` | `tests/pagos.test.js` | `web/tests/pagos.test.js` |
EOF
run "$TMP/segunda-tabla" comprobar
exits "una segunda tabla en la sección no se lee" 0
has "una segunda tabla en la sección no suma fronteras" "$out" "1 frontera)"

new "$TMP/otra-seccion"
cat >> "$TMP/otra-seccion/docs/contratos.md" <<'EOF'

## Ideas

| Frontera | Contrato | Proveedor | Consumidores | Verificación del proveedor | Verificación del consumidor |
|---|---|---|---|---|---|
| Pagos | `api/pagos.json` | `src/pagos.js` | `web` | `tests/pagos.test.js` | `web/tests/pagos.test.js` |
EOF
run "$TMP/otra-seccion" comprobar
exits "una tabla igual en otra sección no se lee" 0

new "$TMP/seccion-antes"
awk '/^## Fronteras/ { print "## Ideas"; print ""; print "| Frontera | Contrato | Proveedor | Consumidores | Verificación del proveedor | Verificación del consumidor |"; print "|---|---|---|---|---|---|"; print "| Pagos | `api/pagos.json` | `src/pagos.js` | `web` | `tests/pagos.test.js` | `web/tests/pagos.test.js` |"; print "" } { print }' "$TMP/seccion-antes/docs/contratos.md" > "$TMP/seccion-antes/docs/c.tmp" && mv "$TMP/seccion-antes/docs/c.tmp" "$TMP/seccion-antes/docs/contratos.md"
run "$TMP/seccion-antes" comprobar
exits "una tabla igual en una sección anterior no se lee" 0
has "una tabla igual en una sección anterior no reemplaza a la de fronteras" "$out" "contratos: sin problemas (1 frontera)"
hasnt "una tabla igual en una sección anterior no trae su frontera" "$out" "Pagos"

new "$TMP/mayusculas"
mkdir "$TMP/mayusculas/API2"; printf 'openapi: 3.1.0\n' > "$TMP/mayusculas/API2/OpenAPI.YAML"
run "$TMP/mayusculas"
has "lo que parece un contrato se reconoce sin mirar mayúsculas" "$out" "API2/OpenAPI.YAML"

new "$TMP/ignorado"
echo 'generado/' > "$TMP/ignorado/.gitignore"; mkdir "$TMP/ignorado/generado"; printf 'syntax = "proto3";\n' > "$TMP/ignorado/generado/copia.proto"
run "$TMP/ignorado"
hasnt "un archivo que git ignora no se lista como contrato" "$out" "copia.proto"

new "$TMP/solo-el-nombre"
printf '%s\n' 'const contrato = leer(carpetaDeLaApi, "turnos.schema.json");' > "$TMP/solo-el-nombre/tests/contrato.test.js"
run "$TMP/solo-el-nombre" comprobar
exits "alcanza con que la verificación nombre el archivo, sin sus carpetas" 0

new "$TMP/base-gana"; git -C "$TMP/base-gana" checkout -q -b feat/x
mkdir -p "$TMP/base-gana/.claude/hooks"; printf '%s\n' '#!/usr/bin/env bash' 'MAIN=main' > "$TMP/base-gana/.claude/hooks/guard-git.sh"
run "$TMP/base-gana" rama --base no-existe
exits "--base manda sobre MAIN= de guard-git.sh" 6

new "$TMP/contrato-codigo"
printf '%s\n' 'export interface Turno { id: number; fecha: string }' > "$TMP/contrato-codigo/src/turno.d.ts"
row "$TMP/contrato-codigo" "| API de turnos | \`src/turno.d.ts\` | \`src\` | $CONS | texto: los dos lados compilan contra el mismo tipo | texto: lo mismo |"
commit "$TMP/contrato-codigo" "chore: El contrato es un tipo compartido"
git -C "$TMP/contrato-codigo" checkout -q -b feat/x
printf '%s\n' 'export interface Turno { id: number; fecha: string; profesional?: string }' > "$TMP/contrato-codigo/src/turno.d.ts"; commit "$TMP/contrato-codigo" "docs: Suma profesional al contrato"
echo '// profesional' >> "$TMP/contrato-codigo/src/servidor.js"; commit "$TMP/contrato-codigo" "feat: Manda el profesional"
run "$TMP/contrato-codigo" rama
exits "un contrato que es un archivo de código no cuenta como código de su frontera" 0
has "un contrato que es un archivo de código: cambió primero" "$out" "el contrato cambió primero"

branch "$TMP/vecina"
mkdir "$TMP/vecina/web-vieja"; echo '// otra cosa' > "$TMP/vecina/web-vieja/lista.js"; commit "$TMP/vecina" "feat: Toca la web vieja"
contract_change "$TMP/vecina"; commit "$TMP/vecina" "docs: Suma profesional al contrato"
run "$TMP/vecina" rama
exits "una carpeta vecina que empieza igual no es un lado de la frontera" 0

branch "$TMP/base-avanzo"
git -C "$TMP/base-avanzo" checkout -q main
sed -i 's/    "id": { "type": "integer" },/    "id": { "type": "integer" },\n    "sala": { "type": "string" },/' "$TMP/base-avanzo/api/turnos.schema.json"; commit "$TMP/base-avanzo" "docs: Suma sala, en main"
git -C "$TMP/base-avanzo" checkout -q feat/x
contract_change "$TMP/base-avanzo"; commit "$TMP/base-avanzo" "docs: Suma profesional al contrato"
run "$TMP/base-avanzo" rama
has "lo que la base sumó después de abrir la rama no cuenta como quitado" "$out" "1 línea del contrato quitada o cambiada desde main"
hasnt "lo que la base sumó después no se lista" "$out" "sala"

# Dos contratos con el mismo nombre de archivo, en carpetas distintas.
G="$TMP/mismo-nombre"; new "$G"; mkdir -p "$G/api/turnos" "$G/api/pagos"
echo 'openapi: 3.0.0' > "$G/api/turnos/openapi.yaml"; echo 'openapi: 3.0.0' > "$G/api/pagos/openapi.yaml"
row "$G" "| API de turnos | \`api/turnos/openapi.yaml\` | $PROV | $CONS | $VP | $VC |
| API de pagos | \`api/pagos/openapi.yaml\` | $PROV | $CONS | \`tests/pagos.test.js\` | \`tests/pagos.test.js\` |"
echo 'leer("../api/turnos/openapi.yaml");' > "$G/tests/contrato.test.js"; echo 'leer("../api/turnos/openapi.yaml");' > "$G/web/tests/contrato.test.js"
echo 'leer("../api/turnos/openapi.yaml");' > "$G/tests/pagos.test.js"
run "$G" comprobar
exits "una verificación que lee el contrato de otra frontera con el mismo nombre es un problema" 1
has "dice cuál y qué carpeta le falta" "$out" "la verificación del proveedor de la frontera API de pagos nombra \`openapi.yaml\`, que es el nombre de más de un contrato, y no su carpeta (\`pagos\`)"
hasnt "la que lee el suyo no" "$out" "de la frontera API de turnos"
echo 'leer(join("api", "pagos", "openapi.yaml"));' > "$G/tests/pagos.test.js"
run "$G" comprobar
exits "con la carpeta nombrada aparte alcanza" 0

# La main local quedó atrás: lo que se trajo de origin/main no es de esta rama.
A="$TMP/vieja-a"; new "$A"; git init -q --bare -b main "$TMP/vieja.git"
git -C "$A" remote add origin "$TMP/vieja.git"; git -C "$A" push -q origin main
B="$TMP/vieja-b"; git -c core.autocrlf=false clone -q -c core.autocrlf=false "$TMP/vieja.git" "$B"
git -C "$B" config user.email prueba@example.com; git -C "$B" config user.name "Ana Prueba"
contract_change "$A"; echo '// ajeno' >> "$A/src/servidor.js"; commit "$A" "feat: Contrato y código de otra persona"; git -C "$A" push -q origin main
git -C "$B" checkout -q -b feat/x; echo '// mío' >> "$B/web/lista.js"; commit "$B" "feat: Cambia la lista"
git -C "$B" fetch -q; git -C "$B" merge -q --no-edit origin/main
run "$B" rama
exits "con la base local atrás, un commit ajeno no es un problema de la rama" 0
has "dice desde dónde midió" "$out" "contra main (1 commit; se mide desde origin/main, que está más adelante)"
has "y el contrato que cambió otra persona no cuenta" "$out" "API de turnos: el contrato no cambió en esta rama"

branch "$TMP/punto"
row "$TMP/punto" "| API de turnos | \`./api/turnos.schema.json\` | \`./src\` | \`./web\` | $VP | $VC |"; commit "$TMP/punto" "docs: Escribe las rutas con ./"
contract_change "$TMP/punto"; echo '// x' >> "$TMP/punto/src/servidor.js"; commit "$TMP/punto" "feat: Todo junto"
run "$TMP/punto" rama
exits "una ruta escrita con ./ es la misma ruta" 1
has "y ve el contrato mezclado con el código" "$out" "cambia el contrato junto con código de la frontera (src/servidor.js)"

echo "== is_code es la misma lista que la de ciclo.sh =="
CICLO="$ROOT/skills/test-first/ciclo.sh"
fn() { sed -n "/^$2() {\$/,/^}\$/p" "$1" 2>/dev/null; }
x=$(fn "$SCRIPT" is_code); y=$(fn "$CICLO" is_code)
if [ -n "$x" ] && [ "$x" = "$y" ]; then ok "is_code es igual a la de ciclo.sh"; else bad "is_code no es igual a la de ciclo.sh (o falta)"; fi

echo "== el script =="
is "contrato.sh termina sus líneas en LF" "$(tr -cd '\r' < "$SCRIPT" | wc -c | tr -d ' ')" "0"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; exit 1; fi
