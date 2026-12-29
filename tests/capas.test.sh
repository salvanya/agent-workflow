#!/usr/bin/env bash
# Prueba de comportamiento de capas.sh, el script con el que design-ports comprueba la regla de
# dependencias de docs/arquitectura.md: arma proyectos temporales, rompe una cosa por vez y mira
# el código de salida y lo que imprime.
# Uso (en Windows, desde Git Bash): bash tests/capas.test.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/skills/design-ports/capas.sh"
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
sum() { (cd "$1" && find . -type f -not -path './.git/*' | sort | xargs -d '\n' cat | cksum); }

# doc <repo>: la arquitectura de un proyecto con tres capas y un archivo de composición.
doc() {
  cat > "$1/docs/arquitectura.md" <<'EOF'
# Arquitectura

## Capas

| Capa | Carpetas | No importa |
|---|---|---|
| dominio | `src/dominio` | aplicacion, adaptadores, composicion, `node:` |
| aplicacion | `src/aplicacion` | adaptadores, composicion, `node:fs`, `node:http` |
| adaptadores | `src/adaptadores` | composicion |
| composicion | `src/main.js` | |

## Puertos

| Puerto | Qué capacidad da | Definido en | Adaptador de producción | Adaptador de test |
|---|---|---|---|---|
| Turnos | guardar y leer los turnos | `src/aplicacion/puertos.js` | `src/adaptadores/archivo.js` | `src/adaptadores/memoria.js` |

## Composición

`src/main.js` arma los adaptadores con los casos de uso.
EOF
}
# new <repo>: un proyecto que cumple su regla.
new() {
  mkdir -p "$1/src/dominio" "$1/src/aplicacion" "$1/src/adaptadores" "$1/tests" "$1/docs"
  git init -q -b main "$1"
  git -C "$1" config user.email prueba@example.com
  git -C "$1" config user.name "Ana Prueba"
  git -C "$1" config core.autocrlf false
  printf '%s\n' '// Un turno.' 'export function turno(fecha) { return { fecha }; }' > "$1/src/dominio/turno.js"
  printf '%s\n' '// Lo que el caso de uso necesita de afuera.' 'export const PUERTOS = ["turnos"];' > "$1/src/aplicacion/puertos.js"
  printf '%s\n' 'import { turno } from "../dominio/turno.js";' 'export function reservar(turnos, fecha) { return turnos.guardar(turno(fecha)); }' > "$1/src/aplicacion/reservar.js"
  printf '%s\n' 'import { writeFileSync } from "node:fs";' 'import { turno } from "../dominio/turno.js";' 'export const archivo = { guardar: (t) => writeFileSync("turnos.json", JSON.stringify(t)) };' > "$1/src/adaptadores/archivo.js"
  printf '%s\n' 'export const memoria = { guardar: (t) => t };' > "$1/src/adaptadores/memoria.js"
  printf '%s\n' 'import { reservar } from "./aplicacion/reservar.js";' 'import { archivo } from "./adaptadores/archivo.js";' 'reservar(archivo, new Date());' > "$1/src/main.js"
  printf '%s\n' 'import { reservar } from "../src/aplicacion/reservar.js";' 'import { memoria } from "../src/adaptadores/memoria.js";' > "$1/tests/reservar.test.js"
  echo "# Proyecto" > "$1/README.md"
  doc "$1"
  git -C "$1" add -A && git -C "$1" commit -q -m "Arranca"
}

# --- uso ---
mkdir -p "$TMP/suelto"
run "$TMP/suelto" estado
exits "afuera de un repo sale con 4" 4
has "y lo dice" "$out" "No es un repositorio git"
R="$TMP/uso"; new "$R"
run "$R" cualquiera
exits "un comando que no existe es un error de uso" 5
has "y muestra el uso" "$out" "Uso: capas.sh"
run "$R" comprobar de-mas
exits "comprobar con argumentos es un error de uso" 5

# --- sin el documento ---
R="$TMP/sin-doc"; new "$R"; rm "$R/docs/arquitectura.md"
run "$R"
exits "sin argumentos es estado, y sin el documento sale con 0" 0
has "dice que no existe" "$out" "arquitectura: no existe docs/arquitectura.md"
run "$R" comprobar
exits "comprobar sin el documento sale con 2: no hay regla que comprobar" 2
has "y lo dice" "$out" "no existe docs/arquitectura.md"
hasnt "sin darlo por bueno" "$out" "sin problemas"

# --- crear ---
run "$R" crear
exits "crear escribe el esqueleto" 0
has "dice dónde" "$out" "creado: docs/arquitectura.md"
[ -f "$R/docs/arquitectura.md" ] && ok "el archivo existe" || bad "crear no escribió docs/arquitectura.md"
esq=$(cat "$R/docs/arquitectura.md" 2>/dev/null)
has "con la sección de capas" "$esq" "## Capas"
has "con la tabla de capas" "$esq" "| Capa | Carpetas | No importa |"
has "con la sección de puertos" "$esq" "## Puertos"
has "con la tabla de puertos" "$esq" "| Puerto | Qué capacidad da | Definido en | Adaptador de producción | Adaptador de test |"
has "y la sección de composición" "$esq" "## Composición"
is "con finales LF" "$(tr -cd '\r' < "$R/docs/arquitectura.md" 2>/dev/null | wc -c | tr -d ' ')" "0"
run "$R" comprobar
exits "comprobar con la tabla de capas vacía sale con 2" 2
has "y lo dice" "$out" "la tabla de Capas no tiene filas"
echo "texto propio" >> "$R/docs/arquitectura.md"
run "$R" crear
exits "crear con el documento ya escrito sale con 3" 3
has "y no lo pisa" "$(tail -1 "$R/docs/arquitectura.md")" "texto propio"
R="$TMP/crear-sin-docs"; new "$R"; rm -r "$R/docs"
run "$R" crear
exits "crear arma docs/ si no existe" 0
[ -f "$R/docs/arquitectura.md" ] && ok "y el documento queda escrito" || bad "crear dijo que escribió y docs/arquitectura.md no existe"

# --- estado ---
R="$TMP/estado"; new "$R"; echo 'export const viejo = 1;' > "$R/src/viejo.js"
antes=$(sum "$R")
run "$R" estado
exits "estado sale con 0" 0
has "dice dónde está el documento" "$out" "arquitectura: docs/arquitectura.md"
has "cuenta las capas" "$out" "capas: 4"
has "una línea por capa, con sus archivos y su carpeta" "$out" "dominio: 1 archivo (src/dominio)"
has "y lo que no importa" "$out" 'aplicacion: 2 archivos (src/aplicacion); no importa: adaptadores, composicion, `node:fs`, `node:http`'
has "una capa puede ser un archivo" "$out" "composicion: 1 archivo (src/main.js)"
has "nombra el código que quedó fuera de las capas" "$out" "fuera de las capas: 1 archivo de código (src/viejo.js)"
hasnt "los tests no cuentan como código fuera de las capas" "$out" "tests/reservar.test.js"
has "cuenta los puertos" "$out" "puertos: 1"
is "estado no cambia ningún archivo" "$(sum "$R")" "$antes"
for n in 1 2 3 4 5 6; do echo "export const v$n = 1;" > "$R/src/viejo$n.js"; done
run "$R" estado
has "de lo que está fuera de las capas nombra cinco y cuenta el resto" "$out" "fuera de las capas: 7 archivos de código (src/viejo.js, src/viejo1.js, src/viejo2.js, src/viejo3.js, src/viejo4.js y 2 más)"
R="$TMP/cerca"; new "$R"
python -I - "$R/docs/arquitectura.md" <<'EOF'
import io, sys
s = io.open(sys.argv[1], encoding="utf-8", newline="").read()
a = "## Capas\n\n"
b = a + "Un ejemplo de otra forma, que no rige:\n\n```markdown\n| Capa | Carpetas | No importa |\n|---|---|---|\n| dominio | `src/nada` | |\n```\n\n"
assert s.count(a) == 1
io.open(sys.argv[1], "w", encoding="utf-8", newline="").write(s.replace(a, b))
EOF
run "$R" comprobar
exits "una tabla de ejemplo dentro de un bloque de código no es la regla" 0
has "y se lee la tabla de verdad" "$out" "6 archivos en 4 capas"

# --- comprobar: el proyecto que cumple ---
R="$TMP/bien"; new "$R"
antes=$(sum "$R")
run "$R" comprobar
exits "un proyecto que cumple su regla pasa" 0
has "y dice cuánto miró" "$out" "capas: sin problemas (6 archivos en 4 capas, 1 puerto)"
has "y dice que no queda código fuera de las capas" "$out" "fuera de las capas: ningún archivo de código"
echo 'export const viejo = 1;' > "$R/src/viejo.js"
run "$R" comprobar
exits "el código fuera de las capas no es un problema" 0
has "pero comprobar lo nombra" "$out" "fuera de las capas: 1 archivo de código (src/viejo.js)"
rm "$R/src/viejo.js"
is "comprobar no cambia ningún archivo" "$(sum "$R")" "$antes"
is "ni deja archivos nuevos" "$(git -C "$R" status --short)" ""

# --- comprobar: imports prohibidos ---
R="$TMP/dominio-importa"; new "$R"
printf '%s\n' '// Un turno.' 'import { archivo } from "../adaptadores/archivo.js";' 'export function turno(fecha) { return { fecha }; }' > "$R/src/dominio/turno.js"
run "$R" comprobar
exits "el dominio importando un adaptador sale con 1" 1
has "dice archivo y línea" "$out" "problema: src/dominio/turno.js:2:"
has "dice qué regla se rompió" "$out" "dominio no importa adaptadores"
has "y copia la línea" "$out" 'import { archivo } from "../adaptadores/archivo.js";'
has "cierra con la cuenta" "$out" "1 problema."

R="$TMP/literal"; new "$R"
printf '%s\n' 'import { readFileSync } from "node:fs";' 'import { turno } from "../dominio/turno.js";' > "$R/src/aplicacion/reservar.js"
run "$R" comprobar
exits "un caso de uso importando un módulo prohibido sale con 1" 1
has "nombra el texto prohibido" "$out" 'aplicacion no importa `node:fs`'
has "en su línea" "$out" "problema: src/aplicacion/reservar.js:1:"

R="$TMP/dos"; new "$R"
printf '%s\n' 'import http from "node:http";' 'import { memoria } from "../adaptadores/memoria.js";' > "$R/src/aplicacion/reservar.js"
run "$R" comprobar
has "dos problemas, dos líneas" "$out" "2 problemas."

R="$TMP/no-es-import"; new "$R"
printf '%s\n' '// Los adaptadores no se nombran acá: ver ../adaptadores/archivo.js' 'const adaptadores = "node:fs";' 'export function turno(fecha) { return { fecha, adaptadores }; }' > "$R/src/dominio/turno.js"
run "$R" comprobar
exits "nombrar una capa fuera de un import no es un problema" 0

R="$TMP/parecido"; new "$R"
printf '%s\n' 'import { x } from "./adaptadores-de-fecha.js";' 'export function turno(fecha) { return { fecha, x }; }' > "$R/src/dominio/turno.js"
echo 'export const x = 1;' > "$R/src/dominio/adaptadores-de-fecha.js"
run "$R" comprobar
exits "un archivo con un nombre parecido al de una capa no es esa capa" 0

R="$TMP/varias-lineas"; new "$R"
printf '%s\n' 'import {' '  archivo,' '} from "../adaptadores/archivo.js";' > "$R/src/dominio/turno.js"
run "$R" comprobar
exits "un import partido en varias líneas se ve" 1
has "en la línea del from" "$out" "problema: src/dominio/turno.js:3:"

R="$TMP/require"; new "$R"
printf '%s\n' 'const { archivo } = require("../adaptadores/archivo.js");' > "$R/src/dominio/turno.js"
run "$R" comprobar
exits "un require se ve" 1
R="$TMP/dinamico"; new "$R"
printf '%s\n' 'export async function turno() { return (await import("../adaptadores/archivo.js")).archivo; }' > "$R/src/dominio/turno.js"
run "$R" comprobar
exits "un import dinámico se ve" 1

# Otros lenguajes: la capa se reconoce por el último tramo de su carpeta.
R="$TMP/python"; new "$R"; mkdir -p "$R/app/dominio" "$R/app/adaptadores"
printf '%s\n' 'from app.adaptadores import archivo' 'import os' > "$R/app/dominio/turno.py"
echo 'x = 1' > "$R/app/adaptadores/archivo.py"
sed -i -e 's|`src/dominio`|`src/dominio`, `app/dominio`|' -e 's|`src/adaptadores`|`src/adaptadores`, `app/adaptadores`|' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "un from de Python se ve" 1
has "en su archivo" "$out" "problema: app/dominio/turno.py:1:"
hasnt "y un import permitido no" "$out" "turno.py:2"
printf '%s\n' 'import app.adaptadores.archivo' > "$R/app/dominio/turno.py"
run "$R" comprobar
exits "un import de Python con puntos se ve" 1
R="$TMP/java"; new "$R"; mkdir -p "$R/app/dominio" "$R/app/adaptadores"
printf '%s\n' 'package com.consultorio.dominio;' 'import com.consultorio.adaptadores.Archivo;' 'class Turno {}' > "$R/app/dominio/Turno.java"
echo 'class Archivo {}' > "$R/app/adaptadores/Archivo.java"
sed -i -e 's|`src/dominio`|`src/dominio`, `app/dominio`|' -e 's|`src/adaptadores`|`src/adaptadores`, `app/adaptadores`|' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "un import de Java se ve" 1
has "en su línea" "$out" "problema: app/dominio/Turno.java:2:"
R="$TMP/go"; new "$R"; mkdir -p "$R/app/dominio" "$R/app/adaptadores"
printf '%s\n' 'package dominio' '' 'import (' '	"fmt"' '	arch "consultorio/app/adaptadores"' ')' > "$R/app/dominio/turno.go"
echo 'package adaptadores' > "$R/app/adaptadores/archivo.go"
sed -i -e 's|`src/dominio`|`src/dominio`, `app/dominio`|' -e 's|`src/adaptadores`|`src/adaptadores`, `app/adaptadores`|' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "un import de Go dentro de un bloque se ve" 1
has "en su línea" "$out" "problema: app/dominio/turno.go:5:"

# --- comprobar: qué archivos mira ---
R="$TMP/test-en-la-capa"; new "$R"
printf '%s\n' 'import { memoria } from "../adaptadores/memoria.js";' > "$R/src/aplicacion/reservar.test.js"
run "$R" comprobar
exits "un test que vive en la capa no se mira" 0
R="$TMP/sin-seguir"; new "$R"
printf '%s\n' 'import { archivo } from "../adaptadores/archivo.js";' > "$R/src/dominio/nuevo.js"
run "$R" comprobar
exits "un archivo nuevo sin seguir se mira" 1
has "y se nombra" "$out" "src/dominio/nuevo.js:1:"
R="$TMP/ignorado"; new "$R"; echo "src/dominio/generado.js" > "$R/.gitignore"
printf '%s\n' 'import { archivo } from "../adaptadores/archivo.js";' > "$R/src/dominio/generado.js"
run "$R" comprobar
exits "un archivo que git ignora no se mira" 0
R="$TMP/no-codigo"; new "$R"
printf '%s\n' 'import "../adaptadores/archivo.js"' > "$R/src/dominio/notas.md"
run "$R" comprobar
exits "un archivo que no es código no se mira" 0

# --- comprobar: la forma del documento ---
R="$TMP/capa-desconocida"; new "$R"
sed -i 's/| adaptadores | `src\/adaptadores` | composicion |/| adaptadores | `src\/adaptadores` | composicion, infraestructura |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "una capa que no existe en 'No importa' sale con 1" 1
has "y la nombra" "$out" "problema: docs/arquitectura.md: la capa adaptadores nombra a infraestructura, que no es una capa de la tabla"
R="$TMP/carpeta-vacia"; new "$R"
sed -i 's/`src\/dominio`/`src\/dominio`, `src\/nucleo`/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "una carpeta sin código sale con 1" 1
has "y la nombra" "$out" 'problema: docs/arquitectura.md: `src/nucleo`, de la capa dominio, no tiene archivos de código'
R="$TMP/en-dos-capas"; new "$R"
sed -i 's/| composicion | `src\/main.js` | |/| composicion | `src\/main.js`, `src\/adaptadores\/memoria.js` | |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "un archivo en dos capas sale con 1" 1
has "y lo nombra" "$out" "problema: src/adaptadores/memoria.js está en dos capas: adaptadores y composicion"
R="$TMP/sin-columna"; new "$R"
sed -i 's/| Capa | Carpetas | No importa |/| Capa | Carpetas | Prohibido |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "sin la columna 'No importa' sale con 2" 2
has "y dice qué columnas busca" "$out" "Capa, Carpetas y No importa"
R="$TMP/columnas"; new "$R"
python -I - "$R/docs/arquitectura.md" <<'EOF'
import io, sys
s = io.open(sys.argv[1], encoding="utf-8", newline="").read()
a = s[s.index("| Capa |"):s.index("## Puertos")]
b = """| No importa | Nota | Capa | Carpetas |
|---|---|---|---|
| aplicacion, adaptadores | el centro | dominio | `src/dominio` |
| adaptadores | los casos de uso | aplicacion | `src/aplicacion` |
| | el borde | adaptadores | `src/adaptadores` |

"""
io.open(sys.argv[1], "w", encoding="utf-8", newline="").write(s.replace(a, b))
EOF
run "$R" comprobar
exits "las columnas se buscan por su título, en cualquier orden" 0
printf '%s\n' 'import { memoria } from "../adaptadores/memoria.js";' > "$R/src/dominio/turno.js"
run "$R" comprobar
exits "y la regla rige igual" 1
R="$TMP/crlf"; new "$R"; sed -i 's/$/\r/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "un documento con finales CRLF se lee igual" 0
printf '%s\n' 'import { memoria } from "../adaptadores/memoria.js";' > "$R/src/dominio/turno.js"
run "$R" comprobar
exits "y encuentra los problemas" 1
R="$TMP/comodin"; new "$R"; mkdir -p "$R/src/modulos/pagos/dominio" "$R/src/modulos/pagos/adaptadores"
printf '%s\n' 'import { cobro } from "../adaptadores/banco.js";' > "$R/src/modulos/pagos/dominio/pago.js"
echo 'export const cobro = 1;' > "$R/src/modulos/pagos/adaptadores/banco.js"
sed -i -e 's|`src/dominio`|`src/dominio`, `src/modulos/*/dominio`|' -e 's|`src/adaptadores`|`src/adaptadores`, `src/modulos/*/adaptadores`|' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "una carpeta con comodín se entiende" 1
has "y encuentra el problema adentro" "$out" "problema: src/modulos/pagos/dominio/pago.js:1:"
R="$TMP/nota"; new "$R"
sed -i 's/| `src\/adaptadores` |/| `src\/adaptadores` (HTTP, archivo y correo) |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "una aclaración al lado de la carpeta no cambia la regla" 0
has "y cuenta los mismos archivos" "$out" "6 archivos en 4 capas"
run "$R" estado
has "estado muestra la carpeta sin la aclaración" "$out" "adaptadores: 2 archivos (src/adaptadores)"
printf '%s\n' 'import { memoria } from "../adaptadores/memoria.js";' > "$R/src/dominio/turno.js"
run "$R" comprobar
exits "y el import prohibido se encuentra igual" 1
R="$TMP/sin-extension"; new "$R"
printf '%s\n' 'import { arrancar } from "../main";' 'export const memoria = { guardar: (t) => t };' > "$R/src/adaptadores/memoria.js"
run "$R" comprobar
exits "una capa que es un archivo se reconoce aunque el import no lleve la extensión" 1
has "y dice qué capa es" "$out" "problema: src/adaptadores/memoria.js:1: adaptadores no importa composicion"
R="$TMP/repetido"; new "$R"
sed -i 's/| `src\/dominio` |/| `src\/dominio`, `src\/dominio\/turno.js` |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "un archivo nombrado dos veces por su capa no es un problema" 0
has "y se cuenta una vez" "$out" "6 archivos en 4 capas"
R="$TMP/comodin-final"; new "$R"; mkdir -p "$R/src/plugins/uno"
echo 'export const uno = 1;' > "$R/src/plugins/uno/a.js"
printf '%s\n' 'import * as otro from "./otro.js";' 'export function turno(fecha) { return { fecha }; }' > "$R/src/dominio/turno.js"
echo 'export const x = 1;' > "$R/src/dominio/otro.js"
sed -i 's/| `src\/adaptadores` |/| `src\/adaptadores`, `src\/plugins\/*` |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "una carpeta que termina en comodín no convierte al asterisco en nombre de capa" 0

# --- comprobar: los puertos ---
R="$TMP/un-adaptador"; new "$R"
sed -i 's/| `src\/adaptadores\/archivo.js` | `src\/adaptadores\/memoria.js` |/| `src\/adaptadores\/archivo.js` | |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "un puerto que no dice con qué corre en los tests sale con 1" 1
has "y dice qué falta" "$out" "problema: docs/arquitectura.md: el puerto Turnos no dice con qué corre en los tests: otro adaptador, o el mismo sobre un sustituto local"
R="$TMP/sin-produccion"; new "$R"
sed -i 's/| `src\/adaptadores\/archivo.js` | `src\/adaptadores\/memoria.js` |/| | `src\/adaptadores\/memoria.js` |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "un puerto que no dice con qué corre en producción sale con 1" 1
has "y dice qué falta" "$out" "problema: docs/arquitectura.md: el puerto Turnos no dice con qué corre en producción"
R="$TMP/el-mismo"; new "$R"
sed -i 's/| `src\/adaptadores\/archivo.js` | `src\/adaptadores\/memoria.js` |/| `src\/adaptadores\/archivo.js` | el mismo, sobre una carpeta temporal |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "un puerto que en los tests usa el mismo adaptador sobre un sustituto local pasa" 0
R="$TMP/adaptador-fantasma"; new "$R"
sed -i 's/`src\/adaptadores\/memoria.js` |$/`src\/adaptadores\/falso.js` |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "un adaptador que no existe sale con 1" 1
has "y lo nombra" "$out" 'problema: docs/arquitectura.md: el puerto Turnos nombra `src/adaptadores/falso.js`, que no existe'
R="$TMP/sin-puertos"; new "$R"
python -I - "$R/docs/arquitectura.md" <<'EOF'
import io, sys
s = io.open(sys.argv[1], encoding="utf-8", newline="").read()
io.open(sys.argv[1], "w", encoding="utf-8", newline="").write(s.replace("| Turnos | guardar y leer los turnos | `src/aplicacion/puertos.js` | `src/adaptadores/archivo.js` | `src/adaptadores/memoria.js` |\n", ""))
EOF
run "$R" comprobar
exits "sin puertos escritos, la regla de capas se comprueba igual" 0
has "y lo dice" "$out" "0 puertos"

# --- comprobar: más bordes ---
R="$TMP/puertos-sin-columnas"; new "$R"
sed -i 's/| Puerto | Qué capacidad da | Definido en | Adaptador de producción | Adaptador de test |/| Puerto | Qué capacidad da | Definido en | Adaptador |/' "$R/docs/arquitectura.md"
run "$R" comprobar
exits "una tabla de puertos sin sus columnas sale con 1" 1
has "y dice cuáles busca" "$out" "problema: docs/arquitectura.md: la tabla de Puertos no tiene las columnas Puerto, Definido en, Adaptador de producción y Adaptador de test"

R="$TMP/una-vez"; new "$R"; mkdir -p "$R/src/otros/adaptadores"
echo 'export const otro = 1;' > "$R/src/otros/adaptadores/otro.js"
sed -i 's/| adaptadores | `src\/adaptadores` | composicion |/| adaptadores | `src\/adaptadores`, `src\/otros\/adaptadores` | composicion |/' "$R/docs/arquitectura.md"
printf '%s\n' 'import { turno } from "../dominio/turno.js";' 'import { archivo } from "../adaptadores/archivo.js";' > "$R/src/aplicacion/reservar.js"
run "$R" comprobar
exits "un import a una capa con dos carpetas del mismo nombre sale con 1" 1
is "y la línea se informa una sola vez" "$(printf '%s\n' "$out" | grep -c '^problema: src/aplicacion/reservar.js:2:')" "1"
has "con la cuenta en uno" "$out" "1 problema."

R="$TMP/segunda-tabla"; new "$R"
python -I - "$R/docs/arquitectura.md" <<'EOF'
import io, sys
s = io.open(sys.argv[1], encoding="utf-8", newline="").read()
a = "| composicion | `src/main.js` | |\n"
b = a + "\nPara qué es cada una:\n\n| Capa | Para qué |\n|---|---|\n| dominio | las reglas |\n| otra | `src/nada` |\n"
assert s.count(a) == 1
io.open(sys.argv[1], "w", encoding="utf-8", newline="").write(s.replace(a, b))
EOF
run "$R" comprobar
exits "una segunda tabla en la sección de capas no se lee como capas" 0
has "y las capas siguen siendo cuatro" "$out" "6 archivos en 4 capas"

R="$TMP/barras-invertidas"; new "$R"
printf '%s\n' '<?php' 'use app\adaptadores\Correo;' > "$R/src/aplicacion/avisar.php"
run "$R" comprobar
exits "un import escrito con barras invertidas sale con 1" 1
has "y nombra la línea" "$out" "problema: src/aplicacion/avisar.php:2: aplicacion no importa adaptadores"

R="$TMP/mayusculas"; new "$R"
printf '%s\n' 'import { turno } from "../dominio/turno.js";' 'import { archivo } from "../Adaptadores/archivo.js";' > "$R/src/aplicacion/reservar.js"
run "$R" comprobar
exits "un import con otras mayúsculas sale con 1" 1
has "y nombra la línea" "$out" "problema: src/aplicacion/reservar.js:2: aplicacion no importa adaptadores"

R="$TMP/palabra-antes"; new "$R"
printf '%s\n' 'from adaptadores.correo import enviar' 'import adaptadores' > "$R/src/aplicacion/avisar.py"
run "$R" comprobar
exits "un import que nombra la capa después de la palabra clave sale con 1" 1
has "con from" "$out" "problema: src/aplicacion/avisar.py:1: aplicacion no importa adaptadores"
has "y con import" "$out" "problema: src/aplicacion/avisar.py:2: aplicacion no importa adaptadores"

R="$TMP/php-once"; new "$R"
printf '%s\n' '<?php' 'require_once "../adaptadores/correo.php";' "include_once('../adaptadores/x.php');" > "$R/src/aplicacion/avisar.php"
run "$R" comprobar
exits "require_once e include_once son imports" 1
has "ve los dos" "$out" "2 problemas."

R="$TMP/lista"; new "$R"
printf '%s\n' 'from src import dominio, adaptadores' > "$R/src/aplicacion/avisar.py"
printf '%s\n' 'use crate::{dominio, adaptadores};' > "$R/src/aplicacion/avisar.rs"
printf '%s\n' 'use crate::{adaptadores::Correo, dominio};' > "$R/src/aplicacion/otro.rs"
printf '%s\n' 'import { adaptadores } from "./puertos.js";' > "$R/src/aplicacion/nombre.js"
run "$R" comprobar
has "una capa en una lista de Python" "$out" "problema: src/aplicacion/avisar.py:1: aplicacion no importa adaptadores"
has "una capa al final de una lista de Rust" "$out" "problema: src/aplicacion/avisar.rs:1: aplicacion no importa adaptadores"
has "una capa al principio de una lista de Rust" "$out" "problema: src/aplicacion/otro.rs:1: aplicacion no importa adaptadores"
hasnt "en JavaScript un nombre entre llaves no es una carpeta" "$out" "nombre.js"

R="$TMP/comentado"; new "$R"
printf '%s\n' '// import { archivo } from "../adaptadores/archivo.js";' '/*' ' * import x from "../adaptadores/archivo.js"' ' */' 'export function turno(fecha) { return { fecha }; }' > "$R/src/dominio/turno.js"
printf '%s\n' '# x = require("../adaptadores/archivo")' > "$R/src/dominio/turno.rb"
run "$R" comprobar
exits "un import comentado no es un import" 0
printf '%s\n' '#include "../adaptadores/correo.h"' > "$R/src/dominio/turno.c"
run "$R" comprobar
exits "un #include no es un comentario" 1

# --- instalar ---
R="$TMP/instalar"; new "$R"
run "$R" instalar
exits "instalar copia el script al proyecto" 0
has "dice dónde" "$out" "copiado: .claude/agent-workflow/capas.sh"
has "y da la línea para la lista de comandos" "$out" "bash .claude/agent-workflow/capas.sh comprobar"
cmp -s "$SCRIPT" "$R/.claude/agent-workflow/capas.sh" && ok "la copia es igual al script" || bad "la copia no es igual al script"
out=$(cd "$R" && bash .claude/agent-workflow/capas.sh comprobar 2>&1); code=$?
exits "la copia anda sola desde el proyecto" 0
run "$R" instalar
has "la segunda vez dice que ya está" "$out" "ya está: .claude/agent-workflow/capas.sh"
echo "# viejo" > "$R/.claude/agent-workflow/capas.sh"
run "$R" instalar
has "una copia distinta se actualiza" "$out" "actualizado: .claude/agent-workflow/capas.sh"
cmp -s "$SCRIPT" "$R/.claude/agent-workflow/capas.sh" && ok "y queda igual al script" || bad "la copia actualizada no es igual al script"

R="$TMP/con espacio"; new "$R"
run "$R" comprobar
exits "anda en una carpeta con espacios" 0
out=$(cd "$R/src/dominio" && bash "$SCRIPT" comprobar 2>&1); code=$?
exits "y desde una subcarpeta del proyecto" 0

is "el script no tiene retornos de carro" "$(tr -cd '\r' < "$SCRIPT" 2>/dev/null | wc -c | tr -d ' ')" "0"

# --- las mismas definiciones que ciclo.sh ---
CICLO="$ROOT/skills/test-first/ciclo.sh"
fn() { sed -n "/^$2() {\$/,/^}\$/p" "$1" 2>/dev/null; }
for f in is_test is_code; do
  x=$(fn "$SCRIPT" "$f"); y=$(fn "$CICLO" "$f")
  if [ -n "$x" ] && [ "$x" = "$y" ]; then ok "$f es igual a la de ciclo.sh"; else bad "$f no es igual a la de ciclo.sh (o falta)"; fi
done

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; fi
[ "$fails" -eq 0 ]
