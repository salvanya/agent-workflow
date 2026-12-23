---
name: model-domain
description: Use when a request brings business rules that must hold across more than one piece of data ("never", "always", "only once"), words that different people in the business use with different meanings, or a new area of the business told in the words of the people who do the work, and it has to be understood before the specification is written. Also when the user asks to model the domain or the business, or for Domain-Driven Design (DDD), bounded contexts, a ubiquitous language or an event storming. Not for create-read-update-delete work with no rules of its own, a purely technical problem, a rule that fits in one acceptance criterion, or choosing CQRS, event sourcing or a split into services.
---

# Modelar el negocio

## Qué hace y qué no

Antes de la especificación, ordena lo que el negocio dijo: qué hechos pasan, qué palabras significan cosas distintas según quién las dice, en qué partes del negocio cada palabra significa una sola cosa (contextos) y qué reglas valen siempre, con los datos que abarca cada una. Pregunta lo que solo puede contestar alguien del negocio y deja todo en `docs/modelo.md`, con quién confirmó cada regla.

No escribe pasos ni criterios de aceptación, ni código, ni carpetas. No nombra agregados, repositorios ni eventos de código: llega hasta las reglas y sus datos. No decide event sourcing, CQRS ni partir en servicios. Y no inventa reglas: la que no tiene origen no se escribe.

Es trabajo de escritorio sobre lo que alguien ya dijo o escribió. Lo que nadie dijo no aparece: por eso las preguntas.

## Cuándo no aplica

Se comprueba en el paso 2, con citas. No aplica si:

- no hay ninguna regla con "nunca" o "siempre" que abarque más de un dato, ni una palabra que dos personas usen distinto: es alta, baja y modificación de datos. Llamá al Skill tool con `agent-workflow:write-spec`;
- la regla es una sola y entra en un criterio de aceptación: también `agent-workflow:write-spec`;
- lo difícil es técnico (volumen, velocidad, un formato) y se describe sin palabras del negocio;
- `docs/modelo.md` ya cubre el pedido: se usa;
- la pregunta es si conviene event sourcing, CQRS o partir en servicios: llamá al Skill tool con `agent-workflow:weigh-decision`.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash.

### 1. Leer lo que ya se dijo

`bash "${CLAUDE_SKILL_DIR}/modelo.sh"`, solo, sin encadenarle nada. Dice si hay modelo y qué tiene: contextos, el código de regla que sigue, las reglas sin confirmar y las preguntas abiertas.

Después leer, enteros:

- el pedido, separando qué dijo cada persona con sus palabras textuales;
- `docs/modelo.md` y `docs/especificacion.md`, si existen (el glosario y "Reglas que no se negocian");
- `docs/decisiones.md`, si existe;
- el código donde hoy viven las reglas que el pedido toca.

Terminado cuando de cada oración del pedido se puede decir quién la dijo y qué dato o regla toca.

### 2. La vara

Tres preguntas, cada una con su evidencia:

| Pregunta | Evidencia |
|---|---|
| ¿Hay una regla que se escribe con "nunca" o "siempre" y abarca más de un dato? | La regla, y los datos |
| ¿Hay una palabra que dos personas usan para cosas distintas? | Las dos frases, textuales |
| ¿Quién del negocio puede contestar, aunque sea a través de quien pide? | Su nombre |

- Las dos primeras dan "no": vale "Cuándo no aplica" y se termina acá. Antes de llamar a otra skill o a otra herramienta, escribile a la persona dos líneas: "No hace falta modelar esto:", lo que se buscó y no está (la regla, la palabra), y con qué se sigue.
- La tercera da "nadie": se sigue, pero solo se escribe lo que tiene origen en el pedido, en un documento o en el código; el resto va a "Preguntas abiertas".
- La vara vale por parte. Una parte del pedido sin reglas propias (un listado, un padrón) queda como un contexto con "Reglas propias: no" y no se modela más.

Terminado cuando cada "sí" tiene su cita y cada parte del pedido está de un lado o del otro.

### 3. El borrador

Se arma en el mensaje, sin tocar archivos: cuatro tablas con las columnas de `docs/modelo.md`, en este orden. Cada fila lleva su origen: quién lo dijo, o `archivo:línea`.

1. **Hechos.** Lo que pasa, en pasado y en orden: "Presupuesto aprobado", no "Aprobar presupuesto" ni "Presupuesto actualizado". Después de cada hecho, preguntarse qué pasa si no sale como siempre (se rechaza, vence, nadie viene): el hecho que falta se agrega con `(inferido)`.
2. **Términos.** Solo las palabras con más de un significado. Por cada sustantivo que usan dos personas, o una persona y el código: ¿le pasan los mismos hechos y le importan los mismos datos? Si no, son dos significados, una fila cada uno, con la frase de cada persona. Si los dos significados son de la misma persona, no es otro contexto: se pregunta cuál vale.
3. **Contextos.** Se empieza con uno. Se parte solo donde un término tiene dos significados o donde personas distintas cuidan reglas distintas. Queda la menor cantidad que deja a cada palabra con un solo significado. De cada uno: de qué se ocupa, si tiene reglas propias y qué hecho recibe de otro. Se muestra además la alternativa con un contexto menos y qué palabra vuelve a significar dos cosas.
4. **Reglas.** Las que trae el pedido, y las que ya existen (un criterio `CA-xx`, lo que hace el código) solo si el pedido agrega o cambia un dato de los que abarcan. Una oración con "nunca" o "siempre" por regla: lo que se puede romper por separado son dos reglas, y si una ya dice lo que dice otra, queda la más ancha. "Datos que abarca" nombra los datos que hay que mirar y cambiar juntos para que no se rompa. Si abarca datos de dos contextos, se dice cuál la cuida. Una regla que ya está en "Reglas que no se negocian" de la especificación no se copia: se nombra en "Origen" de las que dependen de ella.

"Confirmó" lleva un nombre solo si esa persona dijo o aceptó la regla como quedó escrita: su frase textual confirma lo que la frase dice y nada más. Lo que la redacción suma (un plazo, "por paciente", una excepción) va en otra regla con `(inferido)`, o deja `(inferido)` la regla entera, con lo que falta confirmar. Que esté en el código no la confirma.

```markdown
| Hecho | Qué pasó | Contexto | Origen |
|---|---|---|---|
| Orden de trabajo abierta | El cliente dejó el vehículo y dijo qué hay que hacerle | Recepción | Inés |
| Presupuesto rechazado | El cliente no aceptó el presupuesto | Recepción | (inferido) |

| Término | Contexto | Qué significa ahí | No confundir con | Origen |
|---|---|---|---|---|
| Orden | Recepción | Lo que el cliente pidió que se le haga al vehículo | la orden de compra | Inés: "abro la orden cuando el cliente deja las llaves" |
| Orden | Repuestos | El pedido de piezas a un proveedor | la orden de trabajo | Darío: "la orden llega a los tres días" |

| Código | Regla | Datos que abarca | Contexto | Origen | Confirmó |
|---|---|---|---|---|---|
| R-01 | Un vehículo nunca se entrega con su orden de trabajo sin cerrar | la orden de trabajo y la entrega | Recepción | Inés: "no sale nada con la orden abierta" | Inés, por Ana, 2026-12-20 |
| R-02 | Una orden de trabajo siempre se cierra el mismo día de la entrega | la orden de trabajo y la entrega | Recepción | `src/ordenes.js:41` | (inferido): falta saber si es una regla o quedó así |
```

Terminado cuando cada fila tiene origen y cada regla dice qué datos abarca.

### 4. Preguntar lo que solo contesta el negocio

Estas preguntas no se contestan mirando el repo. Cada una se hace donde dice la tabla, salvo que el pedido ya la conteste:

| Pregunta | Se hace por |
|---|---|
| ¿Qué significa esta palabra para vos? ¿Con qué palabra distinguirías los dos significados? | cada fila de "Términos" |
| ¿Esta regla es verdadera, o es como quedó programada? | cada regla cuyo origen es el código o un documento |
| ¿Tiene que cumplirse al instante o puede tardar? ¿Cuánto? | cada regla que abarca datos de dos contextos o de dos personas |
| ¿De quién es el trabajo de que se cumpla? | las mismas reglas |
| ¿Qué pasa cuando se rechaza, vence, llega tarde o nadie hace nada? | cada hecho que depende de alguien de afuera o de un plazo |
| ¿Hace falta saber cómo estaba esto en una fecha pasada? | cada contexto con reglas propias |

Un solo mensaje, en este orden:

1. La vara en una línea: la regla y la palabra que justifican modelar.
2. Lo que choca con una regla que no se negocia o con una decisión vigente, como pregunta para quien pide.
3. El borrador del paso 3.
4. Las preguntas, agrupadas por la persona que las contesta. Cada una pregunta una sola cosa y dice qué cambia en el borrador según la respuesta.
5. Las fallas del código que aparecieron al leer, en una lista aparte, sin arreglarlas.

La respuesta recomendada va primero solo cuando la pregunta es una decisión. Una pregunta por un hecho ("¿eso ya se cobró?") o por lo que alguien quiso decir va sin recomendación, con las lecturas posibles: un "sí" a una recomendación no confirma un hecho.

- Dos rondas como mucho. Si las respuestas abren preguntas nuevas, van en la segunda ronda antes de escribir; si la persona pidió escribir, antes o junto con las respuestas, van a "Preguntas abiertas".
- Dos respuestas que se contradicen no se escriben como dos reglas confirmadas: las dos quedan `(inferido)`, con una pregunta abierta para las dos personas.
- "No sé" o "lo tengo que consultar" va a "Preguntas abiertas", con el nombre de quien lo puede contestar. No se adivina.
- La palabra propuesta para un significado es una pregunta. Hasta que alguien del negocio la elija, el término queda con la palabra que usan, una fila por contexto, y la propuesta va a "Preguntas abiertas".
- Si no hay cómo preguntar, el mensaje final es este, y no se escribe ningún archivo.

Terminado cuando cada regla tiene quién la confirmó y cuándo, o sigue `(inferido)` con su pregunta abierta.

### 5. Escribir y comprobar

Si no hay modelo, `bash "${CLAUDE_SKILL_DIR}/modelo.sh" crear` deja `docs/modelo.md` con sus seis secciones. El texto que trae cada sección se deja; las filas van en su tabla.

- Los códigos de las reglas siguen desde `siguiente regla`. No se reutiliza ni se renumera ninguno.
- "Confirmó": el nombre de quien contestó y la fecha de hoy; si la respuesta llegó por otra persona, los dos: `Inés, por Ana, 2026-12-20`; si no dice quién la dio, el de quien la pasó. Una regla que se reescribió con las respuestas se confirma solo en lo que las respuestas dicen: un "sí" confirma lo que la pregunta decía, no lo que se le sumó al escribirla.
- "Preguntas abiertas": las del modelo quedan en el modelo; no se copian a la especificación.
- "Historial": una fila con la fecha, qué cambió y quién, con el nombre que figura en los otros historiales del proyecto (si no hay, `git config user.name`).

Fuera de `docs/modelo.md` se toca solo esto:

- **El glosario** de `docs/especificacion.md`, si existe: las palabras nuevas que alguien del negocio usó y tienen un solo significado, en su formato y sin inventarles sinónimos a evitar, y cada término de "Términos". Una definición que ya estaba y una respuesta dejó falsa se corrige. Una palabra con dos significados lleva una sola entrada con los dos: `**Orden**: en Recepción, lo que el cliente pidió; en Repuestos, el pedido de piezas a un proveedor (ver modelo.md).` Una palabra propuesta entra recién cuando el negocio la eligió. Si el proyecto no tiene glosario, las palabras nuevas van a "Términos" con su único contexto.
- **Una regla que no se negocia o una decisión vigente** que una respuesta cambió: se cambia donde vive, con su fila de historial, y se nombra en el paso 6.
- **El índice** `docs/README.md`, si existe y `crear` dijo que no nombra `modelo.md`: una fila con qué es y que se lee antes de escribir un criterio o código que toque una regla del negocio. Si el índice tiene una tabla de códigos, la fila de `R-xx`.

`bash "${CLAUDE_SKILL_DIR}/modelo.sh" comprobar`. Cada `problema:` se corrige y se corre de nuevo. Cada `aviso:` se corrige, o se dice en el paso 6 por qué queda. Si "Verificación" de `CLAUDE.md` tiene un comando para `docs/`, se corre también.

Terminado cuando `comprobar` termina con "0 problemas".

### 6. Mostrar y cerrar

El mensaje, en este orden:

1. Los contextos, cuáles tienen reglas propias, y los términos que quedaron con más de un significado.
2. Las reglas, con su código; aparte, las que siguen `(inferido)` y a quién hay que preguntarle cada una.
3. Las preguntas abiertas y qué frena cada una.
4. Lo que se tocó fuera de `docs/modelo.md`.
5. Lo que sigue y no se hizo: los pasos y criterios, con `agent-workflow:write-spec`. Cada regla necesita un criterio por cada camino que cambia sus datos. Acá van también, con su código, los criterios que ya existen y una respuesta dejó contradichos: no se corrigen en este trabajo.
6. Una sola pregunta: si queda así. Dice qué se commitea con el sí, y en qué rama.

Con el sí, los archivos de `docs/` que se tocaron se commitean solos, según "Git" de `CLAUDE.md`. Si la rama principal no admite commits directos, van en una rama nueva `docs/<pedido>`. Si la persona ya había pedido commitear, ese pedido vale como el sí: se commitea y el mensaje va igual, sin la pregunta. Si la persona pide cambios, se vuelve al paso 5.

Acá termina: escribir la especificación es otro trabajo.

Terminado cuando la persona vio qué quedó confirmado y qué no, y los archivos están commiteados o se dijo por qué no.

## Modos de falla

| Falla | Cómo se evita |
|---|---|
| Se modela un alta, baja y modificación | La vara del paso 2, por parte, con citas |
| Una regla inventada que parece del negocio | Cada regla lleva origen; sin origen no se escribe, y sin confirmar queda `(inferido)` |
| Una regla queda "confirmada" con palabras que nadie dijo | La frase confirma lo que dice; lo que suma la redacción va `(inferido)` |
| Una palabra con dos significados termina en un solo dato | El paso 3 compara qué le pasa y qué le importa a cada persona que la usa |
| Contextos de más, prolijos y sin uso | Se empieza con uno y se parte solo por un término o una regla; se muestra la alternativa con uno menos |
| Hechos con nombre de formulario ("Pedido actualizado") | Se escriben en pasado con lo que pasó para el negocio; `comprobar` avisa |
| Se da por buena una regla porque está en el código | La segunda pregunta del paso 4 |
| Un "sí" a una recomendación pasa por un hecho | Las preguntas por un hecho van sin recomendación |
| Se diseñan agregados, carpetas o servicios | La skill termina en las reglas y sus datos |
| Se empieza a especificar o a construir | La skill termina con el modelo commiteado |
