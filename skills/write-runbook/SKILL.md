---
name: write-runbook
description: Use when a process the team repeats has to be written down so that anyone, a person or an agent, can do it from the document alone: a release, a deploy, adding a module, rotating a key, onboarding a client. Also when the user asks for a runbook, a checklist or "write down how we do X", or when the same multi-step job was just done by hand for the second time and nothing describes it. Not for doing the process itself, a one-off task, automating it with a script, or documenting how the code works.
---

# Escribir un runbook

## Qué hace y qué no

Deja en `docs/runbooks/<nombre>.md` un proceso que se repite, escrito para que lo haga alguien que no estuvo: parte de la última vez que se hizo de verdad, le pregunta a la persona lo que no deja rastro, marca cada paso como fijo o como decisión, pone un control humano antes de lo que no se puede deshacer y lo prueba con un subagente que solo lee el documento.

No hace el proceso, no lo automatiza y no lo mejora: escribe lo que se hace. Un cambio al proceso se propone como pregunta.

## Cuándo no aplica

- Es un trabajo de una sola vez: no hay nada que repetir.
- El proceso no se hizo nunca: primero se hace una vez con la persona, y después se escribe.
- Es un solo comando: va a "Herramientas y comandos" de `CLAUDE.md`.
- La persona quiere que corra solo: eso es un script, con su test.
- Lo que hay que explicar es cómo funciona el código, no cómo se hace un trabajo.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash.

### 1. ¿Ya hay uno?

`bash "${CLAUDE_SKILL_DIR}/runbook.sh"`, solo, sin encadenarle nada. Lista los runbooks del proyecto con su estado y sus fechas.

- Si este proceso ya tiene runbook, se **actualiza**: se lee entero, y los pasos 2 y 3 buscan y preguntan solo lo que cambió o lo que falta. No se crea otro.
- Si no, elegir el nombre: lo que se hace, en minúsculas y con guiones (`sacar-version`, `alta-de-cliente`).

Terminado cuando se sabe si se escribe uno nuevo o se actualiza uno, y con qué nombre.

### 2. La última vez que se hizo de verdad

Antes de preguntar, buscar la última corrida real del proceso. Vale lo que pasó, no lo que debería pasar:

- en esta conversación, si se acaba de hacer: los comandos que se corrieron, en orden, también los que fallaron;
- en el repo: `git log` con sus fechas y etiquetas, los scripts (`package.json`, `Makefile`, la integración continua), el registro de cambios, documentos anteriores.

Anotar:

- los pasos en el orden en que pasaron, cada uno con su evidencia (un commit, un `archivo:línea`);
- en qué se diferencian la última corrida y la anterior: cada diferencia es una pregunta;
- los descuidos que se arreglaron después (un commit que corrige al anterior): van a "Dónde se traba", con su fecha.

Lo que la evidencia no muestra no se completa con lo que "se suele hacer": se pregunta en el paso 3.

Terminado cuando hay una lista de pasos de la última corrida, cada uno con su evidencia, y una lista de lo que la evidencia no muestra.

### 3. Lo que solo sabe la persona

Un solo mensaje: primero los pasos encontrados, con su evidencia; después las preguntas, todas juntas, cada una con su respuesta recomendada primero cuando la evidencia da para recomendar.

| Se pregunta | Qué |
|---|---|
| Lo que no deja rastro | Qué hace antes, después o en el medio que no queda en el repo: avisarle a alguien, esperar algo, lo que hace otra persona o se hace en otra máquina. Se pregunta siempre |
| La entrada | Qué dispara el proceso, y qué hace falta antes: permisos, herramientas, en qué estado tiene que estar el repo |
| Las decisiones | En cada paso que "depende": qué se elige por defecto, qué se mira para decidir y qué casos raros ya se vieron |
| Los controles humanos | Antes de qué pasos mira una persona, y qué mira. Recomendado: antes de cada paso que publica, borra o no se puede deshacer |
| La salida | Qué tiene que existir al final, y a quién se le avisa |

- Si la persona contesta "no sé", o no contesta un punto que no tenía respuesta recomendada, ese punto va a "Preguntas abiertas". No se adivina.
- Si la respuesta abre algo nuevo, va una ronda más; dos como mucho.
- Si no hay cómo preguntar, el mensaje final son los pasos encontrados y las preguntas, y no se escribe nada.

Terminado cuando cada paso tiene de dónde salió: una evidencia, una respuesta de la persona o una pregunta abierta.

### 4. Escribir

`bash "${CLAUDE_SKILL_DIR}/runbook.sh" nuevo <nombre>` crea el archivo con el esqueleto y dice si el índice nombra la carpeta. Al actualizar, se edita el que está.

- **Un paso, una acción.** El comando exacto va en un bloque de código, con las partes que cambian a la vista (`vX.Y.Z`).
- **Tipo**: `fijo` si se hace siempre igual; `decisión` si depende, y entonces lleva "Por defecto".
- **Comprobación**: qué se ve si salió bien. Un comando y lo que tiene que mostrar.
- **Si falla**: qué se hace, o a quién se le avisa.
- **Control humano**: antes de cada paso que publica, borra o no se puede deshacer. Dice qué mira la persona, en un minuto.
- Lo que hace otra persona o pasa afuera del repo también es un paso: quién, cómo se le avisa y cómo se sabe que terminó.
- Lo que no sale de la evidencia ni de una respuesta (un orden, un texto, un chequeo que piden las reglas del proyecto y ninguna corrida muestra) lleva `(inferido)`: al final de la oración, o en el campo entero (`- Si falla (inferido): ...`).
- Una credencial se nombra (dónde está y quién la da). Nunca se copia.
- Las líneas del esqueleto que un paso no usa se borran.
- "Dueño" es quien responde por el proceso: quien lo pidió, si no nombró a otra persona.
- "Última corrida real" lleva la fecha y quién, según la evidencia. El estado queda en `borrador`: pasa a `probado` cuando alguien hace el proceso entero solo con el documento.

Si `nuevo` dijo que `docs/README.md` no nombra `runbooks/`, sumar la fila de la carpeta a "Archivos de `docs/`": qué hay adentro, y que antes de hacer un proceso se sigue su runbook. Si ya la nombra, no se toca.

`bash "${CLAUDE_SKILL_DIR}/runbook.sh" comprobar <nombre>`. Cada `problema:` se corrige y se corre de nuevo. Cada `aviso:` se corrige, o se dice en el paso 6 por qué queda.

Terminado cuando `comprobar` termina con "0 problemas".

### 5. Prueba de huecos

Lanzar un subagente `general-purpose` con este pedido y nada más, sin contarle el proceso ni la conversación:

```text
Leé <ruta absoluta de ${CLAUDE_SKILL_DIR}/prueba.md> y seguilo. El runbook es <ruta absoluta del runbook>.
```

Con su reporte, en cada corrida:

1. Confirmar cada cita con un comando por cita, sin encadenar: `grep -nF -- '<la línea citada>' <runbook>`. Una pregunta que dice "falta" no tiene cita: se lee el paso. Comparar las líneas que dice haber leído con `wc -l <runbook>`: una de diferencia es el final del archivo; si leyó menos, la lectura se cortó y esa corrida se repite. Se descarta una pregunta si cita una línea que no existe, si repite algo que ya está en "Preguntas abiertas", si el documento ya la contesta en otra línea o si es sobre el entorno del subagente y no sobre el documento.
2. Clasificar cada pregunta:

   | La respuesta | Qué se hace |
   |---|---|
   | Es siempre la misma | Falta una línea: se busca en la evidencia o se le pregunta a la persona, y se agrega |
   | Depende del caso | Ese paso es una decisión: se marca y se le pone su "Por defecto" |
   | No la sabe nadie | Va a "Preguntas abiertas" |

3. Escribir en "Última prueba de huecos" la fecha y cuántas preguntas trajo cada corrida, contadas del reporte, también las descartadas (`2026-12-21, 3 corridas: 7, 5 y 6 preguntas`).
4. Si alguna pregunta cambió lo que hace un paso (un comando, el orden, una comprobación, un control), repetir con un subagente nuevo. Tres corridas como mucho: lo que se cambie después de la tercera queda sin probar, y se dice en el paso 6.
5. `comprobar` de nuevo.

Terminado cuando una corrida no trae preguntas que cambien un paso, o ya se hicieron tres.

### 6. Mostrar y cerrar

El mensaje, en este orden:

1. Los pasos: nombre, tipo y dónde hay un control humano.
2. Qué salió de la evidencia, qué de las respuestas de la persona y cada `(inferido)`, uno por uno.
3. Las preguntas abiertas.
4. La prueba de huecos: cuántas corridas, cuántas preguntas en cada una, cuántas se descartaron y qué se cambió después de la última, que quedó sin probar.
5. Una sola pregunta: si queda así. Dice qué se commitea con el sí, y en qué rama.

Con el sí, el runbook, y `docs/README.md` si se tocó, se commitean solos, sin otros cambios, según "Git" de `CLAUDE.md`. Si la rama principal no admite commits directos, van en una rama nueva `docs/<nombre>`, con el nombre del runbook tal cual (`docs/sacar-version`). Si las reglas del proyecto no dejan commitear ahora, quedan sin commitear y se dice.

Acá termina: hacer el proceso es otro trabajo.

Terminado cuando la persona vio qué quedó escrito y qué quedó abierto, y los archivos están commiteados o se dijo por qué no.

## Modos de falla

| Falla | Cómo se evita |
|---|---|
| Se escribe el proceso ideal y no el que se hace | El paso 2 parte de la última corrida real, con evidencia |
| Falta lo que la persona hace de memoria | El paso 3 pregunta siempre por lo que no deja rastro |
| Se "mejora" el proceso al escribirlo | Un cambio va como pregunta, no como paso |
| Quien lo sigue publica o borra sin que nadie mire | Control humano antes de lo que no se puede deshacer; `comprobar` avisa si falta |
| El documento solo lo entiende quien lo escribió | Lo prueba un subagente que no vio nada más |
| Las fallas se repiten cada vez | Cada descuido queda en "Dónde se traba", con qué se cambió |
| Una credencial queda copiada en el repo | Se nombra dónde está; `comprobar` avisa si ve una |
| Se da por probado lo que nadie siguió | Queda en `borrador` hasta una corrida completa solo con el documento |
