---
name: write-spec
description: Use when the specification has to be written or changed before building: a new project, a feature or a change of behaviour that `docs/especificacion.md` does not describe yet, a step that has no acceptance criteria, or a request to write, complete or update the spec, the requirements or the acceptance criteria. Not for a bug against behaviour that is already specified, a refactor that changes no behaviour, or deciding how to build it (design, architecture, plan).
---

# Escribir la especificación

## Qué hace y qué no

Convierte un pedido en pasos de `docs/especificacion.md` que se pueden construir y comprobar. Lee lo que el proyecto ya dice, pregunta solo lo que es decisión de la persona, parte el pedido en rebanadas que se pueden mostrar andando solas y escribe cada criterio de aceptación con lo que se vería si no se cumple. Lo que nadie respondió queda escrito como pregunta abierta.

No decide cómo se construye (arquitectura, librerías, plan de tareas), no escribe código ni tests, y no da por cierto lo que nadie contestó.

## Cuándo no aplica

- El comportamiento ya está en la especificación y el código no lo cumple: es un bug, se arregla.
- El cambio no altera nada que se vea desde afuera (un refactor): no hay criterio nuevo que escribir.
- El pedido ya tiene su paso con criterios: se construye.
- Falta una respuesta que hablar no da ("¿esto alcanza a ser rápido?"): llamá al Skill tool con `agent-workflow:run-spike`, y volvé con el resultado.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash.

### 1. Leer antes de preguntar

`bash "${CLAUDE_SKILL_DIR}/especificacion.sh"`, solo, sin encadenarle nada. Dice qué secciones están escritas, los pasos con sus códigos, la versión y el código `CA-xx` que sigue. Si dice `no hay docs/especificacion.md`, `bash "${CLAUDE_SKILL_DIR}/especificacion.sh" crear` deja el esqueleto, y se corre de nuevo.

Después leer, enteros:

- `docs/especificacion.md`;
- si existen, `docs/decisiones.md` y las tablas "Descartado" y "Resultados de experimentos" de `docs/estado.md`;
- el código y los tests que el pedido toca.

Lo encontrado abre el primer mensaje a la persona, antes de las preguntas, cada cosa con su `archivo:línea`:

- qué parte del pedido ya está escrita, qué parte es nueva y qué parte **contradice** lo escrito;
- qué regla de "Reglas que no se negocian" alcanza al pedido;
- qué decisión vigente o qué fila de "Descartado" lo limita;
- qué términos del glosario usa y cuáles faltan.

Si el pedido contradice una regla que no se negocia o una decisión vigente, o necesita algo que ya se descartó, eso va primero en el mensaje. Si cambiar esa decisión es difícil de revertir, llamá al Skill tool con `agent-workflow:weigh-decision`.

Terminado cuando de cada parte del pedido se puede decir si la especificación ya la cubre, la contradice o no la nombra.

### 2. Lo que falta saber

Listar lo que hace falta para escribir los pasos:

- **El problema**: qué resuelve y a quién. Es distinto de la solución que pidió la persona.
- **La señal**: qué se va a ver cuando esté resuelto, y qué se vería si no sirvió.
- **Los comportamientos**: cada caso en que el criterio cambia según la respuesta. Orden, límites, plazos, quién puede ver o hacer qué, y qué pasa cuando algo falla o nadie responde.
- **Lo que queda afuera**: dos o tres cosas que alguien podría dar por incluidas.

Cada punto se clasifica:

| Es | Qué se hace |
|---|---|
| Un hecho que está en el repo o en esta conversación | Se busca. No se pregunta |
| Una decisión de la persona | Se pregunta |
| Un detalle que decide un solo criterio | Se decide, y va a "Supuestos" con `(inferido)` y el código del criterio |

Es decisión de la persona, y no un detalle, lo que cambia más de un criterio, suma o quita un paso, o se apoya en una decisión vigente. Todo lo que se dio por cierto sin que la persona lo dijera lleva `(inferido)`.

Las preguntas van en rondas. En una ronda van juntas todas las que no dependen una de otra, cada una con su respuesta recomendada primero y el motivo en una línea. Lo que queda afuera se pregunta siempre, en la primera ronda. Con las respuestas se repasa la lista: las decisiones que abren van en la ronda siguiente.

- Si la persona contesta "no sé" o "lo tengo que consultar", ese punto va a "Preguntas abiertas". No se adivina ni se vuelve a preguntar.
- Después de tres rondas, lo que falte va a "Preguntas abiertas".
- Si no hay cómo preguntar, el mensaje final son las preguntas de la primera ronda, y no se escribe nada.

Terminado cuando cada comportamiento del pedido tiene una respuesta de la persona, un supuesto marcado o una pregunta abierta.

### 3. Partir en pasos

Cada paso es una **rebanada vertical**: cruza todas las capas, de la entrada (una pantalla, un pedido HTTP, un comando) al dato, y se puede mostrar andando sola. La prueba es la pregunta "¿qué se le puede mostrar a la persona cuando este paso esté hecho?". Si la respuesta es "todavía nada", es una capa y no un paso ("el modelo de datos", "la API", "la interfaz"): se corta de nuevo.

- El primer paso llega hasta el resultado que pidió la persona, en su caso más simple. Los siguientes lo ensanchan: otra variante, un límite, un caso que falla.
- Un paso que solo prepara al siguiente (anotarse en una lista sin que después pase nada) no muestra el resultado: se junta con el que lo usa.
- Un paso lleva de uno a cinco criterios. Si lleva más, son dos pasos.
- Lo que depende de una pregunta abierta no se escribe como paso: la pregunta dice qué frena.

Cada criterio:

- **Dado, Cuando, Entonces**: lo que ve quien usa el sistema, no cómo está hecho por dentro.
- **No debe**: en lo que toca seguridad, datos, dinero o una regla que no se negocia.
- **Cómo se verifica**: el test o el comando, y qué se vería si el criterio no se cumple. Si no se puede decir qué se vería, el criterio todavía no es observable.
- Cada paso lleva al menos un criterio de lo que pasa cuando sale mal: una entrada inválida, alguien sin permiso, un plazo vencido.
- Los códigos salen de `siguiente código`, en orden. No se reutiliza ni se renumera ninguno.

```markdown
### Paso 4: la oferta vence y pasa al siguiente

La oferta que nadie acepta en 30 minutos pasa al siguiente de la lista. Se muestra con dos pacientes anotados: vence la del primero y la ve el segundo.

| Código | Dado | Cuando | Entonces | No debe | Cómo se verifica |
|---|---|---|---|---|---|
| CA-08 | una oferta sin aceptar y otro paciente en la lista | pasan 30 minutos | el siguiente de la lista ve la oferta | seguir a nombre del primero | `node --test`; falla si el primero todavía puede aceptarla |
```

Antes de escribir, listar los supuestos, cada uno con los códigos de los criterios que decide. El que decide más de un criterio, o se apoya en una decisión vigente, no es un supuesto: se pregunta en una ronda más, con la respuesta recomendada primero.

Terminado cuando cada paso contesta qué se puede mostrar, cada criterio dice qué se vería si falla y ningún supuesto decide más de un criterio.

### 4. Escribir y comprobar

Editar `docs/especificacion.md`. El texto que trae cada sección del esqueleto se deja; lo nuevo va debajo.

| Sección | Qué se escribe |
|---|---|
| Objetivo | El problema y la señal, si es un proyecto nuevo o si cambian |
| Alcance | Lo que queda afuera, un renglón de lista por cosa, con el motivo |
| Glosario | Los términos nuevos, en su formato. Los criterios usan esos términos |
| Pasos | Los pasos nuevos después del último, con el número que sigue |
| Supuestos | Un renglón de lista por supuesto: qué se dio por cierto, el criterio que decide y qué cambia si es falso |
| Preguntas abiertas | Un renglón de lista por pregunta: qué frena y quién la puede contestar |
| Historial | Una fila con `siguiente versión`, la fecha, qué cambió y quién, como figura en las otras filas (si no hay, `git config user.name`) |

Además:

- Si `docs/estado.md` tiene la tabla "Pasos", una fila por paso nuevo, sin empezar.
- Si se agregó una sección, su fila en el índice de `docs/README.md`.

`bash "${CLAUDE_SKILL_DIR}/especificacion.sh" comprobar`. Cada `problema:` se corrige y se corre de nuevo. Cada `aviso:` se corrige, o se dice en el paso 5 por qué queda. Si "Verificación" de `CLAUDE.md` tiene un comando para `docs/`, se corre también.

Terminado cuando `comprobar` termina con "0 problemas".

### 5. Mostrar y cerrar

El mensaje, en este orden:

1. Los pasos escritos: nombre, códigos y qué se puede mostrar con cada uno.
2. Lo que quedó afuera.
3. Los supuestos, marcando cuáles son `(inferido)`.
4. Las preguntas abiertas y qué frena cada una.
5. Una sola pregunta: si queda así. Dice qué se commitea con el sí, y en qué rama.

Con el sí, los archivos de `docs/` que se tocaron se commitean solos, sin otros cambios, según "Git" de `CLAUDE.md`. Si la rama principal no admite commits directos, van en una rama nueva `docs/<pedido>`. Si las reglas del proyecto no dejan commitear ahora, quedan sin commitear y se dice. Si la persona pide cambios, se vuelve al paso 4.

Acá termina: construir el primer paso es otro trabajo.

Terminado cuando la persona vio qué se escribió y qué quedó abierto, y los archivos están commiteados o se dijo por qué no.

## Modos de falla

| Falla | Cómo se evita |
|---|---|
| Se pregunta lo que el repo ya contesta | El paso 1 lee antes; un hecho se busca, no se pregunta |
| Se vuelve a proponer lo que ya se descartó | El paso 1 lee las decisiones y los descartes, y avisa de la contradicción primero |
| Se adivina lo que nadie contestó | Va a "Preguntas abiertas", con lo que frena. Un supuesto que decide más de un criterio se pregunta |
| Una pregunta por mensaje, o preguntas sin fin | Rondas con las preguntas independientes juntas, tres como mucho |
| Pasos por capa, que no muestran nada hasta el final | La pregunta "¿qué se puede mostrar?" en cada paso |
| Criterios que no pueden fallar ("funciona bien") | "Cómo se verifica" dice qué se vería si no se cumple, y `comprobar` avisa de las palabras vagas |
| Un código reutilizado o renumerado | El código sale del script, y `comprobar` lo marca como problema |
| Se cambia la especificación y no queda rastro | `comprobar` pide la fila nueva del historial |
| Se empieza a construir | La skill termina con la especificación commiteada |
