# Cuando el repo ya tiene algo

Se lee en el paso 1 si `copiar.sh` informa algún destino como `existe`, si `git status --short` muestra algo o si la rama `chore/agent-workflow` ya existe. Cada caso dice qué va al paso 2 y qué se escribe en el paso 3. "Se muestra" y "se pregunta" significan lo mismo que en `datos.md`. Para comparar y para mostrar lo que se agrega, se leen de `${CLAUDE_SKILL_DIR}/template/` los archivos que hagan falta.

Regla común: en un archivo que ya existía solo se agregan líneas, sin reescribir el archivo entero. Así se conservan su indentación y sus finales de línea. Cambiar o quitar una línea existente va como pregunta al paso 2.

En `CLAUDE.md` y en `docs/`, el texto de la plantilla no se vuelve a tipear: se copia con un comando desde `${CLAUDE_SKILL_DIR}/template/` (por ejemplo, `sed -n '/^## Verificación$/,/^## /p'` y quitar el último título) y después se completan sus datos. Al terminar, `grep -vxFf .claude/agent-workflow/CLAUDE.md.base CLAUDE.md` lista las líneas de `CLAUDE.md` que no están en la plantilla: tienen que ser solo las del equipo y las que llevan datos.

Las reglas que ya tiene el `CLAUDE.md` del repo son del equipo: se conservan y se combinan como dice este archivo.

## Estado de git

| Caso | Paso 2 | Paso 3 |
|---|---|---|
| `git status --short` muestra un destino de la tabla "Qué se instala" | Se pregunta. Recomendada: que el usuario commitee o guarde esos cambios antes de seguir, porque `verificar.sh` compara con HEAD y no los vería | Seguir cuando `git status --short` ya no muestre ese destino |
| `git status --short` muestra otros archivos | Se muestra: quedan como están; el commit se hace por ruta y no los incluye | Nada |
| La rama `chore/agent-workflow` ya existe | Se pregunta. Recomendada: seguir en ella. La otra opción: otro nombre con el prefijo `chore/` | `git switch` a la rama elegida |

## Archivos de configuración

| Destino | Paso 2 | Paso 3 |
|---|---|---|
| `.gitignore`, `.gitattributes` | Se muestra qué líneas se agregan. Si ya tiene una regla distinta para el mismo patrón (`*.sh`, `*`): se muestran las dos y se pregunta cuál queda (abierta) | Agregar al final las líneas de la plantilla que falten |
| `.claude/settings.json` | Se muestra qué se agrega. Si ya tiene una entrada que corre el `session-start.sh`, el `guard-git.sh` o el `test-reminder.sh` de esta plantilla con otro comando: se muestran los dos y se pregunta si se reemplaza por el de la plantilla. Recomendada: sí. La entrada que corre un hook propio del equipo no entra acá: la resuelve la fila de los hooks | Conservar todas las claves. Sumar a `permissions.deny` las reglas que falten. Si un comando de esas reglas está en su `permissions.ask` o en su `permissions.allow`, se muestra: `deny` les gana. Sumar las dos entradas de `SessionStart` (la de inicio y la de después de compactar) y las dos de `PreToolUse` (la de `Bash` y la de `Edit|Write`), salvo las que ya estén con el mismo `command`. Sumar los `enabledPlugins` que falten. Con la indentación que el archivo ya usa. En una lista o un objeto que ya existe, lo nuevo se inserta antes de lo que había: así ninguna línea existente necesita una coma nueva |
| Otro hook del repo que reescribe archivos al editar (un `PostToolUse` con un formateador) | Se muestra: se conserva, y va a correr sobre los archivos instalados. Si cambia `.claude/agent-workflow/CLAUDE.md.base`, `verificar.sh` lo marca | Nada |
| `.claude/hooks/session-start.sh`, `guard-git.sh`, `test-reminder.sh` | Correr `diff` contra el de la plantilla. Iguales: nada. Distintos: se muestra el resumen de las diferencias y se pregunta. Si su primer comentario empieza con "SessionStart hook" o "PreToolUse hook" (viene de una versión anterior de esta plantilla), recomendada: reemplazarlo conservando su valor de `MAIN=`. Si es un hook propio del equipo, recomendada: renombrarlo a `<nombre>-equipo.sh`, porque `CLAUDE.md` y `verificar.sh` cuentan con el hook de la plantilla en esa ruta; la otra opción es terminar sin instalar | Reemplazar: copiar encima el de la plantilla con `cp` y poner su `MAIN=`. Renombrar: `git mv` al nombre nuevo, cambiar esa ruta en la entrada del equipo de `.claude/settings.json` (la entrada se conserva y la de la plantilla se suma), copiar el de la plantilla con `cp`, poner su `MAIN=` y sumar el archivo renombrado a las rutas del commit del paso 5. `verificar.sh` lista la ruta anterior de `settings.json` en "estas líneas estaban en HEAD": es el cambio que aprobó esta pregunta, y la pregunta lo avisa |

## `CLAUDE.md`

Paso 1: comparar sus títulos `## ` con los de la plantilla (`grep '^## '` en los dos).

| Caso | Paso 2 | Paso 3 |
|---|---|---|
| Sección de la plantilla que el archivo no tiene | Se muestra: se agrega completa, al final | Agregarla y completar sus datos con `datos.md`. Si faltan varias, van en el orden de la plantilla |
| Sección con el mismo título que una de la plantilla y otro contenido | Se pregunta, una pregunta por sección. Recomendada: sumar al final de esa sección las reglas de la plantilla, porque los hooks y las demás secciones apuntan a ellas ("ver `CLAUDE.md`, Git"). La otra opción: dejarla como está. La pregunta lista las reglas que quedarían afuera y avisa que los hooks y los permisos las aplican igual (`guard-git.sh` bloquea el commit en la rama principal aunque "Git" no lo diga) | Con la recomendada: agregar las reglas a continuación de las del equipo, en la misma lista, y completar sus datos. Con la otra: no se escribe nada en esa sección, y los datos de `datos.md` que iban ahí quedan sin escribir |
| Una regla del archivo contradice una de la plantilla (por ejemplo, el idioma de los commits) | Se pregunta, una pregunta por par, mostrando la regla del usuario y la parte de la regla de la plantilla que la contradice (abierta: es la convención del equipo) | Queda la elegida. Si es la de la plantilla, se quita la del usuario: es un cambio aprobado. Si es la del usuario, la regla de la plantilla se agrega sin la parte que se mostró en la pregunta: se quita exactamente ese texto, ni más ni menos |

Los datos de `datos.md` que van en una sección con el mismo título se muestran o se preguntan en la misma ronda, igual que las contradicciones de esa sección, y condicionados: "si se suman las reglas de la plantilla a "Git": ...". Se escriben solo si la respuesta fue sumarlas. Un dato que va en dos secciones se pregunta una vez, sin condición, y se escribe en las que se agreguen.

## `docs/`

| Destino | Paso 2 | Paso 3 |
|---|---|---|
| `docs/estado.md`, `docs/decisiones.md` | Nunca se reemplazan por los de la plantilla. Comparar sus tablas con las de la plantilla: los hooks y `check-docs.sh` buscan las tablas por su título y las columnas por su nombre (`## Pasos` con Paso, Estado, Rama, Quién, Actualizado; en decisiones, Código, Fecha, Decisión, Estado). Se muestra qué tablas o columnas faltan y se pregunta si se agregan. Recomendada: sí, conservando todas las filas | Agregar lo acordado. Las filas que queden sin código o sin fecha las lista `check-docs.sh`: se le muestran al usuario, no se completan con datos supuestos |
| `docs/especificacion.md` | Comparar sus secciones con las del esqueleto por lo que contienen, no por el nombre ("Requisitos" puede ser la de los pasos; "Contexto" puede cubrir "Objetivo"). En una sola pregunta, mostrar esa correspondencia y lo que falta, y preguntar si la correspondencia está bien y si se suma lo que falta. Recomendada: sí a las dos | Lo que falta se copia del esqueleto tal cual: el texto bajo el título, las secciones sin correspondiente con todo su texto y su tabla y, en la sección de los pasos, el texto y el bloque "Formato de cada paso", al principio de esa sección. Cada sección nueva va justo después de la que corresponde a su anterior en el esqueleto. Una sección propia del repo sin correspondiente queda donde está; si ocupa ese lugar, la nueva va antes de ella. No se toca lo ya escrito ni se suma una fila al historial |
| `docs/README.md` | Se muestran las tablas y filas de la plantilla que le faltan y se pregunta si se agregan. Recomendada: sí | Agregar lo acordado |
| Otros archivos o carpetas en `docs/` | Se muestra: una fila propuesta por cada uno para "Archivos de `docs/`", con una línea sacada de leerlo | Agregar las filas al final de la tabla: `` `archivo.md` `` o `` `carpeta/` `` y la línea |

En "Secciones de la especificación" de `docs/README.md` queda una fila por cada sección `## ` que tenga `docs/especificacion.md` al terminar, en su orden y con su nombre real. Una sección con el mismo nombre que en la plantilla conserva su descripción; para las otras se propone una línea a partir de lo que contienen, y esas líneas se muestran en el paso 2. En "Dónde se define cada código", `CA-xx` apunta a la sección de los pasos con su nombre real.
