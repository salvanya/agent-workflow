---
name: run-retro
description: Use when a piece of work is finished, or went wrong, and the user asks for a retrospective, a retro, a post-mortem of the session, lessons learned, what to change so the same thing does not happen again, or a review of the dated correction lines in `CLAUDE.md`. Not for reviewing the code of a branch, the final report of a task, handing unfinished work to another session, or fixing the bug itself.
---

# Retrospectiva de un trabajo

## Qué hace y qué no

Mira un trabajo que terminó, en la conversación y en lo que el repo registró, y propone cambios a lo que rodea al agente para que lo que costó no vuelva a costar: un chequeo que falla solo, una línea de `CLAUDE.md`, un documento. Cada propuesta lleva la evidencia que la justifica, a dónde va y el texto exacto. Se escribe solo lo que la persona aprueba, en un commit propio.

No arregla el producto: un bug o un pendiente que aparece al mirar se nombra aparte y no se toca. No escribe ninguna regla sin aprobación. No cuenta la sesión ni reparte culpas: dice qué pasó y qué lo habría evitado.

## Cuándo no aplica

- El trabajo está a medias y otra sesión lo va a retomar: llamá al Skill tool con `agent-workflow:write-handoff`.
- Se pide revisar el código de una rama: llamá al Skill tool con `agent-workflow:review-branch`.
- No hay conversación del trabajo ni commits que mirar: decirlo y terminar.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash. Antes del paso 5 no se crea ni se edita ningún archivo.

### 1. Juntar lo que quedó registrado

Tres comandos, cada uno solo, sin encadenarle ni filtrarle nada:

- `bash "${CLAUDE_SKILL_DIR}/retro.sh" rastro`: los commits del trabajo, lo que se rehízo, los archivos retocados, las revisiones rechazadas y los atajos y descartes que sumó. Mide la rama actual contra la principal; si el trabajo es otro tramo, `--base <rama>` o `--desde <commit>`.
- `bash "${CLAUDE_SKILL_DIR}/retro.sh" instrucciones`: lo que el proyecto tiene escrito para el agente: cuánto pesa, las líneas con fecha y su edad, las rutas que nombran y no existen, y lo que ya se descartó.
- `bash "${CLAUDE_SKILL_DIR}/retro.sh" chequeos`: lo que corre solo (CI, hooks), los comandos escritos que no existen y los chequeos que nada corre.

Si la persona pide mirar varios pull requests y no un trabajo, leer [pull-requests.md](pull-requests.md).

Si la sesión empezó después del trabajo, o se compactó, la conversación no lo cubre entero: anotar qué parte no se vio.

Terminado cuando se tienen las tres salidas y se sabe qué parte del trabajo cubre la conversación.

### 2. Buscar las señales

Recorrer la conversación entera y las tres salidas:

| Señal | Dónde se ve |
|---|---|
| La persona corrigió algo, pidió evitarlo o repitió un pedido | Sus mensajes, sobre todo "otra vez", "ya lo dije" |
| Algo se hizo dos veces | `rehecho:`, `retocado:`, `revisión rechazada:`; un cambio que se deshizo en la conversación |
| Una regla escrita no se cumplió | Lo hecho contra `CLAUDE.md` y `docs/` |
| Un comando o una ruta escritos no existen | `no existe:`; un comando que falló y hubo que buscar otro |
| Costó encontrar algo | Varias búsquedas para dar con un archivo; una dependencia que no estaba a la vista |
| Un chequeo no corre, o falta | `suelto:`, `sin guardrail:`; un error que un test o un lint habría frenado |
| Faltó un dato que solo tenía la persona | Una respuesta suya que cambió lo hecho |
| Una línea de más de 90 días | `vieja:` |

Cada señal se anota con su evidencia: las palabras de la persona copiadas textuales, el hash de un commit o un `archivo:línea`. Sin evidencia no es una señal. Lo que solo es impresión propia lleva `(inferido)`.

No son señales, y van aparte:

- Un bug o un pendiente del producto que se vio de paso: va a la lista "Del producto".
- Una preferencia de la persona sobre cómo le hablan o le muestran las cosas: va a la lista "De la persona".

Terminado cuando cada señal tiene su evidencia, o se dijo que no hubo ninguna.

### 3. Decidir a dónde va cada una

Antes de proponer, buscar con `grep` si la regla ya está escrita en `CLAUDE.md` o en `docs/`, y si está en una línea `descartado:`. Lo descartado no se vuelve a proponer, salvo con evidencia nueva, y entonces la propuesta lo dice.

El destino es la primera fila que se cumple:

| Qué es | A dónde va |
|---|---|
| Un comando o una ruta que no existen | Se corrige la línea, o se crea lo que falta si es lo que el equipo usa |
| Una regla que ya estaba escrita y no se cumplió | No se escribe otra. Si la regla está bien, un chequeo; si no hay chequeo posible, nada. Se reescribe solo si estaba mal o no se entendía, nunca para que admita lo que se hizo. El código que la incumple va a "Del producto" |
| Se puede comprobar con un comando (un formato, un nombre, un archivo en su lugar) | Un chequeo: un test, una regla del linter o un comando |
| Un chequeo suelto, o un repo sin guardrail | Se conecta: a "Verificación", a un hook o a la CI |
| Un error que solo se ve leyendo el cambio, y el repo tiene `REVIEW.md` | Una línea ahí: qué revisar cuando cambia esa parte |
| Es del producto: qué hace el sistema, qué significa una palabra | La especificación, o `docs/decisiones.md` si cumple su vara |
| Vale para una sola tarea o una sola área | El documento de esa tarea en `docs/`, con su fila en el índice |
| Un criterio que vale en cualquier tarea del proyecto | Una línea en la sección de `CLAUDE.md` que corresponda, con `(agregada aaaa-mm-dd)` |

Un chequeo va en una sola propuesta con sus dos partes: el comando, sumado a donde el proyecto dice qué tiene que pasar antes de dar un trabajo por terminado (si eso es una frase de "Verificación" y además hay un bloque de comandos, en los dos; si es un script, junto a los otros scripts del proyecto), y una línea que dice la regla donde el agente la lee antes de fallar. Un hook se propone solo si hay que frenar antes de que la acción ocurra. Si el estado actual no pasaría el chequeo (un commit viejo, un archivo que ya estaba), la propuesta lo muestra ya acotado a lo nuevo, con el commit de corte escrito en el comando.

`CLAUDE.md` se carga en cada sesión: entre dos destinos que sirven, el que no le suma texto. Si una línea ya dice casi lo mismo, se propone cambiar esa.

Una línea `vieja:` se propone borrar o reescribir solo con evidencia: nombra algo que no existe, un chequeo ya la cubre, o el trabajo mostró que estaba mal o que no se entendía. Sin evidencia se propone mantenerla y sumarle `revisada aaaa-mm-dd`; todas las que se mantienen van en una sola propuesta.

Gravedad de cada propuesta:

| Gravedad | Criterio |
|---|---|
| crítica | Se publicó, se borró o se perdió algo que hubo que deshacer fuera del repo local |
| alta | La persona corrigió lo mismo dos veces o más, o un trabajo se rehízo (un commit revertido, una revisión rechazada) |
| media | Pasó una vez y costó una corrección o una búsqueda larga |
| baja | No costó en este trabajo y va a costar: una ruta que no existe, una línea vieja, un chequeo suelto, una regla que no se cumplió sin consecuencias |

Terminado cuando cada señal tiene destino y gravedad, o se descartó con su razón.

### 4. Proponer y esperar

Un solo mensaje, con estas partes:

1. Qué trabajo se miró y con qué: la última línea de `rastro`, y qué parte de la conversación se vio.
2. Las propuestas, numeradas de la más grave a la menos grave, siete como mucho; las que no entran, una línea cada una. Cada propuesta tiene esta forma:

   ````markdown
   **1. Las migraciones llevan la fecha en el nombre** · alta · chequeo en `scripts/verificar.sh`
   - Evidencia: Rocío, "otra vez la migración sin fecha, es la tercera"; `a41c9e2` y `0be77d1` renombran migraciones.
   - Cambio:
     ```bash
     ls migraciones | grep -vE '^[0-9]{8}_' && { echo "migración sin fecha"; exit 1; }
     ```
   - Evita: que una migración sin fecha llegue a la revisión.
   ````

   "Cambio" es el texto exacto que se escribiría; si reemplaza una línea, la vieja y la nueva.
3. **Del producto.** Lo que se vio y no es de esta retrospectiva, una línea cada uno con su `archivo:línea`. No se arregla acá: se ofrece anotarlo en `docs/estado.md`.
4. **De la persona.** Sus preferencias: no van al repo, van a su memoria personal.
5. **No se propone.** Las señales descartadas, con la razón en una línea.
6. Una sola pregunta: qué números se aplican. Dice en qué rama se commitea.

El turno termina con esa pregunta. Si no hay cómo preguntar, ese mensaje es el final y no se escribe nada.

Terminado cuando la persona contestó.

### 5. Aplicar lo aprobado

- **Dónde.** En la rama del trabajo si todavía no se integró; si ya se revisó, el cambio deja sin efecto esa aprobación y se avisa. Si el trabajo ya está integrado y la rama principal no admite commits directos, en una rama nueva `chore/retro-<aaaa-mm-dd>`. La rama se elige antes de editar.
- **Qué.** Solo los números aprobados, con el texto que se mostró. Si la persona cambió un texto, se escribe el suyo. Si un cambio aprobado no se puede aplicar como se mostró, no se aplica una parte: se vuelve a la persona con lo que pasó.
- **Lo que está protegido.** Si `.claude/settings.json` niega editar el destino (los hooks, la configuración, `scripts/check.sh`), es a propósito: deciden si un trabajo pasa. No se busca otra forma de escribirlo: se le deja a la persona el texto exacto y dónde va, y cuenta como aplicado cuando ella lo dice.
- **Un chequeo se prueba, antes de `git add`.** Se corre sobre el estado actual. Después se planta el caso que lo originó, se ve que falla, se deshace y se vuelve a correr. Si el caso vive en el historial (un mensaje de commit), se planta con un commit vacío y se deshace con `git reset --soft HEAD~1`. Un chequeo que no se vio fallar no se commitea, y se dice.
- **Lo rechazado.** Una propuesta rechazada con un motivo va como fila a "Descartado" de `docs/estado.md`, si el proyecto tiene esa tabla: qué se propuso y por qué no. Si el motivo es "todavía no", la fila dice hasta cuándo. Sin motivo no se anota. Lo rechazado no se toca: tampoco se le suma `revisada`.
- **Del producto.** Se anota solo lo que la persona pidió anotar, como fila `A-xx` de "Atajos provisorios" de `docs/estado.md`; lo que no se comprobó lleva `(inferido)`.
- Correr otra vez `instrucciones` y `chequeos`, y los comandos de "Verificación" del proyecto. Si una salida de `retro.sh` contradice lo que se ve (da por inexistente algo que anda), vale lo que se ve y el informe lo dice: no se cambia un archivo para conformar al script.
- Recién entonces, commitear solo los archivos de la retrospectiva, en un solo commit, según "Git" de `CLAUDE.md`. Si las reglas del proyecto no dejan commitear ahora, quedan sin commitear y se dice.

Terminado cuando lo aprobado está escrito, cada chequeo nuevo se vio fallar y pasar, y el commit está hecho o se dijo por qué no.

### 6. Informar

Un mensaje corto:

- qué se escribió, en qué archivo y en qué commit y rama;
- cada chequeo nuevo, con su comando y la falla que se vio;
- cuántas palabras tenía `CLAUDE.md` antes y cuántas tiene ahora;
- las filas que se sumaron a `docs/estado.md` (lo rechazado, lo del producto), copiadas;
- lo que queda: lo "Del producto" que no se anotó y las propuestas que no entraron.

Terminado cuando la persona sabe qué cambió y qué quedó afuera.

## Modos de falla

| Falla | Cómo se evita |
|---|---|
| La retrospectiva termina arreglando bugs | Lo del producto va a su lista y no se toca |
| Una regla nueva por cada cosa que pasó una vez | Cada propuesta necesita evidencia, y la gravedad dice cuánto costó |
| `CLAUDE.md` crece y nadie lo lee | Lo que se puede comprobar va a un chequeo; el informe dice cuánto creció |
| Una segunda línea para una regla que ya estaba y no se cumplió | Se busca antes de proponer; va a un chequeo o se reescribe la que está |
| Se escribe algo que la persona no vio | "Cambio" es el texto exacto, y se aplican solo los números aprobados |
| Un chequeo nuevo que nunca falla | Se planta el caso y se ve la falla antes de darlo por bueno |
| Se vuelve a proponer lo que ya se rechazó | `instrucciones` lista lo descartado, y lo rechazado con motivo se anota |
| Una preferencia personal queda como regla del equipo | Va a "De la persona", no al repo |
