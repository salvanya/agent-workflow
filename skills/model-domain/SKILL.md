---
name: model-domain
description: Use when a request brings business rules that must hold across more than one piece of data ("never", "always", "only once"), words that different people in the business use with different meanings, or a new area of the business told in the words of the people who do the work, and it has to be understood before the specification is written. Also when the user asks to model the domain or the business, or for Domain-Driven Design (DDD), bounded contexts, a ubiquitous language or an event storming. Not for create-read-update-delete work with no rules of its own, a purely technical problem, a rule that fits in one acceptance criterion, or choosing CQRS, event sourcing or a split into services.
---

# Modelar el negocio

## Qué se busca

Que antes de escribir la especificación quede claro qué dijo el negocio: qué hechos pasan, qué palabras significan cosas distintas según quién las dice, en qué partes del negocio cada palabra significa una sola cosa (contextos) y qué reglas valen siempre, con los datos que abarca cada una. Un error acá se copia a cada criterio y a cada línea de código que venga después.

Es trabajo de escritorio sobre lo que alguien ya dijo o escribió. Lo que nadie dijo no aparece solo: por eso las preguntas, y por eso cada regla dice de dónde salió y quién la confirmó. Una regla sin origen no se escribe. Todo queda en `docs/modelo.md`.

Llega hasta las reglas y sus datos. No escribe pasos ni criterios de aceptación, código ni carpetas; no nombra agregados, repositorios ni eventos de código, y no decide event sourcing, CQRS ni partir en servicios.

## 1. Leer y ver si hace falta

`bash "${CLAUDE_SKILL_DIR}/modelo.sh"` (en Windows, en Git Bash) dice si hay modelo y qué tiene: contextos, el código de regla que sigue, las reglas sin confirmar y las preguntas abiertas. Además se leen el pedido, separando las palabras textuales de cada persona; el glosario y "Reglas que no se negocian" de `docs/especificacion.md`; `docs/decisiones.md`; y el código donde hoy viven las reglas que el pedido toca.

Con eso, tres preguntas, cada una con su evidencia:

| Pregunta | Evidencia |
|---|---|
| ¿Hay una regla que se escribe con "nunca" o "siempre" y abarca más de un dato? | La regla, y los datos |
| ¿Hay una palabra que dos personas usan para cosas distintas? | Las dos frases, textuales |
| ¿Quién del negocio puede contestar, aunque sea a través de quien pide? | Su nombre |

- **Las dos primeras dan "no"**, o la regla es una sola y entra en un criterio, o lo difícil es técnico: no aplica. Escribirle a la persona dos líneas ("No hace falta modelar esto:", lo que se buscó y no está, y con qué se sigue) y recién después seguir, en general con el Skill tool y `agent-workflow:write-spec`.
- Si la pregunta es si conviene event sourcing, CQRS o partir en servicios: llamá al Skill tool con `agent-workflow:weigh-decision`. Si `docs/modelo.md` ya cubre el pedido, se usa.
- **La tercera da "nadie"**: se sigue, pero solo se escribe lo que tiene origen en el pedido, en un documento o en el código; el resto va a "Preguntas abiertas".
- Una parte del pedido sin reglas propias (un listado, un padrón) queda como un contexto con "Reglas propias: no" y no se modela más.

## 2. El borrador

Se arma en el mensaje, sin tocar archivos, con las columnas de `docs/modelo.md` completas. Cada fila lleva su origen: quién lo dijo, o `archivo:línea`.

- **Hechos.** Lo que pasa, en pasado y en orden: "Presupuesto aprobado", no "Aprobar presupuesto". Después de cada uno, qué pasa si no sale como siempre (se rechaza, vence, nadie viene): el hecho que falta se agrega con `(inferido)`.
- **Términos.** Solo las palabras con más de un significado: si a lo que nombran dos personas no le pasan los mismos hechos ni le importan los mismos datos, son dos significados, una fila cada uno, con la frase de cada persona. Si los dos son de la misma persona, no es otro contexto: se pregunta cuál vale.
- **Contextos.** Se empieza con uno, y se parte solo donde un término tiene dos significados o donde personas distintas cuidan reglas distintas. De cada uno: de qué se ocupa, si tiene reglas propias y qué hecho recibe de otro. Se muestra además la alternativa con uno menos y qué palabra vuelve a significar dos cosas.
- **Reglas.** Las que trae el pedido, y las que ya existen (un criterio `CA-xx`, lo que hace el código) solo si el pedido agrega o cambia un dato de los que abarcan. Una oración con "nunca" o "siempre" por regla: lo que se puede romper por separado son dos reglas, y si una ya dice lo que dice otra, queda la más ancha. "Datos que abarca" nombra lo que hay que mirar y cambiar junto para que no se rompa; si son datos de dos contextos, se dice cuál la cuida. Una regla que ya está en "Reglas que no se negocian" no se copia: se nombra en "Origen" de las que dependen de ella.

"Confirmó" lleva un nombre solo si esa persona dijo o aceptó la regla como quedó escrita: su frase confirma lo que la frase dice y nada más. Lo que la redacción suma (un plazo, "por paciente", una excepción) va en otra regla con `(inferido)`, o deja `(inferido)` la regla entera, con lo que falta confirmar. Que esté en el código no la confirma: puede haber quedado así.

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

## 3. Preguntar lo que solo contesta el negocio

Estas preguntas no se contestan mirando el repo. Se hacen donde dice la tabla, salvo que el pedido ya las conteste:

| Pregunta | Se hace por |
|---|---|
| ¿Qué significa esta palabra para vos? ¿Con qué palabra distinguirías los dos significados? | cada fila de "Términos" |
| ¿Esta regla es verdadera, o es como quedó programada? | cada regla cuyo origen es el código o un documento |
| ¿Tiene que cumplirse al instante o puede tardar? ¿Cuánto? ¿De quién es el trabajo de que se cumpla? | cada regla que abarca datos de dos contextos o de dos personas |
| ¿Qué pasa cuando se rechaza, vence, llega tarde o nadie hace nada? | cada hecho que depende de alguien de afuera o de un plazo |
| ¿Hace falta saber cómo estaba esto en una fecha pasada? | cada contexto con reglas propias |

Un solo mensaje: la regla y la palabra que justifican modelar, en una línea; lo que choca con una regla que no se negocia o con una decisión vigente, como pregunta para quien pide; el borrador; las preguntas, agrupadas por la persona que las contesta, cada una con una sola cosa y qué cambia según la respuesta; y aparte, sin arreglarlas, las fallas del código que aparecieron al leer.

- La respuesta recomendada va solo cuando la pregunta es una decisión. Una pregunta por un hecho ("¿eso ya se cobró?") o por lo que alguien quiso decir va sin recomendación, con las lecturas posibles: un "sí" a una recomendación no confirma un hecho.
- La palabra que se propone para separar dos significados es una pregunta. Hasta que alguien del negocio la elija, el término queda con la palabra que usan.
- "No sé" va a "Preguntas abiertas", con el nombre de quien lo puede contestar. No se adivina. Dos respuestas que se contradicen quedan las dos `(inferido)`, con una pregunta para las dos personas.
- Dos rondas como mucho. Lo que se abra después, o con las respuestas si la persona ya pidió escribir, va a "Preguntas abiertas".
- El turno termina con este mensaje. Hasta las respuestas no se escribe ningún archivo; si no hay cómo preguntar, el mensaje final es este.

## 4. Escribir y comprobar

Si no hay modelo, `bash "${CLAUDE_SKILL_DIR}/modelo.sh" crear` deja `docs/modelo.md` con sus seis secciones; las filas van en su tabla y el texto que trae cada sección se deja.

- Los códigos siguen desde `siguiente regla`. No se reutiliza ni se renumera ninguno: otros documentos los citan.
- "Confirmó": quien contestó y la fecha de hoy; si la respuesta llegó por otra persona, los dos (`Inés, por Ana, 2026-12-20`); si no dice quién la dio, quien la pasó.
- "Historial": una fila con la fecha, qué cambió y quién, con el nombre que figura en los otros historiales del proyecto (si no hay, `git config user.name`).

Fuera de `docs/modelo.md` se toca solo:

- **El glosario** de `docs/especificacion.md`, si existe: las palabras nuevas que alguien del negocio usó, en su formato y sin inventarles sinónimos, y una definición que una respuesta dejó falsa. Una palabra con dos significados lleva una sola entrada con los dos: `**Orden**: en Recepción, lo que el cliente pidió; en Repuestos, el pedido de piezas a un proveedor (ver modelo.md).` Sin glosario, las palabras nuevas van a "Términos" con su único contexto.
- **Una regla que no se negocia o una decisión vigente** que una respuesta cambió: donde vive, con su fila de historial.
- **El índice** `docs/README.md`, si `crear` dijo que no nombra `modelo.md`: una fila con qué es y que se lee antes de escribir un criterio o código que toque una regla del negocio. Si el índice tiene una tabla de códigos, la fila de `R-xx`.

`bash "${CLAUDE_SKILL_DIR}/modelo.sh" comprobar` tiene que terminar con "0 problemas"; cada `aviso:` se corrige o se dice por qué queda. Si "Verificación" de `CLAUDE.md` tiene un comando para `docs/`, se corre también.

## 5. Mostrar y cerrar

El mensaje: los contextos, cuáles tienen reglas propias y los términos con más de un significado; las reglas con su código y su texto, y aparte las que siguen `(inferido)` y a quién hay que preguntarle cada una; las preguntas abiertas y qué frena cada una; lo que se tocó fuera de `docs/modelo.md`; y lo que sigue y no se hizo: los pasos y criterios, con `agent-workflow:write-spec`, uno por cada camino que cambia los datos de una regla. Los criterios que ya existen y una respuesta dejó contradichos se nombran con su código y no se corrigen acá.

Cierra con una sola pregunta: si queda así, qué se commitea con el sí y en qué rama. Con el sí, los archivos de `docs/` que se tocaron se commitean solos, según "Git" de `CLAUDE.md`; si la rama principal no admite commits directos, en una rama nueva `docs/<pedido>`, y se dice que la especificación y el código salen de esa mientras no esté integrada. Si la persona ya había pedido commitear, ese pedido vale como el sí: se commitea y el mensaje va igual, sin la pregunta.

Terminado cuando cada regla tiene quién la confirmó y cuándo o sigue `(inferido)` con su pregunta abierta, `comprobar` da 0 problemas, y los archivos están commiteados o se dijo por qué no. Escribir la especificación es otro trabajo.
