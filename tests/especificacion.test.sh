#!/usr/bin/env bash
# Prueba de comportamiento de especificacion.sh, el script con el que write-spec mira qué tiene
# escrito docs/especificacion.md, qué código CA-xx sigue y si lo que quedó escrito tiene la forma.
# Uso (en Windows, desde Git Bash): bash tests/especificacion.test.sh

set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/skills/write-spec/especificacion.sh"
SKEL="$ROOT/skills/setup-repo/template/docs/especificacion.md"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0
S=docs/especificacion.md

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
line() { grep -n -- "$2" "$1/$S" | head -1 | cut -d: -f1; }   # line <repo> <patrón>: número de línea
sum() { (cd "$1" && find . -type f -not -path './.git/*' | sort | xargs cat | cksum); }
new() {  # new <repo>: un repo de git vacío, con un commit.
  mkdir -p "$1/docs" "$1/src"
  git -C "$1" init -q
  git -C "$1" config user.email prueba@example.com
  git -C "$1" config user.name Prueba
  git -C "$1" config core.autocrlf false
  echo "# Proyecto" > "$1/README.md"
  commit "$1" "Arranca"
}
commit() { git -C "$1" add -A && git -C "$1" commit -q -m "$2"; }
# sub <repo> <texto exacto de una línea> <reemplazo>: cambia esa línea de la especificación.
sub() {
  awk -v a="$2" -v b="$3" '$0 == a { print b; n++; next } { print } END { exit n == 1 ? 0 : 1 }' "$1/$S" > "$TMP/sub" \
    || { bad "la prueba no encontró una sola línea '$2'"; return; }
  cp "$TMP/sub" "$1/$S"
}
# before <repo> <texto exacto de una línea> <archivo>: mete el archivo antes de esa línea.
before() {
  awk -v a="$2" -v f="$3" '$0 == a { while ((getline l < f) > 0) print l; close(f) } { print }' "$1/$S" > "$TMP/sub"
  cp "$TMP/sub" "$1/$S"
}
row() { printf '%s\n' "$2" >> "$1/$S"; }   # row <repo> <fila>: suma una fila al historial (última tabla)

cat > "$TMP/pasos.md" <<'EOF'
### Paso 1: reservar un turno

Un paciente con sesión elige día y hora.

| Código | Dado | Cuando | Entonces | No debe | Cómo se verifica |
|---|---|---|---|---|---|
| CA-01 | un turno libre | un paciente lo reserva | queda reservado a su nombre | | `node --test` |
| CA-02 | un turno ya reservado | otro paciente lo pide | se rechaza con "ocupado" | | `node --test` |

### Paso 2: cancelar un turno

Un paciente cancela su propio turno hasta dos horas antes.

| Código | Dado | Cuando | Entonces | No debe | Cómo se verifica |
|---|---|---|---|---|---|
| CA-03 | un turno reservado por el paciente, a más de dos horas | el paciente lo cancela | queda cancelado | cancelar el turno de otro paciente | `node --test` |
| CA-04 | un turno a menos de dos horas | el paciente lo cancela | se rechaza con "fuera de plazo" | | `node --test` |

EOF
cat > "$TMP/paso3.md" <<'EOF'
### Paso 3: lista de espera

Quien no consigue turno se anota y recibe el primero que se libera.

| Código | Dado | Cuando | Entonces | No debe | Cómo se verifica |
|---|---|---|---|---|---|
| CA-05 | un día sin turnos libres | un paciente se anota | queda en la lista de ese día | | `node --test` |

EOF
turnos() {  # turnos <repo>: la plantilla con el objetivo, dos pasos, dos supuestos y una versión.
  new "$1"
  awk -v pasos="$TMP/pasos.md" '
    /^Qué problema resuelve el proyecto/ { print "Los consultorios dan turnos por teléfono y pierden pacientes."; next }
    /^## Supuestos/ { while ((getline l < pasos) > 0) print l; close(pasos) }
    { print }
    /^Lo que se dio por cierto/ { print ""; print "- Un consultorio tiene una sola agenda."; print "- Los pacientes ya tienen cuenta." }
    END { print "| 0.1 | 2026-12-01 | Pasos 1 y 2 | Ana |" }
  ' "$SKEL" > "$1/$S"
  commit "$1" "Escribe la especificación"
}

# --- El esqueleto de la skill es el de la plantilla ---
same() { [ "$(tr -d '\r' < "$1" | cksum)" = "$(tr -d '\r' < "$2" | cksum)" ]; }   # iguales, sin mirar los finales de línea
if same "$ROOT/skills/write-spec/esqueleto.md" "$SKEL"; then ok "el esqueleto de la skill es igual al de la plantilla"
else bad "skills/write-spec/esqueleto.md y la especificación de la plantilla no son iguales"; fi

# --- Uso ---
R="$TMP/uso"; turnos "$R"
run "$R" borrar
exits "un comando que no existe es un error de uso" 5
has "y dice cómo se usa" "$out" "Uso:"
run "$R" estado de-mas
exits "un argumento de más es un error de uso" 5

# --- Sin especificación ---
R="$TMP/vacio"; new "$R"
run "$R"
exits "sin especificación, estado sale con 2" 2
has "y lo dice" "$out" "no hay $S"
run "$R" comprobar
exits "sin especificación, comprobar sale con 2" 2

# --- crear ---
run "$R" crear
exits "crear sale con 0" 0
has "dice qué creó" "$out" "creado: $S"
if same "$R/$S" "$SKEL"; then ok "lo creado es el esqueleto"; else bad "lo creado no es el esqueleto"; fi
echo "una línea mía" >> "$R/$S"
antes=$(sum "$R")
run "$R" crear
exits "crear no pisa una especificación que existe: sale con 2" 2
is "y no la toca" "$(sum "$R")" "$antes"
R="$TMP/sin-docs"; mkdir -p "$R"; git -C "$R" init -q
run "$R" crear
exits "crear arma docs/ si no está" 0
[ -f "$R/$S" ] && ok "y deja el archivo" || bad "no quedó $R/$S"

# --- estado: la plantilla recién instalada ---
R="$TMP/plantilla"; new "$R"; cp "$SKEL" "$R/$S"; commit "$R" "Instala la plantilla"
run "$R"
exits "estado sale con 0" 0
has "nombra el archivo" "$out" "archivo: $S"
has "el objetivo está sin escribir, con su línea" "$out" "$S:$(line "$R" '^## Objetivo'): Objetivo: sin escribir"
for s in "Reglas que no se negocian" "Alcance" "Glosario" "Pasos" "Supuestos" "Preguntas abiertas" "Historial"; do
  has "sin escribir: $s" "$out" "$S:$(line "$R" "^## $s"): $s: sin escribir"
done
hasnt "nada figura como escrito" "$out" ": escrita"
has "no hay pasos" "$out" "pasos: 0"
has "no hay supuestos" "$out" "supuestos: 0"
has "no hay preguntas abiertas" "$out" "preguntas abiertas: 0"
has "no hay versión" "$out" "versión: ninguna"
has "la primera versión es 0.1" "$out" "siguiente versión: 0.1"
has "el ejemplo de la plantilla no gasta un código" "$out" "siguiente código: CA-01"

# --- estado: una especificación con contenido ---
R="$TMP/turnos"; turnos "$R"
run "$R"
has "el objetivo está escrito" "$out" "$S:$(line "$R" '^## Objetivo'): Objetivo: escrita"
has "las reglas siguen sin escribir" "$out" "$S:$(line "$R" '^## Reglas'): Reglas que no se negocian: sin escribir"
has "los pasos están escritos" "$out" "$S:$(line "$R" '^## Pasos'): Pasos: escrita"
has "los supuestos están escritos" "$out" "$S:$(line "$R" '^## Supuestos'): Supuestos: escrita"
has "el historial está escrito" "$out" "$S:$(line "$R" '^## Historial'): Historial: escrita"
has "cuenta los pasos" "$out" "pasos: 2"
has "el paso 1 con su línea y sus códigos" "$out" "$S:$(line "$R" '^### Paso 1: reservar'): Paso 1: reservar un turno (CA-01, CA-02)"
has "el paso 2 con su línea y sus códigos" "$out" "$S:$(line "$R" '^### Paso 2'): Paso 2: cancelar un turno (CA-03, CA-04)"
has "cuenta los supuestos" "$out" "supuestos: 2"
has "dice la versión" "$out" "versión: 0.1"
has "y la que sigue" "$out" "siguiente versión: 0.2"
has "el código que sigue" "$out" "siguiente código: CA-05"
antes=$out
(cd "$R/src" && bash "$SCRIPT") > "$TMP/desde-src" 2>&1
is "desde una subcarpeta da lo mismo" "$(cat "$TMP/desde-src")" "$antes"
sed 's/$/\r/' "$R/$S" > "$TMP/crlf" && cp "$TMP/crlf" "$R/$S"
run "$R"
is "con finales de línea de Windows da lo mismo" "$out" "$antes"
git -C "$R" checkout -q -- "$S"

# --- estado: preguntas abiertas, versiones y secciones que no son de la plantilla ---
R="$TMP/varios"; turnos "$R"
sub "$R" "## Historial" "## Riesgos"
printf '\nEl proveedor de correo puede fallar.\n\n## Historial\n\n| Versión | Fecha | Cambio | Quién |\n|---|---|---|---|\n| 1.9 | 2026-12-02 | Suma riesgos | Ana |\n' >> "$R/$S"
awk '/^Lo que nadie respondió/ { print; print ""; print "- ¿Cuánto tiempo tiene el paciente para aceptar? Frena CA-06. La responde Ana."; next } { print }' "$R/$S" > "$TMP/sub" && cp "$TMP/sub" "$R/$S"
run "$R"
has "una sección propia figura como propia" "$out" "$S:$(line "$R" '^## Riesgos'): Riesgos: propia"
has "cuenta las preguntas abiertas" "$out" "preguntas abiertas: 1"
has "las preguntas abiertas están escritas" "$out" "Preguntas abiertas: escrita"
has "después de 1.9 viene 1.10" "$out" "siguiente versión: 1.10"
sub "$R" "| 1.9 | 2026-12-02 | Suma riesgos | Ana |" "| v2 | 2026-12-02 | Suma riesgos | Ana |"
run "$R"
has "una versión con otra forma no se adivina" "$out" "siguiente versión: no se pudo calcular (la última es v2)"
R="$TMP/vieja"; turnos "$R"
awk '/^## Preguntas abiertas/ { skip = 1; next } /^## / { skip = 0 } !skip { print }' "$R/$S" > "$TMP/sub" && cp "$TMP/sub" "$R/$S"
run "$R"
has "dice qué sección de la plantilla falta" "$out" "falta: Preguntas abiertas"
has "y cuenta cero preguntas" "$out" "preguntas abiertas: 0"

# --- estado: un código que se usó alguna vez no vuelve a salir ---
R="$TMP/codigos"; turnos "$R"
before "$R" "## Supuestos" "$TMP/paso3.md"; commit "$R" "Suma el paso 3"
run "$R"
has "con CA-05 escrito sigue CA-06" "$out" "siguiente código: CA-06"
git -C "$R" revert --no-edit HEAD > /dev/null
run "$R"
has "un código borrado sigue gastado: lo ve en el historial de git" "$out" "siguiente código: CA-06"
mkdir -p "$R/tests"; echo "test('CA-09: no ofrece un turno vencido', () => {})" > "$R/tests/espera.test.js"; commit "$R" "Suma un test"
run "$R"
has "un código que nombra un test también está gastado" "$out" "siguiente código: CA-10"
before "$R" "## Supuestos" "$TMP/paso3.md"; sub "$R" "| CA-05 | un día sin turnos libres | un paciente se anota | queda en la lista de ese día | | \`node --test\` |" "| CA-11 | un día sin turnos libres | un paciente se anota | queda en la lista de ese día | | \`node --test\` |"
run "$R"
has "y uno escrito sin commitear también" "$out" "siguiente código: CA-12"
echo "test('CA-15: no se anota dos veces', () => {})" > "$R/tests/nuevo.test.js"
run "$R"
has "y el que nombra un test nuevo, que git todavía no sigue" "$out" "siguiente código: CA-16"
R="$TMP/sin-git"; mkdir -p "$R/docs"; cp "$TMP/turnos/$S" "$R/$S"
run "$R"
exits "afuera de git, estado sale con 0" 0
has "y calcula el código con lo que hay en el archivo" "$out" "siguiente código: CA-05"

# --- comprobar: una especificación en regla ---
R="$TMP/bien"; turnos "$R"
run "$R" comprobar
exits "comprobar sale con 0 si no hay problemas" 0
has "y cuenta lo que miró" "$out" "comprobado: 2 pasos, 4 criterios, 0 problemas, 0 avisos"
hasnt "sin líneas de problema" "$out" "problema:"
before "$R" "## Supuestos" "$TMP/paso3.md"; row "$R" "| 0.2 | 2026-12-20 | Suma el paso 3 | Ana |"
run "$R" comprobar
exits "un paso nuevo con su código y su fila de historial pasa" 0
has "y lo cuenta" "$out" "comprobado: 3 pasos, 5 criterios, 0 problemas, 0 avisos"
R="$TMP/plantilla"
run "$R" comprobar
exits "la plantilla sin escribir pasa" 0
has "con cero pasos" "$out" "comprobado: 0 pasos, 0 criterios, 0 problemas, 0 avisos"

# --- comprobar: problemas ---
R="$TMP/p-historial"; turnos "$R"
before "$R" "## Supuestos" "$TMP/paso3.md"
run "$R" comprobar
exits "cambiar la especificación sin una fila nueva en el historial es un problema" 1
has "lo dice en la línea del historial" "$out" "problema: $S:$(line "$R" '^## Historial'): la especificación cambió y el historial no tiene una fila nueva"
has "en singular" "$out" "comprobado: 3 pasos, 5 criterios, 1 problema, 0 avisos"

R="$TMP/p-reuso"; turnos "$R"
before "$R" "## Supuestos" "$TMP/paso3.md"; commit "$R" "Suma el paso 3"
git -C "$R" revert --no-edit HEAD > /dev/null
before "$R" "## Supuestos" "$TMP/paso3.md"; row "$R" "| 0.2 | 2026-12-20 | Vuelve el paso 3 | Ana |"
run "$R" comprobar
exits "volver a usar un código que ya existió es un problema" 1
has "dice cuál y por qué" "$out" "problema: $S:$(line "$R" '^| CA-05'): CA-05 es nuevo y el mayor ya usado es CA-05: le toca CA-06 o mayor"

problema() {  # problema <nombre> <línea a cambiar> <reemplazo> <texto esperado>
  R="$TMP/p-$fails-$RANDOM"; turnos "$R"
  sub "$R" "$2" "$3"; row "$R" "| 0.2 | 2026-12-20 | Cambio | Ana |"
  n=$(line "$R" "$5")
  run "$R" comprobar
  exits "$1: sale con 1" 1
  has "$1: lo dice con su línea" "$out" "problema: $S:$n: $4"
}
F2='| CA-02 | un turno ya reservado | otro paciente lo pide | se rechaza con "ocupado" | | `node --test` |'
problema "código repetido" "$F2" '| CA-01 | un turno ya reservado | otro paciente lo pide | se rechaza con "ocupado" | | `node --test` |' \
  "CA-01 está repetido (también en la línea " 'un turno ya reservado'
problema "código mal formado" "$F2" '| CA-2 | un turno ya reservado | otro paciente lo pide | se rechaza con "ocupado" | | `node --test` |' \
  '"CA-2" no es un código CA-NN' 'un turno ya reservado'
problema "fila con columnas de menos" "$F2" '| CA-02 | un turno ya reservado | otro paciente lo pide | se rechaza con "ocupado" | `node --test` |' \
  "la fila tiene 5 columnas y van 6" 'un turno ya reservado'
problema "sin Entonces" "$F2" '| CA-02 | un turno ya reservado | otro paciente lo pide | | | `node --test` |' \
  "CA-02 no dice Entonces" 'un turno ya reservado'
problema "sin Cómo se verifica" "$F2" '| CA-02 | un turno ya reservado | otro paciente lo pide | se rechaza con "ocupado" | | |' \
  "CA-02 no dice Cómo se verifica" 'un turno ya reservado'
problema "sin Dado" "$F2" '| CA-02 | | otro paciente lo pide | se rechaza con "ocupado" | | `node --test` |' \
  "CA-02 no dice Dado" 'otro paciente lo pide'
problema "número de paso repetido" "### Paso 2: cancelar un turno" "### Paso 1: cancelar un turno" \
  "Paso 1 está repetido" '^### Paso 1: cancelar'

R="$TMP/p-sin-tabla"; turnos "$R"
printf '### Paso 3: lista de espera\n\nSe anota y espera.\n\n' > "$TMP/p3"; before "$R" "## Supuestos" "$TMP/p3"; row "$R" "| 0.2 | 2026-12-20 | Paso 3 | Ana |"
run "$R" comprobar
exits "un paso sin criterios es un problema" 1
has "lo dice en la línea del paso" "$out" "problema: $S:$(line "$R" '^### Paso 3'): el paso no tiene criterios"

R="$TMP/p-barra"; turnos "$R"
sub "$R" "$F2" '| CA-02 | un turno ya reservado | otro paciente lo pide | se rechaza con "ocupado" | | `node --test \\| tail -1` |'   # awk -v se come una barra invertida
row "$R" "| 0.2 | 2026-12-20 | Cambio | Ana |"
run "$R" comprobar
exits "una barra escapada adentro de una celda no suma una columna" 0
is "y la prueba dejó la barra escapada en el archivo" "$(grep -c -F 'test \| tail' "$R/$S")" "1"

for t in "### Paso 3. lista de espera" "### Paso 3 - lista de espera" "### paso 3: lista de espera"; do
  R="$TMP/p-titulo"; rm -rf "$R"; turnos "$R"
  printf '%s\n\n| Código | Dado | Cuando | Entonces | No debe | Cómo se verifica |\n|---|---|---|---|---|---|\n| CA-09 | a | b | c 1 | | test |\n\n' "$t" > "$TMP/pt"
  before "$R" "## Supuestos" "$TMP/pt"; row "$R" "| 0.2 | 2026-12-20 | Paso 3 | Ana |"
  run "$R" comprobar
  exits "\"$t\" no es un título de paso: sale con 1" 1
  has "lo dice en su línea" "$out" "problema: $S:$(line "$R" "^$t"): el título del paso va como \"### Paso 3: nombre\""
  has "y no le suma sus criterios al paso anterior" "$out" "comprobado: 2 pasos, "
done
R="$TMP/p-suelto"; turnos "$R"
sub "$R" "### Paso 1: reservar un turno" "Reservar un turno"; row "$R" "| 0.2 | 2026-12-20 | Cambio | Ana |"
run "$R" comprobar
exits "un criterio fuera de un paso es un problema" 1
has "dice cuál" "$out" "CA-01 no está en ningún paso"

# --- comprobar: avisos ---
R="$TMP/avisos"; turnos "$R"
sub "$R" "$F2" '| CA-02 | un turno ya reservado y seguro | otro paciente lo pide | responde rápido | | `node --test` |'
row "$R" "| 0.2 | 2026-12-20 | Cambio | Ana |"
run "$R" comprobar
exits "una palabra vaga es un aviso y no un problema" 0
has "nombra la palabra y la línea" "$out" "aviso: $S:$(line "$R" 'responde rápido'): CA-02: \"rápido\" no dice cómo se mide"
hasnt "no mira Dado ni Cuando" "$out" '"seguro"'
has "en singular" "$out" "0 problemas, 1 aviso"
sub "$R" '| CA-02 | un turno ya reservado y seguro | otro paciente lo pide | responde rápido | | `node --test` |' '| CA-02 | un turno ya reservado | otro paciente lo pide | responde rápido, en menos de 200 ms | | `node --test` |'
run "$R" comprobar
has "con un número al lado, la palabra ya dice cómo se mide" "$out" "0 problemas, 0 avisos"

R="$TMP/a-quitado"; turnos "$R"
awk -v f="$F2" '$0 != f { print }' "$R/$S" > "$TMP/sub" && cp "$TMP/sub" "$R/$S"; row "$R" "| 0.2 | 2026-12-20 | Quita CA-02 | Ana |"
run "$R" comprobar
exits "quitar un criterio es un aviso" 0
has "dice cuál falta" "$out" "aviso: $S: CA-02 estaba en la versión commiteada y ya no está"

R="$TMP/vieja"; git -C "$R" checkout -q -- "$S"
awk '/^## Preguntas abiertas/ { skip = 1; next } /^## / { skip = 0 } !skip { print }' "$R/$S" > "$TMP/sub" && cp "$TMP/sub" "$R/$S"
row "$R" "| 0.2 | 2026-12-20 | Cambio | Ana |"
run "$R" comprobar
exits "una sección de la plantilla que falta es un aviso" 0
has "dice cuál" "$out" 'aviso: '"$S"': falta la sección "Preguntas abiertas"'

R="$TMP/c-sin-git"; mkdir -p "$R/docs"; cp "$TMP/bien/$S" "$R/$S"
run "$R" comprobar
exits "afuera de git, comprobar funciona" 0
has "y cuenta" "$out" "comprobado: 3 pasos, 5 criterios, 0 problemas, 0 avisos"

# --- comprobar: casos de borde ---
problema "sin Cuando" "$F2" '| CA-02 | un turno ya reservado | | se rechaza con "ocupado" | | `node --test` |' \
  "CA-02 no dice Cuando" 'un turno ya reservado'

R="$TMP/p-test"; turnos "$R"
mkdir -p "$R/tests"; echo "test('CA-09: no ofrece un turno vencido', () => {})" > "$R/tests/espera.test.js"; commit "$R" "Suma un test"
before "$R" "## Supuestos" "$TMP/paso3.md"; row "$R" "| 0.2 | 2026-12-20 | Suma el paso 3 | Ana |"
run "$R" comprobar
exits "un código nuevo menor que uno que ya nombra un test es un problema" 1
has "dice cuál le toca" "$out" "CA-05 es nuevo y el mayor ya usado es CA-09: le toca CA-10 o mayor"

R="$TMP/p-sin-git"; mkdir -p "$R/docs"; grep -v '^| 0\.' "$TMP/bien/$S" > "$R/$S"
run "$R" comprobar
exits "afuera de git, pasos sin ninguna fila de historial es un problema" 1
has "lo dice" "$out" "problema: $S:$(line "$R" '^## Historial'): la especificación tiene pasos y el historial no tiene ninguna fila"

R="$TMP/a-no-debe"; turnos "$R"
sub "$R" "$F2" '| CA-02 | un turno ya reservado | otro paciente lo pide | se rechaza con "ocupado" | dejar la agenda poco segura | `node --test` |'
row "$R" "| 0.2 | 2026-12-20 | Cambio | Ana |"
run "$R" comprobar
has "una palabra vaga en No debe también avisa" "$out" 'CA-02: "segura" no dice cómo se mide'

R="$TMP/c-crlf"; turnos "$R"
sed 's/$/\r/' "$R/$S" > "$TMP/crlf" && cp "$TMP/crlf" "$R/$S"
run "$R" comprobar
exits "los finales de línea de Windows no cuentan como un cambio" 0
has "y no hay problemas" "$out" "comprobado: 2 pasos, 4 criterios, 0 problemas, 0 avisos"

R="$TMP/a-quitado"; commit "$R" "Quita CA-02"
run "$R" comprobar
has "un código que solo nombra el historial no se reclama después" "$out" "0 problemas, 0 avisos"

# --- estado y comprobar no escriben nada; el script no tiene finales de línea de Windows ---
R="$TMP/bien"
antes=$(sum "$R")
run "$R"; run "$R" comprobar
is "no cambian ningún archivo" "$(sum "$R")" "$antes"
is "el script no tiene retornos de carro" "$(tr -cd '\r' < "$SCRIPT" 2>/dev/null | wc -c | tr -d ' ')" "0"

echo
if [ "$fails" -eq 0 ]; then echo "Todo bien."; else echo "$fails fallas."; fi
[ "$fails" -eq 0 ]
