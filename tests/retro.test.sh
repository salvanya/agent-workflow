#!/usr/bin/env bash
# Prueba de comportamiento de retro.sh, el script con el que run-retro junta lo que el repo
# registró de un trabajo, lo que el proyecto tiene escrito para el agente y lo que corre solo.
# Uso (en Windows, desde Git Bash): bash tests/retro.test.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="${SCRIPT_A_PROBAR:-$ROOT/skills/run-retro/retro.sh}"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0
export RETRO_HOY=2026-12-23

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
count() { printf '%s\n' "$out" | grep -c -- "$1"; }               # count <patrón>: líneas de la salida
num() { grep -n -F -- "$2" "$1" | head -1 | cut -d: -f1; }        # num <archivo> <texto>: número de línea
sum() { (cd "$1" && find . -type f -not -path './.git/*' | sort | xargs cat | cksum; git -C "$1" status --porcelain 2>/dev/null | cksum); }
new() {  # new <repo>: un repo de git con un commit en main.
  mkdir -p "$1/src"
  git -C "$1" init -q -b main
  git -C "$1" config user.email prueba@example.com
  git -C "$1" config user.name "Ana Prueba"
  git -C "$1" config core.autocrlf false
  echo "# Proyecto" > "$1/README.md"
  git -C "$1" add -A && git -C "$1" commit -q -m "Arranca"
}
n=0
ci() {  # ci <repo> <asunto> <archivo>...: le suma una línea a cada archivo y commitea.
  local repo=$1 msg=$2 f; shift 2
  n=$((n + 1))
  for f in "$@"; do mkdir -p "$repo/$(dirname "$f")"; echo "línea $n" >> "$repo/$f"; done
  git -C "$repo" add -A
  GIT_AUTHOR_DATE="2026-12-20T10:00:$(printf '%02d' $((n % 60)))" GIT_COMMITTER_DATE="2026-12-20T10:00:$(printf '%02d' $((n % 60)))" \
    git -C "$repo" commit -q -m "$msg"
  last=$(git -C "$repo" rev-parse --short HEAD)
}

# ============================== uso ==============================
mkdir -p "$TMP/suelto"
run "$TMP/suelto" rastro;               exits "rastro fuera de un repo de git termina con 1" 1
new "$TMP/uso"
run "$TMP/uso";                         exits "sin subcomando termina con 5" 5
has "y muestra el uso" "$out" "Uso: retro.sh rastro"
run "$TMP/uso" otra;                    exits "un subcomando que no existe termina con 5" 5
run "$TMP/uso" rastro --base;           exits "--base sin valor termina con 5" 5
run "$TMP/uso" rastro sobra;            exits "un argumento de más termina con 5" 5
run "$TMP/uso" instrucciones --dias x;  exits "--dias con algo que no es un número termina con 5" 5
run "$TMP/uso" chequeos sobra;          exits "chequeos no lleva argumentos" 5

# ============================== rastro ==============================
R="$TMP/rastro"; new "$R"
mkdir -p "$R/docs"
cat > "$R/docs/estado.md" <<'EOF'
# Estado

## Pasos

| Paso | Estado | Rama o commit | Quién | Actualizado | Pendiente |
|---|---|---|---|---|---|
| 1: prestar | hecho | `main` | Ana | 2026-12-01 | |

## Descartado

| Qué | Por qué | Qué lo reemplaza | Fecha | Quién |
|---|---|---|---|---|
| Guardar en SQLite | No compila en la máquina | Memoria | 2026-11-28 | Ana |

## Atajos provisorios

| Código | Atajo | Por qué | Cómo se resuelve | Quién | Actualizado |
|---|---|---|---|---|---|
| A-01 | Sin paginado | Hay pocos libros | Paginar al pasar de 500 | Ana | 2026-12-01 |
EOF
git -C "$R" add -A && git -C "$R" commit -q -m "docs: Agrega el estado"
ci "$R" "feat: Agrega el catálogo" src/catalogo.js
git -C "$R" checkout -q -b feat/resumen
ci "$R" "feat: Agrega el resumen" src/resumen.js tests/resumen.test.js; c1=$last
ci "$R" "fix: Corrige el resumen vacío" src/resumen.js; c2=$last; c2full=$(git -C "$R" rev-parse HEAD)
ci "$R" "refactor: Ordena el resumen" src/resumen.js; c3=$last
ci "$R" "fix: Corrige el catálogo sin libros" src/catalogo.js; c4=$last
ci "$R" "feat: Agrega el corrector de títulos" src/resumen.js tests/resumen.test.js; c5=$last
ci "$R" "Arregla la suma del resumen" tests/resumen.test.js; c6=$last
awk '{ print } /^\| A-01 /{ print "| A-02 | Resumen sin caché | Alcanza por ahora | Cachear al pasar de 1.000 | Ana | 2026-12-20 |" }
     /^\| Guardar en SQLite /{ print "| Resumen por correo | Nadie lo lee | Nada | 2026-12-20 | Ana |" }' "$R/docs/estado.md" > "$TMP/e" && cp "$TMP/e" "$R/docs/estado.md"
git -C "$R" add -A && git -C "$R" commit -q -m "docs: Anota un atajo y un descarte"; c7=$(git -C "$R" rev-parse --short HEAD)

run "$R" rastro;                        exits "rastro de una rama termina con 0" 0
has "nombra la rama, la base y cuántos commits" "$out" "trabajo: rama feat/resumen contra main, 7 commits"
is "lista un commit por línea" "$(count '^commit: ')" "7"
has "con su fecha y su asunto" "$out" "commit: $c1 2026-12-20 feat: Agrega el resumen"
is "del más viejo al más nuevo" "$(printf '%s\n' "$out" | grep '^commit: ' | head -1)" "commit: $c1 2026-12-20 feat: Agrega el resumen"
hasnt "no lista los commits de la base" "$out" "Agrega el catálogo"
has "un fix sobre un archivo que la rama ya había cambiado es trabajo rehecho" "$out" "rehecho: $c2 fix: Corrige el resumen vacío (toca src/resumen.js, que ya había cambiado $c1)"
hasnt "un fix sobre un archivo que la rama no había tocado no lo es" "$out" "rehecho: $c4"
hasnt "una palabra parecida (corrector) no cuenta" "$out" "rehecho: $c5"
has "un asunto sin prefijo que arregla sí cuenta" "$out" "rehecho: $c6 Arregla la suma del resumen (toca tests/resumen.test.js, que ya había cambiado $c5)"
has "un archivo cambiado en tres commits o más es un archivo retocado" "$out" "retocado: src/resumen.js: 4 commits"
hasnt "uno cambiado en dos no" "$out" "retocado: src/catalogo.js"
has "nombra el atajo que sumó el trabajo, con su línea" "$out" "atajo: docs/estado.md:$(num "$R/docs/estado.md" '| A-02 |'): A-02: Resumen sin caché"
hasnt "y no el que ya estaba" "$out" "A-01"
has "nombra el descarte que sumó el trabajo" "$out" "descartado: docs/estado.md:$(num "$R/docs/estado.md" '| Resumen por correo |'): Resumen por correo"
hasnt "y no el que ya estaba" "$out" "SQLite"
is "cierra con la cuenta" "$(printf '%s\n' "$out" | tail -1)" "rastro: 7 commits, 2 rehechos, 2 archivos retocados, 0 revisiones rechazadas, 1 atajo, 1 descarte, 0 archivos sin commitear"

# un revert, y un asunto que deshace
git -C "$R" revert --no-edit HEAD~1 >/dev/null 2>&1
run "$R" rastro
has "un revert es trabajo rehecho" "$out" "rehecho: $(git -C "$R" rev-parse --short HEAD) Revert \"Arregla la suma del resumen\""

# el prefijo solo, un revert sin otra palabra, y un arreglo que toca dos archivos
F="$TMP/fixes"; new "$F"; git -C "$F" checkout -q -b feat/f
ci "$F" "feat: Agrega el resumen" src/a.js src/b.js; f1=$last
ci "$F" "fix: El resumen vacío daba error" src/a.js src/b.js; f2=$last
ci "$F" "fixture: Agrega datos de prueba" src/a.js; f3=$last
ci "$F" "feat: Agrega el total" src/c.js; f4=$last
git -C "$F" revert --no-edit HEAD >/dev/null 2>&1; f5=$(git -C "$F" rev-parse --short HEAD)
run "$F" rastro
has "el prefijo fix alcanza, sin otra palabra" "$out" "rehecho: $f2 fix: El resumen vacío daba error (toca src/a.js, que ya había cambiado $f1)"
is "un arreglo que toca dos archivos se nombra una sola vez" "$(count "^rehecho: $f2 ")" "1"
hasnt "fixture no es fix" "$out" "rehecho: $f3"
has "un revert alcanza, sin otra palabra" "$out" "rehecho: $f5 Revert \"feat: Agrega el total\" (toca src/c.js, que ya había cambiado $f4)"
has "tres commits sobre un archivo lo dejan retocado" "$out" "retocado: src/a.js: 3 commits"
hasnt "dos no" "$out" "retocado: src/b.js"
hasnt "dos tampoco, cuando el segundo es un revert" "$out" "retocado: src/c.js"

# las revisiones rechazadas
G=$(git -C "$R" rev-parse --git-common-dir); case "$G" in /*|?:*) ;; *) G="$R/$G" ;; esac
mkdir -p "$G/agent-workflow"
{
  echo "$c2full rechazada feat/resumen 2026-12-20"
  echo "$(git -C "$R" rev-parse HEAD) aprobada feat/resumen 2026-12-21"
  echo "1111111111111111111111111111111111111111 rechazada feat/otra 2026-12-19"
} > "$G/agent-workflow/revisiones"
run "$R" rastro
has "nombra la revisión rechazada de la rama" "$out" "revisión rechazada: $c2 2026-12-20"
is "solo las rechazadas, y solo las de esta rama" "$(count '^revisión rechazada: ')" "1"
has "y la cuenta" "$out" "1 revisión rechazada,"

# lo que está sin commitear, y un traspaso
echo "a medias" >> "$R/src/resumen.js"; echo "nuevo" > "$R/src/nuevo.js"; echo "# Traspaso" > "$R/HANDOFF.md"
antes=$(sum "$R")
run "$R" rastro
has "nombra lo que está sin commitear" "$out" "sin commitear: src/resumen.js"
has "también un archivo nuevo" "$out" "sin commitear: src/nuevo.js"
has "nombra el traspaso" "$out" "traspaso: HANDOFF.md"
has "y lo cuenta" "$out" "3 archivos sin commitear"
is "rastro no cambia ningún archivo" "$(sum "$R")" "$antes"
(cd "$R/src" && bash "$SCRIPT" rastro > "$TMP/sub.out" 2>&1)
has "anda desde una subcarpeta" "$(cat "$TMP/sub.out")" "trabajo: rama feat/resumen contra main"
has "y desde ahí encuentra docs/estado.md" "$(cat "$TMP/sub.out")" "atajo: docs/estado.md:"

# --desde y --base
run "$R" rastro --desde "$c3";          exits "--desde elige el tramo" 0
has "y lo dice" "$out" "trabajo: rama feat/resumen desde $c3"
hasnt "sin lo anterior" "$out" "commit: $c2 "
run "$R" rastro --desde no-existe;      exits "--desde con algo que no existe termina con 3" 3
run "$R" rastro --base no-existe;       exits "--base con una rama que no existe termina con 3" 3
git -C "$R" branch desarrollo "$c3"
run "$R" rastro --base desarrollo
has "--base cambia contra qué se mide" "$out" "trabajo: rama feat/resumen contra desarrollo, "
hasnt "y deja afuera lo que la base ya tiene" "$out" "commit: $c2 "

# la base sale de guard-git.sh
mkdir -p "$R/.claude/hooks"; printf 'MAIN="desarrollo"\n' > "$R/.claude/hooks/guard-git.sh"
run "$R" rastro
has "la base sale de MAIN= de guard-git.sh" "$out" "contra desarrollo, "
rm -r "$R/.claude"

# en la rama principal, o en una rama ya integrada: los últimos commits
U="$TMP/uno"; new "$U"
run "$U" rastro
has "con un solo commit lo dice en singular" "$out" "trabajo: rama main, su último commit (con --desde"
M="$TMP/principal"; new "$M"
for i in 1 2 3 4 5; do ci "$M" "feat: Paso $i" "src/p$i.js"; done
run "$M" rastro;                        exits "en la rama principal termina con 0" 0
has "toma sus últimos commits y dice cómo elegir otro tramo" "$out" "trabajo: rama main, sus últimos 6 commits (con --desde <commit> se elige otro tramo)"
for i in $(seq 6 25); do ci "$M" "feat: Paso $i" "src/p$i.js"; done
run "$M" rastro
has "veinte como mucho" "$out" "sus últimos 20 commits"
is "y lista veinte" "$(count '^commit: ')" "20"
git -C "$M" checkout -q -b feat/integrada
run "$M" rastro
has "una rama sin commits propios toma también los últimos" "$out" "trabajo: rama feat/integrada, sus últimos 20 commits"
has "y dice por qué" "$out" "no tiene commits fuera de main"

# dos candidatas a base: no adivina
D="$TMP/dos"; new "$D"; git -C "$D" branch master; git -C "$D" checkout -q -b feat/x; ci "$D" "feat: Algo" src/x.js
run "$D" rastro;                        exits "con main y master a la vez no adivina la base y sigue" 0
has "lo dice" "$out" "no se pudo resolver la rama base"
has "y toma los últimos commits" "$out" "trabajo: rama feat/x, sus últimos 2 commits"

# los merges no cuentan
X="$TMP/merge"; new "$X"; git -C "$X" checkout -q -b feat/y; ci "$X" "feat: Uno" src/y.js
git -C "$X" checkout -q main; ci "$X" "feat: En main" src/z.js; git -C "$X" checkout -q feat/y
git -C "$X" merge -q --no-edit main >/dev/null 2>&1
run "$X" rastro
has "un merge no cuenta como commit del trabajo" "$out" "contra main, 1 commit"

# ============================== instrucciones ==============================
I="$TMP/instr"; new "$I"
run "$I" instrucciones;                 exits "sin archivos de instrucciones termina con 0" 0
has "y lo dice" "$out" "instrucciones: no hay CLAUDE.md ni AGENTS.md"
mkdir -p "$I/docs" "$I/src"; echo "x" > "$I/src/a.js"
cat > "$I/CLAUDE.md" <<'EOF'
# CLAUDE.md

Un sistema de préstamos para la biblioteca del barrio.

## Cómo trabajar

- **Fechas.** Dos fechas se comparan con `getTime()`, nunca como texto (agregada 2026-08-30).
- **Importación.** Antes de tocar la importación, leé `docs/importacion.md` y `src/a.js:12` (agregada 02/09/2026).
- **Multas.** La multa se calcula en `src/a.js` y no en la pantalla (agregada 2026-12-10).
- **Socios.** Un socio dado de baja no se borra (agregada 2026-08-30, revisada 2026-12-01).
- **Borde.** Esta línea tiene noventa días justos (agregada 2026-09-24).
- **Pasada.** Esta tiene noventa y uno, y nombra `docs/viejo/` y `src/falta.js:7` y `feat/...` y `npm test` y `*.test.js` y `src/*.test.js` y `bash scripts/x.sh` y `$RAIZ/x.md` y `docs/.../algo.md` y `suelto.md` (agregada 2026-09-23).
- **Rara.** Esta fecha no existe: 2026-13-45.
- **Sin fecha.** Esta línea nombra `docs/tampoco.md` y no tiene fecha.

```bash
echo "2026-01-01 adentro de un bloque no se lee"
```
EOF
run "$I" instrucciones;                 exits "instrucciones termina con 0" 0
has "dice cuánto pesa el archivo" "$out" "archivo: CLAUDE.md, $(wc -w < "$I/CLAUDE.md" | tr -d ' ') palabras"
has "una línea de más de 90 días es vieja, con su edad" "$out" "vieja: CLAUDE.md:7: 2026-08-30 (115 días): - **Fechas.** Dos fechas se comparan"
has "lee también dd/mm/aaaa" "$out" "vieja: CLAUDE.md:8: 2026-09-02 (112 días): - **Importación.**"
has "una reciente va como con fecha" "$out" "con fecha: CLAUDE.md:9: 2026-12-10 (13 días): - **Multas.**"
has "con dos fechas vale la última" "$out" "con fecha: CLAUDE.md:10: 2026-12-01 (22 días): - **Socios.**"
has "noventa días justos no es vieja" "$out" "con fecha: CLAUDE.md:11: 2026-09-24 (90 días)"
has "noventa y uno sí" "$out" "vieja: CLAUDE.md:12: 2026-09-23 (91 días)"
hasnt "una fecha que no existe no cuenta" "$out" "CLAUDE.md:13"
hasnt "lo de adentro de un bloque de código no se lee" "$out" "CLAUDE.md:17"
has "corta el texto de la línea" "$out" "nunca como..."
has "una ruta que no está, en una línea con fecha" "$out" "no existe: CLAUDE.md:8: docs/importacion.md"
hasnt "una que está, aunque lleve número de línea, no" "$out" "no existe: CLAUDE.md:8: src/a.js"
has "una carpeta que no está" "$out" "no existe: CLAUDE.md:12: docs/viejo/"
has "un archivo que no está, sin su número de línea" "$out" "no existe: CLAUDE.md:12: src/falta.js"
hasnt "el número de línea no es parte de la ruta" "$out" "falta.js:7"
is "lo que no es una ruta no se busca, ni las rutas de una línea sin fecha" "$(count '^no existe: ')" "3"
(cd "$I/src" && bash "$SCRIPT" instrucciones > "$TMP/sub2.out" 2>&1)
has "instrucciones anda desde una subcarpeta" "$(cat "$TMP/sub2.out")" "archivo: CLAUDE.md, "
is "cierra con la cuenta" "$(printf '%s\n' "$out" | tail -1)" "instrucciones: 1 archivo, $(wc -w < "$I/CLAUDE.md" | tr -d ' ') palabras, 6 líneas con fecha (3 de más de 90 días), 3 rutas que no existen, 0 descartes"

run "$I" instrucciones --dias 10
has "--dias cambia el umbral" "$out" "vieja: CLAUDE.md:9: 2026-12-10 (13 días)"
has "y la cuenta lo nombra" "$out" "(6 de más de 10 días)"
RETRO_HOY=2028-03-01 run "$I" instrucciones
has "cuenta bien un año bisiesto" "$out" "CLAUDE.md:7: 2026-08-30 (549 días)"
printf -- '- **Futura.** Esto todavía no pasó (agregada 2027-01-05).\n' > "$I/AGENTS.md"
run "$I" instrucciones
has "lee también AGENTS.md" "$out" "archivo: AGENTS.md, "
has "una fecha futura se dice" "$out" "con fecha: AGENTS.md:1: 2027-01-05 (fecha futura)"
has "y cuenta los dos archivos" "$out" "instrucciones: 2 archivos, "

# los descartes
cat > "$I/docs/estado.md" <<'EOF'
# Estado

## Descartado

Lo que se probó y no funcionó.

| Qué | Por qué | Qué lo reemplaza | Fecha | Quién |
|---|---|---|---|---|
| Hook que exige el ticket en cada commit | Trabó a quien commitea desde el celular | Una línea en "Git" | 2026-11-02 | Ana |
| <qué> | <por qué> | | | |

## Atajos provisorios

| Código | Atajo | Por qué | Cómo se resuelve | Quién | Actualizado |
|---|---|---|---|---|---|
| A-01 | Sin paginado | Pocos libros | Paginar | Ana | 2026-12-01 |
EOF
antes=$(sum "$I")
run "$I" instrucciones
has "lista lo descartado, con su línea y su motivo" "$out" "descartado: docs/estado.md:9: Hook que exige el ticket en cada commit (Trabó a quien commitea desde el celular)"
is "sin la fila de ejemplo ni las otras tablas" "$(count '^descartado: ')" "1"
has "y lo cuenta" "$out" "1 descarte"
is "instrucciones no cambia ningún archivo" "$(sum "$I")" "$antes"

# finales de línea de Windows
sed 's/$/\r/' "$I/CLAUDE.md" > "$TMP/crlf" && cp "$TMP/crlf" "$I/CLAUDE.md"
run "$I" instrucciones
has "un archivo con finales de línea de Windows da lo mismo" "$out" "vieja: CLAUDE.md:8: 2026-09-02 (112 días)"
has "y encuentra las mismas rutas" "$out" "no existe: CLAUDE.md:8: docs/importacion.md"

# sin git también anda
S2="$TMP/singit"; mkdir -p "$S2"; printf -- '- Regla (agregada 2026-12-22).\n' > "$S2/CLAUDE.md"
run "$S2" instrucciones;                exits "instrucciones anda sin git" 0
has "y lee la carpeta actual" "$out" "con fecha: CLAUDE.md:1: 2026-12-22 (1 día)"

# ============================== chequeos ==============================
C="$TMP/cheq"; new "$C"
run "$C" chequeos;                      exits "chequeos termina con 0" 0
has "un repo donde nada corre solo es un hallazgo" "$out" "sin guardrail: nada corre solo"
is "y la cuenta va en cero" "$(printf '%s\n' "$out" | tail -1)" "chequeos: 0 de CI, 0 hooks de git, 0 hooks del agente, 0 comandos escritos (0 que no existen), 0 scripts sueltos"

mkdir -p "$C/.github/workflows" "$C/.husky" "$C/.claude/hooks" "$C/scripts" "$C/src"
echo "name: ci" > "$C/.github/workflows/ci.yml"
echo "npm run lint" > "$C/.husky/pre-commit"
echo "repos: []" > "$C/.pre-commit-config.yaml"
echo "x" > "$C/scripts/verificar.sh"; echo "x" > "$C/src/servidor.js"
cat > "$C/.claude/settings.json" <<'EOF'
{
  "hooks": {
    "PreToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          { "type": "command", "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/guard-git.sh\"", "timeout": 10 }
        ]
      }
    ]
  }
}
EOF
cat > "$C/package.json" <<'EOF'
{
  "name": "biblioteca",
  "scripts": {
    "start": "node src/servidor.js",
    "lint": "eslint .",
    "typecheck": "tsc --noEmit",
    "test:unit": "node --test",
    "fmt": "prettier --check .",
    "fmt:write": "prettier --write .",
    "build": "tsc"
  }
}
EOF
cat > "$C/CLAUDE.md" <<'EOF'
# CLAUDE.md

## Comandos

```bash
npm test
npm test -- <archivo>
npm run test:unit
npm run formato
npm ci
node --test
node src/servidor.js
node src/no-esta.js
bash scripts/verificar.sh
bash scripts/falta.sh --rapido
bash "$CARPETA/x.sh"
node --watch src/ausente.js
npm run fmt:write
```

Fuera de un bloque, `npm run nada` no se lee.

```json
{ "esto": "npm run tampoco" }
```
EOF
antes=$(sum "$C")
run "$C" chequeos;                      exits "chequeos con todo termina con 0" 0
has "lista la CI" "$out" "ci: .github/workflows/ci.yml"
has "lista los hooks de git que viajan con el repo" "$out" "hook de git: .husky/pre-commit"
has "también pre-commit" "$out" "hook de git: .pre-commit-config.yaml"
has "lista los hooks del agente, sin las barras de escape" "$out" 'hook del agente: bash "$CLAUDE_PROJECT_DIR/.claude/hooks/guard-git.sh"'
has "lista cada comando escrito, con su línea" "$out" "comando: CLAUDE.md:6: npm test"
has "un script de npm que no está es un comando que no existe" "$out" 'no existe: CLAUDE.md:6: npm test (package.json no tiene el script "test")'
has "también con argumentos" "$out" 'no existe: CLAUDE.md:7: npm test -- <archivo> (package.json no tiene el script "test")'
has "también con npm run" "$out" 'no existe: CLAUDE.md:9: npm run formato (package.json no tiene el script "formato")'
hasnt "un script que está no" "$out" "no existe: CLAUDE.md:8"
hasnt "lo que npm trae de fábrica no" "$out" "no existe: CLAUDE.md:10"
hasnt "node con una opción y sin archivo no" "$out" "no existe: CLAUDE.md:11"
hasnt "un archivo que está no" "$out" "no existe: CLAUDE.md:12"
has "un archivo que no está sí" "$out" "no existe: CLAUDE.md:13: node src/no-esta.js (no está src/no-esta.js)"
hasnt "un script de bash que está no" "$out" "no existe: CLAUDE.md:14"
has "uno que no está sí" "$out" "no existe: CLAUDE.md:15: bash scripts/falta.sh --rapido (no está scripts/falta.sh)"
hasnt "una ruta con una variable no se busca" "$out" "no existe: CLAUDE.md:16"
has "una opción antes del archivo no lo tapa" "$out" "no existe: CLAUDE.md:17: node --watch src/ausente.js (no está src/ausente.js)"
hasnt "un script con dos puntos en el nombre que sí está" "$out" "no existe: CLAUDE.md:18"
hasnt "fuera de un bloque no se lee" "$out" "npm run nada"
hasnt "un bloque que no es de consola no se lee" "$out" "tampoco"
has "un chequeo de package.json que nada corre está suelto" "$out" "suelto: package.json: typecheck"
hasnt "el que corre un hook de git no" "$out" "suelto: package.json: lint"
hasnt "el que nombra CLAUDE.md no" "$out" "suelto: package.json: test:unit"
hasnt "lo que no es un chequeo no se mira" "$out" "suelto: package.json: build"
has "que corra fmt:write no es que corra fmt" "$out" "suelto: package.json: fmt ("
hasnt "y el que sí corre no está suelto" "$out" "suelto: package.json: fmt:write"
hasnt "con algo que corre solo no dice sin guardrail" "$out" "sin guardrail"
is "cierra con la cuenta" "$(printf '%s\n' "$out" | tail -1)" "chequeos: 1 de CI, 2 hooks de git, 1 hook del agente, 13 comandos escritos (6 que no existen), 2 scripts sueltos"
is "chequeos no cambia ningún archivo" "$(sum "$C")" "$antes"

# los bloques de Windows, que son los que escribe setup-repo ahí
W="$TMP/ventanas"; new "$W"; echo '{"scripts":{"test":"x"}}' > "$W/package.json"
printf '```powershell\nnpm run nada\nbash no/esta.sh\n```\n\n```PowerShell\nnpm test\n```\n\n```cmd\nnpm run otra\n```\n\n```json\nnpm run json\n```\n' > "$W/CLAUDE.md"
run "$W" chequeos
has "lee un bloque powershell" "$out" "no existe: CLAUDE.md:2: npm run nada"
has "con todos sus comandos" "$out" "no existe: CLAUDE.md:3: bash no/esta.sh"
has "sin mirar las mayúsculas, y uno de cmd" "$out" "4 comandos escritos (3 que no existen)"

# una fila con un "menor que" no es un texto de ejemplo
E="$TMP/menor"; new "$E"; mkdir -p "$E/docs"
printf '# Estado\n\n## Descartado\n\n| Qué | Por qué |\n|---|---|\n| Caché | la latencia ya es < 50 ms y el tope es > 80 |\n| <qué se descartó> | <por qué> |\n' > "$E/docs/estado.md"
run "$E" instrucciones
has "un descarte con un menor que se lista" "$out" "descartado: docs/estado.md:7: Caché"
has "y el texto de ejemplo sigue sin contar" "$out" "1 descarte"

# la main local quedó atrás: lo que se trajo de origin/main no es de este trabajo
A2="$TMP/vieja-a"; new "$A2"; echo x > "$A2/src/s.js"; ci "$A2" "feat: Agrega s" src/s.js
git init -q --bare -b main "$TMP/vieja.git"; git -C "$A2" remote add origin "$TMP/vieja.git"; git -C "$A2" push -q origin main
B2="$TMP/vieja-b"; git -c core.autocrlf=false clone -q -c core.autocrlf=false "$TMP/vieja.git" "$B2"
git -C "$B2" config user.email prueba@example.com; git -C "$B2" config user.name "Ana Prueba"
ci "$A2" "feat: Cambia s" src/s.js; ci "$A2" "fix: Corrige s" src/s.js; git -C "$A2" push -q origin main
git -C "$B2" checkout -q -b feat/mia; ci "$B2" "feat: Agrega la lista" src/lista.js
git -C "$B2" fetch -q; git -C "$B2" merge -q --no-edit origin/main
run "$B2" rastro
has "con la base local atrás, cuenta solo los commits de la rama" "$out" "trabajo: rama feat/mia contra main, 1 commit"
has "y dice desde dónde midió" "$out" "nota: se mide desde origin/main, que está más adelante que main"
hasnt "el arreglo de otra persona no es trabajo rehecho" "$out" "rehecho:"

# un hook local no viaja con el repo
L="$TMP/local"; new "$L"; printf '#!/bin/sh\n' > "$L/.git/hooks/pre-commit"; echo "x" > "$L/.git/hooks/pre-push.sample"
run "$L" chequeos
hasnt "los hooks de ejemplo no se listan" "$out" ".sample"
has "un hook de .git/hooks se nombra como local" "$out" "hook de git: .git/hooks/pre-commit (local: no viaja con el repo)"
has "y solo con eso sigue sin guardrail" "$out" "sin guardrail"
mkdir -p "$L/ganchos"; echo "x" > "$L/ganchos/commit-msg"; git -C "$L" config core.hooksPath ganchos
run "$L" chequeos
has "con core.hooksPath lista los de esa carpeta" "$out" "hook de git: ganchos/commit-msg"
hasnt "y ya no dice sin guardrail" "$out" "sin guardrail"

# solo hooks del agente, un hook que está en dos listas, y el singular
A="$TMP/soloagente"; new "$A"; mkdir -p "$A/.claude"
printf '{ "hooks": { "Stop": [ { "hooks": [ { "type": "command", "command": "npm test" } ] } ] } }\n' > "$A/.claude/settings.json"
run "$A" chequeos
has "lee un settings.json escrito en una línea" "$out" "hook del agente: npm test"
hasnt "con un hook del agente no dice sin guardrail" "$out" "sin guardrail"
H="$TMP/husky"; new "$H"; mkdir -p "$H/.husky"; echo "npm test" > "$H/.husky/pre-commit"; git -C "$H" config core.hooksPath .husky
run "$H" chequeos
is "un hook que está en .husky y en core.hooksPath se lista una vez" "$(count '^hook de git: .husky/pre-commit')" "1"
has "y se cuenta una vez" "$out" "1 hook de git,"
O="$TMP/unroto"; new "$O"; printf '```bash\nbash no/esta.sh\n```\n' > "$O/CLAUDE.md"
run "$O" chequeos
has "uno solo va en singular" "$out" "1 comando escrito (1 que no existe)"

# un package.json escrito en una línea
J="$TMP/unalinea"; new "$J"
printf '{ "name": "x", "scripts": { "test": "node -e \\"if (1) { process.exit(0) }\\"", "lint": "eslint ." }, "devDependencies": { "check": "1.0.0" } }\n' > "$J/package.json"
printf '```bash\nnpm test\nnpm run formato\n```\n' > "$J/CLAUDE.md"
run "$J" chequeos
hasnt "entiende un package.json escrito en una línea" "$out" "no existe: CLAUDE.md:2"
has "y sigue viendo el script que falta" "$out" "no existe: CLAUDE.md:3: npm run formato"
has "encuentra el script que viene después de un valor con llaves" "$out" "suelto: package.json: lint"
hasnt "lo que está fuera de scripts no es un script" "$out" "suelto: package.json: check"
printf '{ "scripts": { "build": "lint", "test": "echo \\"}\\"", "typecheck": "tsc" } }\n' > "$J/package.json"
printf '```bash\nnpm run lint\nnpm test\n```\n' > "$J/CLAUDE.md"
run "$J" chequeos
has "el valor de un script no es el nombre de otro" "$out" "no existe: CLAUDE.md:2: npm run lint"
hasnt "y el que sí está sigue estando" "$out" "no existe: CLAUDE.md:3"
has "una llave después de una comilla escapada no cierra los scripts" "$out" "suelto: package.json: typecheck"

# sin package.json no hay scripts que comparar
P="$TMP/sinpkg"; new "$P"; printf '```bash\nnpm test\npytest\n```\n' > "$P/CLAUDE.md"
run "$P" chequeos
has "sin package.json lista el comando" "$out" "comando: CLAUDE.md:2: npm test"
hasnt "y no lo da por inexistente" "$out" "no existe:"

# sin git también anda
run "$S2" chequeos;                     exits "chequeos anda sin git" 0

is "el script no tiene retornos de carro" "$(tr -cd '\r' < "$SCRIPT" 2>/dev/null | wc -c | tr -d ' ')" "0"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; fi
[ "$fails" -eq 0 ]
