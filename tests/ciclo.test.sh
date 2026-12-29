#!/usr/bin/env bash
# Prueba de comportamiento de ciclo.sh, el script con el que test-first corre cada rojo, cada
# verde, cada refactor y el canario, y arma la tabla de evidencia.
# Uso (en Windows, desde Git Bash): bash tests/ciclo.test.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/skills/test-first/ciclo.sh"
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
sum() { (cd "$1" && find . -type f -not -path './.git/*' | sort | xargs cat | cksum); }
T="bash tests/calc.test.sh"

# new <repo>: un proyecto con una calculadora que suma, su test y una especificación con tres
# criterios (CA-01 con test; CA-02 y CA-03 sin test) y un ejemplo en un bloque de código.
new() {
  mkdir -p "$1/src" "$1/tests" "$1/docs"
  git -C "$1" init -q
  git -C "$1" config user.email prueba@example.com
  git -C "$1" config user.name "Ana Prueba"
  git -C "$1" config core.autocrlf false
  printf '%s\n' '# calc.sh <a> <b>: suma.' 'echo $(( $1 + $2 ))' > "$1/src/calc.sh"
  printf '%s\n' 'out=$(bash src/calc.sh 2 3)' \
    '[ "$out" = 5 ] || { echo "CA-01: suma esperaba 5 y dio $out"; exit 1; }' 'echo "ok CA-01"' > "$1/tests/calc.test.sh"
  cat > "$1/docs/especificacion.md" <<'EOF'
# Especificación

## Pasos

```markdown
| CA-99 | un ejemplo | pasa algo | se ve algo | | el test |
```

### Paso 1: sumar y restar

| Código | Dado | Cuando | Entonces | No debe | Cómo se verifica |
|---|---|---|---|---|---|
| CA-01 | dos números | se suman | sale la suma | | el test |
| CA-02 | dos números | se restan | sale la resta | | el test |

### Paso 2: multiplicar

| Código | Dado | Cuando | Entonces | No debe | Cómo se verifica |
|---|---|---|---|---|---|
| CA-03 | dos números | se multiplican | sale el producto | | el test |

## Historial

| 0.1 | 2026-12-01 | Se nombra CA-01 otra vez acá | Ana |
EOF
  echo "# Proyecto" > "$1/README.md"
  git -C "$1" add -A && git -C "$1" commit -q -m "Arranca"
  git -C "$1" switch -q -c feat/restar
}
test_resta() {  # suma al test la comprobación de CA-02
  printf '%s\n' 'out=$(bash src/calc.sh resta 5 3 2>&1)' \
    '[ "$out" = 2 ] || { echo "CA-02: resta esperaba 2 y dio $out"; exit 1; }' 'echo "ok CA-02"' >> "$1/tests/calc.test.sh"
}
codigo_resta() {
  printf '%s\n' '# calc.sh [resta|por] <a> <b>.' 'case "$1" in' '  resta) echo $(( $2 - $3 )) ;;' \
    '  *) echo $(( $1 + $2 )) ;;' 'esac' > "$1/src/calc.sh"
}
test_por() {
  printf '%s\n' 'out=$(bash src/calc.sh por 4 3 2>&1)' \
    '[ "$out" = 12 ] || { echo "CA-03: por esperaba 12 y dio $out"; exit 1; }' 'echo "ok CA-03"' >> "$1/tests/calc.test.sh"
}
codigo_por() {
  printf '%s\n' '# calc.sh [resta|por] <a> <b>.' 'case "$1" in' '  resta) echo $(( $2 - $3 )) ;;' \
    '  por) echo $(( $2 * $3 )) ;;' '  *) echo $(( $1 + $2 )) ;;' 'esac' > "$1/src/calc.sh"
}
test_cero() {  # suma al test un caso que el código ya cumple
  printf '%s\n' 'out=$(bash src/calc.sh 0 0)' \
    '[ "$out" = 0 ] || { echo "CA-01: cero esperaba 0 y dio $out"; exit 1; }' 'echo "ok CA-01 cero"' >> "$1/tests/calc.test.sh"
}
# ciclo1 <repo>: deja cerrado el primer ciclo (rojo y verde de CA-02), sin commitear.
ciclo1() {
  new "$1"; test_resta "$1"
  run "$1" rojo CA-02 --espera "resta esperaba 2" -- $T
  codigo_resta "$1"
  run "$1" verde
}

# --- uso ---
mkdir -p "$TMP/suelto"
run "$TMP/suelto" estado
exits "afuera de un repo sale con 1" 1
has "y lo dice" "$out" "No es un repositorio git"

R="$TMP/uso"; new "$R"
run "$R" cualquiera
exits "un comando que no existe es un error de uso" 5
has "y muestra el uso" "$out" "Uso: ciclo.sh"
run "$R" rojo CA-02 -- $T
exits "rojo sin --espera es un error de uso" 5
run "$R" rojo CA-02 --espera "" -- $T
exits "rojo con --espera vacío es un error de uso" 5
run "$R" rojo CA-02 --espera "algo"
exits "rojo sin comando es un error de uso" 5
run "$R" rojo CA2 --espera "algo" -- $T
exits "un código que no es CA-xx es un error de uso" 5
run "$R" verde de-mas
exits "verde con argumentos es un error de uso" 5
run "$R" evidencia de-mas
exits "evidencia con argumentos es un error de uso" 5
run "$R" canario bash tests/calc.test.sh
exits "canario con un comando sin -- es un error de uso" 5

# --- estado ---
antes=$(sum "$R")
run "$R" estado
exits "estado sale con 0" 0
has "dice la rama" "$out" "rama: feat/restar"
has "dice dónde está la especificación" "$out" "especificación: docs/especificacion.md"
has "cuenta los criterios, sin el ejemplo del bloque ni el del historial" "$out" "criterios: 3"
has "un criterio con test dice dónde, con su paso" "$out" "CA-01 (paso 1): tests/calc.test.sh:2"
has "un criterio sin test lo dice" "$out" "CA-02 (paso 1): sin test"
has "y el del otro paso" "$out" "CA-03 (paso 2): sin test"
R2="$TMP/criterio-repetido"; new "$R2"
printf '%s\n' '' '### Paso 3: restar de nuevo' '' '| CA-02 | dos números | se restan otra vez | sale la resta | | el test |' >> "$R2/docs/especificacion.md"
run "$R2" estado
has "un criterio escrito en dos filas cuenta una vez" "$out" "criterios: 3"
is "y sale en una sola línea" "$(printf '%s\n' "$out" | grep -c '^CA-02 ')" "1"
has "resume los que no tienen test" "$out" "sin test: CA-02, CA-03"
hasnt "el ejemplo del bloque de código no cuenta" "$out" "CA-99"
has "sin ciclos lo dice" "$out" "ciclos: 0"
run "$R"
has "sin argumentos es estado" "$out" "criterios: 3"
is "estado no cambia ningún archivo" "$(sum "$R")" "$antes"
is "ni deja nada sin commitear" "$(git -C "$R" status --short)" ""

printf '%s\n' 'echo "CA-01 y CA-03 juntos"' > "$R/tests/otro.test.sh"
run "$R" estado
has "un criterio en varios tests dice el primero y cuántos más" "$out" "CA-01 (paso 1): tests/calc.test.sh:2 y 2 más"
has "un test sin commitear también cuenta" "$out" "CA-03 (paso 2): tests/otro.test.sh:1"
rm "$R/tests/otro.test.sh"
echo "CA-02 nombrado en el código, no en un test" >> "$R/src/calc.sh"
run "$R" estado
has "un código nombrado afuera de los tests no cuenta" "$out" "CA-02 (paso 1): sin test"
git -C "$R" checkout -q -- src/calc.sh

R="$TMP/sin-spec"; new "$R"; git -C "$R" rm -q docs/especificacion.md; git -C "$R" commit -q -m "Sin especificación"
run "$R" estado
exits "sin especificación, estado sale con 0" 0
has "y lo dice" "$out" "especificación: no hay docs/especificacion.md"
has "con cero criterios" "$out" "criterios: 0"

R="$TMP/crlf"; new "$R"; sed -i 's/$/\r/' "$R/docs/especificacion.md"
run "$R" estado
has "una especificación con retornos de carro se lee igual" "$out" "CA-03 (paso 2): sin test"

# --- rojo ---
R="$TMP/rojo"; new "$R"; test_resta "$R"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
exits "un rojo que falla por lo esperado sale con 0" 0
has "dice el ciclo y el criterio" "$out" "rojo: ciclo 1, CA-02"
has "dice el comando" "$out" "comando: bash tests/calc.test.sh"
has "dice con qué salió el comando" "$out" "el comando salió con: 1"
has "copia la línea de la falla" "$out" "falla: CA-02: resta esperaba 2 y dio 5"
has "dice qué tests cambiaron" "$out" "tests que cambiaron: tests/calc.test.sh"
is "rojo no deja nada nuevo en el árbol" "$(git -C "$R" status --short)" " M tests/calc.test.sh"
run "$R" estado
has "estado cuenta el ciclo abierto" "$out" "ciclos: 1 (el 1 está en rojo)"
has "y el criterio ya tiene test" "$out" "CA-02 (paso 1): tests/calc.test.sh:5"

run "$R" rojo CA-02 --espera "RESTA ESPERABA 2" -- $T
exits "lo esperado se busca sin mirar mayúsculas" 0
has "repetir el rojo no abre otro ciclo" "$out" "rojo: ciclo 1, CA-02"

R="$TMP/rojo-pasa"; new "$R"
run "$R" rojo CA-01 --espera "suma esperaba 5" -- $T
exits "si el comando pasa no hay rojo: sale con 2" 2
has "y lo dice" "$out" "no hay rojo: el comando pasó"
has "y nombra cómo registrar un test que ya pasa" "$out" "ciclo.sh fija"
run "$R" estado
has "y no se registra" "$out" "ciclos: 0"

R="$TMP/rojo-otro"; new "$R"; test_resta "$R"
run "$R" rojo CA-02 --espera "resta no existe" -- $T
exits "si falla por otro motivo sale con 3" 3
has "y dice qué no encontró" "$out" 'la salida no nombra "resta no existe"'
has "y muestra la salida" "$out" "CA-02: resta esperaba 2 y dio 5"
run "$R" estado
has "y no se registra" "$out" "ciclos: 0"
run "$R" rojo CA-02 --espera "algo" -- comando-que-no-existe-xyz
exits "un comando que no se puede correr sale con 3" 3
has "y lo dice" "$out" "el comando no se pudo correr"

run "$R" rojo CA-02 --espera "dio 5" -- bash -c 'echo "a  b (x*)"; bash tests/calc.test.sh'
exits "un comando con argumentos con espacios se corre entero" 0
has "y se guarda tal cual" "$out" 'comando: bash -c echo "a  b (x*)"; bash tests/calc.test.sh'
run "$R" rojo CA-02 --espera "b (x*)" -- bash -c 'echo "a  b (x*)"; exit 1'
exits "lo esperado se busca como texto, no como patrón" 0
run "$R" rojo --espera "dio 5" -- $T
exits "un rojo sin criterio vale" 0
has "y lo dice" "$out" "rojo: ciclo 1, sin criterio"
run "$R" rojo CA-02 CA-03 --espera "dio 5" -- $T
has "un rojo puede nombrar más de un criterio" "$out" "rojo: ciclo 1, CA-02 CA-03"

R="$TMP/rojo-codigo"; new "$R"; test_resta "$R"; codigo_resta "$R"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
exits "con código modificado antes del rojo sale con 4" 4
has "y nombra el archivo" "$out" "src/calc.sh"
has "y dice qué hacer" "$out" "antes del rojo solo cambian tests"
run "$R" estado
has "y no se registra" "$out" "ciclos: 0"
git -C "$R" checkout -q -- src/calc.sh
echo 'echo nuevo' > "$R/src/nuevo.sh"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
exits "un archivo de código nuevo también frena el rojo" 4
has "y lo nombra" "$out" "src/nuevo.sh"
rm "$R/src/nuevo.sh"
echo "una nota" >> "$R/README.md"; echo "| 0.2 | hoy | algo | Ana |" >> "$R/docs/especificacion.md"; echo '{}' > "$R/config.json"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
exits "documentación y configuración modificadas no frenan el rojo" 0

R="$TMP/rojo-viejo"; new "$R"
printf '%s\n' 'echo "falla de siempre"; exit 1' > "$R/tests/viejo.test.sh"; git -C "$R" add -A; git -C "$R" commit -q -m "Un test que ya fallaba"
run "$R" rojo --espera "falla de siempre" -- bash tests/viejo.test.sh
exits "un rojo sin tests cambiados vale" 0
has "pero avisa" "$out" "aviso: ningún archivo de test cambió"

# --- verde ---
R="$TMP/verde-sin"; new "$R"
run "$R" verde
exits "verde sin un rojo abierto sale con 6" 6
has "y lo dice" "$out" "no hay un rojo abierto"

R="$TMP/verde"; new "$R"; test_resta "$R"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
run "$R" verde
exits "verde con el test todavía en rojo sale con 2" 2
has "y lo dice" "$out" "todavía en rojo"
has "y dice dónde quedó la salida entera" "$out" "salida completa: "
has "y muestra la salida" "$out" "CA-02: resta esperaba 2 y dio 5"
run "$R" estado
has "y el ciclo sigue abierto" "$out" "ciclos: 1 (el 1 está en rojo)"
git -C "$R" add -A; git -C "$R" commit -q -m "test: Resta"
codigo_resta "$R"
run "$R" verde
exits "un verde con el código hecho sale con 0, aunque el test se haya commiteado" 0
has "dice el ciclo y el criterio" "$out" "verde: ciclo 1, CA-02"
has "corre el comando del rojo" "$out" "comando: bash tests/calc.test.sh"
has "dice qué código cambió" "$out" "cambió: src/calc.sh (+5 -2)"
run "$R" estado
has "estado cuenta el ciclo cerrado" "$out" "ciclos: 1"
hasnt "y ya no hay rojo abierto" "$out" "está en rojo"
run "$R" verde
exits "un segundo verde sin rojo sale con 6" 6

R="$TMP/verde-test"; new "$R"; test_resta "$R"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
sed -i 's/= 2 \]/= 5 ]/' "$R/tests/calc.test.sh"
run "$R" verde
exits "si el test cambió después del rojo, verde sale con 7" 7
has "y nombra el test" "$out" "tests/calc.test.sh"
has "y dice qué hacer" "$out" "el rojo se corre de nuevo"
run "$R" estado
has "y el ciclo sigue abierto" "$out" "ciclos: 1 (el 1 está en rojo)"
git -C "$R" checkout -q -- tests/calc.test.sh; test_resta "$R"
echo 'echo "otro test"' > "$R/tests/nuevo.test.sh"
run "$R" verde
exits "un test nuevo después del rojo también frena" 7
has "y lo nombra" "$out" "tests/nuevo.test.sh"
rm "$R/tests/nuevo.test.sh"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
codigo_resta "$R"
run "$R" verde
exits "con el rojo corrido de nuevo, el verde vale" 0

R="$TMP/verde-sin-codigo"; new "$R"
printf '%s\n' 'grep -q listo datos.txt || { echo "CA-02: falta listo"; exit 1; }' >> "$R/tests/calc.test.sh"; echo "nada" > "$R/datos.txt"
run "$R" rojo CA-02 --espera "falta listo" -- $T
echo "listo" > "$R/datos.txt"
run "$R" verde
exits "un verde sin cambios de código vale" 0
has "pero avisa" "$out" "aviso: no cambió ningún archivo de código"

# --- el segundo ciclo ---
R="$TMP/dos"; ciclo1 "$R"
exits "el primer ciclo cierra" 0
test_por "$R"
run "$R" rojo CA-03 --espera "por esperaba 12" -- $T
exits "el segundo rojo vale sin haber commiteado el primero" 0
has "y es el ciclo 2" "$out" "rojo: ciclo 2, CA-03"
codigo_por "$R"
run "$R" verde
has "y cierra" "$out" "verde: ciclo 2, CA-03"

R="$TMP/dos-codigo"; ciclo1 "$R"
echo '# un cambio suelto' >> "$R/src/calc.sh"
test_por "$R"
run "$R" rojo CA-03 --espera "por esperaba 12" -- $T
exits "código cambiado después del último verde frena el rojo siguiente" 4
has "y dice desde cuándo" "$out" "desde el último verde"
git -C "$R" add -A; git -C "$R" commit -q -m "Todo junto"
run "$R" rojo CA-03 --espera "por esperaba 12" -- $T
exits "aunque se haya commiteado" 4

# --- refactor ---
R="$TMP/refactor-sin"; new "$R"
run "$R" refactor
exits "refactor sin un ciclo cerrado sale con 6" 6
test_resta "$R"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
run "$R" refactor
exits "refactor con un rojo abierto sale con 6" 6
has "y lo dice" "$out" "hay un rojo abierto"

R="$TMP/refactor"; ciclo1 "$R"
sed -i 's/^# calc.sh .*/# calc.sh: una calculadora./' "$R/src/calc.sh"
run "$R" refactor
exits "un refactor que deja los tests en verde sale con 0" 0
has "lo dice" "$out" "refactor: pasa"
has "dice qué código cambió" "$out" "cambió: src/calc.sh (+1 -1)"
test_por "$R"
run "$R" rojo CA-03 --espera "por esperaba 12" -- $T
exits "y el rojo siguiente vale" 0

R="$TMP/refactor-rompe"; ciclo1 "$R"
sed -i 's/\$2 - \$3/$3 - $2/' "$R/src/calc.sh"
run "$R" refactor
exits "un refactor que rompe un test sale con 2" 2
has "y lo dice" "$out" "el refactor rompió algo"
test_por "$R"
run "$R" rojo CA-03 --espera "por esperaba 12" -- $T
exits "y no cuenta: el rojo siguiente sigue frenado" 4

# Qué cuenta como archivo de test: el que está en una carpeta de tests, se llame como se llame,
# y el que tiene nombre de test, esté donde esté.
R="$TMP/test-por-carpeta"; new "$R"; test_resta "$R"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
echo 'echo "una ayuda de los tests"' > "$R/tests/ayuda.sh"; codigo_resta "$R"
run "$R" verde
exits "un archivo de la carpeta de tests es un test aunque no se llame como uno" 7
has "y lo nombra" "$out" "tests/ayuda.sh"
R="$TMP/test-por-nombre"; new "$R"; test_resta "$R"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
echo 'echo "un test al lado del código"' > "$R/src/calc_test.sh"; codigo_resta "$R"
run "$R" verde
exits "un archivo con nombre de test es un test aunque esté al lado del código" 7
has "y lo nombra" "$out" "src/calc_test.sh"

R="$TMP/refactor-test"; ciclo1 "$R"
sed -i 's/^# calc.sh .*/# calc.sh: una calculadora./' "$R/src/calc.sh"; echo 'echo "ok de más"' >> "$R/tests/calc.test.sh"
run "$R" refactor
exits "un refactor que cambia tests sale con 7" 7
has "y nombra el test" "$out" "tests/calc.test.sh"

R="$TMP/refactor-cmd"; ciclo1 "$R"
sed -i 's/^# calc.sh .*/# calc.sh: una calculadora./' "$R/src/calc.sh"
run "$R" refactor -- bash -c 'echo "toda la suite"; exit 1'
exits "refactor con -- corre ese comando" 2
has "y se ve su salida" "$out" "toda la suite"

# --- canario ---
R="$TMP/canario-sin"; new "$R"
run "$R" canario
exits "canario sin un ciclo cerrado sale con 6" 6

R="$TMP/canario"; ciclo1 "$R"
run "$R" canario
exits "canario sin ningún cambio puesto sale con 4" 4
has "y lo dice" "$out" "no hay ningún cambio de código puesto"
echo 'echo "de más"' >> "$R/tests/calc.test.sh"
sed -i 's/\$2 - \$3/$2 + $3/' "$R/src/calc.sh"
run "$R" canario
exits "canario con un test cambiado sale con 4" 4
has "y lo dice" "$out" "el canario no toca los tests"
git -C "$R" checkout -q -- tests/calc.test.sh; test_resta "$R"
run "$R" canario
exits "un canario que los tests ven sale con 0" 0
has "lo dice con el archivo y la línea" "$out" "canario: lo vieron (src/calc.sh:3)"
has "y recuerda deshacerlo" "$out" "deshacé el cambio"
test_por "$R"
run "$R" rojo CA-03 --espera "por esperaba 12" -- $T
exits "con el canario puesto, el rojo siguiente se frena" 4
run "$R" evidencia
has "y evidencia avisa que hay código distinto del último verde" "$out" "aviso: hay código distinto del último verde: src/calc.sh"
git -C "$R" checkout -q -- tests/calc.test.sh; test_resta "$R"; codigo_resta "$R"
run "$R" evidencia
hasnt "deshecho el canario, el aviso se va" "$out" "código distinto del último verde"
has "y el canario queda en la evidencia" "$out" "canario: lo vieron (src/calc.sh:3)"

R="$TMP/canario-vivo"; ciclo1 "$R"
sed -i 's/\$1 + \$2/$1 + $2 + 0/' "$R/src/calc.sh"
run "$R" canario
exits "un canario que ningún test ve sale con 2" 2
has "y lo dice con el archivo y la línea" "$out" "canario: nadie lo vio (src/calc.sh:4)"
codigo_resta "$R"
sed -i 's/\$2 - \$3/$2 + $3/' "$R/src/calc.sh"
run "$R" canario -- bash -c 'echo "otra suite"'
exits "canario con -- corre ese comando" 2
has "y se ve cuál fue" "$out" "comando: bash -c echo \"otra suite\""

# --- fija: un test que pasa sin cambiar código ---
R="$TMP/fija"; new "$R"; test_cero "$R"
antes=$(sum "$R")
run "$R" fija CA-01 -- $T
exits "fija con un test nuevo que pasa sale con 0" 0
has "dice qué fijó" "$out" "fija: CA-01"
has "y el comando" "$out" "comando: bash tests/calc.test.sh"
has "y qué tests cambiaron" "$out" "tests que cambiaron: tests/calc.test.sh"
has "y que todavía nadie lo vio fallar" "$out" "nunca se vio fallar"
is "fija no cambia ningún archivo" "$(sum "$R")" "$antes"
run "$R" evidencia
has "evidencia lo lista aunque no haya ciclos" "$out" "pasó de entrada: CA-01 (tests/calc.test.sh)"
run "$R" fija CA-01 -- $T
exits "fija sin ningún test nuevo sale con 4" 4
has "y lo dice" "$out" "ningún archivo de test cambió"
test_cero "$R"
run "$R" fija -- $T
exits "fija vale sin criterio" 0
run "$R" evidencia
has "y evidencia lo dice así" "$out" "pasó de entrada: sin criterio (tests/calc.test.sh)"
run "$R" fija CA-01
exits "fija sin comando es un error de uso" 5
run "$R" fija CA-1x -- $T
exits "fija con un código que no es CA-xx es un error de uso" 5

R="$TMP/fija-rojo"; new "$R"; test_resta "$R"
run "$R" fija CA-02 -- $T
exits "fija con un test que falla sale con 2" 2
has "y dice que eso es un rojo" "$out" "ciclo.sh rojo"
run "$R" evidencia
hasnt "y no registra nada" "$out" "pasó de entrada"

R="$TMP/fija-codigo"; new "$R"; test_cero "$R"; codigo_resta "$R"
run "$R" fija CA-01 -- $T
exits "fija con código cambiado sale con 4" 4
has "y nombra el archivo" "$out" "src/calc.sh"

R="$TMP/fija-abierto"; new "$R"; test_resta "$R"
run "$R" rojo CA-02 --espera "resta esperaba 2" -- $T
run "$R" fija CA-02 -- $T
exits "fija con un rojo abierto sale con 6" 6

R="$TMP/fija-despues"; ciclo1 "$R"; test_cero "$R"
run "$R" fija CA-01 -- $T
exits "fija después de un ciclo cerrado sale con 0" 0
sed -i 's/\$2 - \$3/$2 + $3/' "$R/src/calc.sh"
run "$R" canario
exits "y el canario siguiente corre: el test fijado ya es parte de la base" 0
codigo_resta "$R"; test_por "$R"
run "$R" rojo CA-03 --espera "por esperaba 12" -- $T
exits "y el rojo siguiente también" 0
run "$R" evidencia
has "evidencia trae el ciclo y el test fijado" "$out" "pasó de entrada: CA-01 (tests/calc.test.sh)"

R="$TMP/fija-primero"; new "$R"; test_cero "$R"
run "$R" fija CA-01 -- $T
sed -i 's/\$1 + \$2/$1 - $2/' "$R/src/calc.sh"
run "$R" canario
exits "un test fijado antes del primer ciclo tiene su canario: sale con 0" 0
has "y lo vieron" "$out" "canario: lo vieron (src/calc.sh:2)"
has "corre con el comando con que se fijó" "$out" "comando: bash tests/calc.test.sh"
has "y manda comprobar que el cambio se deshizo" "$out" "git diff"
run "$R" refactor
exits "con solo un test fijado, refactor corre: con el código roto sale con 2" 2
sed -i 's/\$1 - \$2/$1 + $2/' "$R/src/calc.sh"
run "$R" refactor -- $T
exits "y con el código sano sale con 0" 0
run "$R" evidencia
has "evidencia muestra ese cierre aunque no haya ciclos" "$out" "cierre: \`$T\` en verde"
has "y el canario" "$out" "canario: lo vieron (src/calc.sh:2)"
hasnt "sin una tabla vacía" "$out" "| Ciclo |"

R="$TMP/fija-otro-comando"; ciclo1 "$R"; test_cero "$R"
run "$R" fija CA-01 -- $T otro
sed -i 's/\$2 - \$3/$2 + $3/' "$R/src/calc.sh"
run "$R" canario
exits "después de un rojo, el canario corre aunque fija haya usado otro comando" 0
hasnt "y fija no pisa el comando del último rojo" "$out" "calc.test.sh otro"

# --- evidencia ---
R="$TMP/evidencia-vacia"; new "$R"
run "$R" evidencia
exits "evidencia sin ciclos sale con 0" 0
has "y lo dice" "$out" "ciclos: 0"
hasnt "sin la tabla" "$out" "| Ciclo |"
has "y también recuerda las partes del informe" "$out" "informe: lo de arriba va entero"
R="$TMP/evidencia-sin-suite"; ciclo1 "$R"
run "$R" evidencia
has "sin cierre lo dice" "$out" "cierre: ninguno"
has "y manda correr la suite entera si los ciclos corrieron una parte" "$out" "si el comando de los ciclos no es el de toda la suite, falta \`ciclo.sh refactor -- <comando de toda la suite>\`"

R="$TMP/evidencia"; ciclo1 "$R"
sed -i 's/^# calc.sh .*/# calc.sh: una calculadora./' "$R/src/calc.sh"
run "$R" refactor
test_por "$R"
run "$R" rojo CA-03 --espera "por esperaba 12" -- $T
antes=$(sum "$R")
run "$R" evidencia
exits "evidencia sale con 0" 0
has "dice la rama" "$out" "rama: feat/restar"
has "trae el encabezado de la tabla" "$out" "| Ciclo | Criterio | Comando | Rojo | Verde |"
has "una fila por ciclo cerrado, con la falla y lo que cambió" "$out" '| 1 | CA-02 | `bash tests/calc.test.sh` | CA-02: resta esperaba 2 y dio 5 | pasa; src/calc.sh (+5 -2) |'
has "el ciclo abierto figura como tal" "$out" '| 2 | CA-03 | `bash tests/calc.test.sh` | CA-03: por esperaba 12 y dio 4 | sin verde |'
has "el cierre dice con qué comando pasó" "$out" "cierre: \`bash tests/calc.test.sh\` en verde"
has "y manda mirar que sea el de toda la suite" "$out" "si no es el de toda la suite, falta"
has "dice si falta el canario" "$out" "canario: ninguno"
has "lista los criterios sin test" "$out" "sin test: ninguno"
has "recuerda las partes del informe" "$out" "informe: lo de arriba va entero, en un bloque de código. Después, en este orden: la suite entera"
has "y las del informe de un bug" "$out" "informe: si fue un bug, después de los canarios van **Invariante:**, **Hermanos:**, **Llamadores legítimos:** y **Compuertas:**"
is "en las dos últimas líneas" "$(printf '%s\n' "$out" | tail -2 | cut -c1-8 | tr '\n' ';')" "informe:;informe:;"
is "evidencia no cambia ningún archivo" "$(sum "$R")" "$antes"
codigo_por "$R"
run "$R" evidencia
hasnt "con un rojo abierto, el código de ese ciclo no es un aviso" "$out" "código distinto del último verde"

R="$TMP/ramas"; ciclo1 "$R"
git -C "$R" add -A; git -C "$R" commit -q -m "Resta"; git -C "$R" switch -q -c feat/por
test_por "$R"
run "$R" rojo CA-03 --espera "por esperaba 12" -- $T
has "cada rama numera sus ciclos" "$out" "rojo: ciclo 1, CA-03"
run "$R" evidencia
hasnt "y la evidencia no trae los de otra rama" "$out" "CA-02: resta"
git -C "$R" stash -q; git -C "$R" switch -q feat/restar
run "$R" evidencia
has "al volver, la rama anterior conserva los suyos" "$out" "| 1 | CA-02 |"

# Con la conversión de rutas de Git Bash apagada, git para Windows no entiende /c/...: las rutas
# que el script le pasa a git no pueden depender de esa conversión.
R="$TMP/sin-conversion"; new "$R"; test_resta "$R"
out=$(cd "$R" && MSYS_NO_PATHCONV=1 bash "$SCRIPT" rojo CA-02 --espera "resta esperaba 2" -- $T 2>&1); code=$?
exits "con MSYS_NO_PATHCONV=1 el rojo vale igual" 0
has "y ve qué tests cambiaron" "$out" "tests que cambiaron: tests/calc.test.sh"
hasnt "sin errores de git" "$out" "fatal:"

R="$TMP/sin-foto"; new "$R"; test_resta "$R"
cp "$R/.git/index" "$TMP/indice-sano"; printf 'basura' > "$R/.git/index"
out=$(cd "$R" && bash "$SCRIPT" rojo CA-02 --espera "resta esperaba 2" -- $T 2>&1); code=$?
exits "si no se puede leer el árbol de trabajo, sale con 1" 1
has "y lo dice" "$out" "No se pudo leer el estado del árbol de trabajo"
cp "$TMP/indice-sano" "$R/.git/index"
out=$(cd "$R" && bash "$SCRIPT" estado 2>&1)
has "y no registra nada" "$out" "ciclos: 0"

R="$TMP/con espacio"; ciclo1 "$R"
exits "anda en una carpeta con espacios" 0
is "y ninguno de los comandos deja archivos nuevos en el proyecto" "$(git -C "$R" status --short | sort | tr '\n' ';')" " M src/calc.sh; M tests/calc.test.sh;"

is "el script no tiene retornos de carro" "$(tr -cd '\r' < "$SCRIPT" 2>/dev/null | wc -c | tr -d ' ')" "0"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; fi
[ "$fails" -eq 0 ]
