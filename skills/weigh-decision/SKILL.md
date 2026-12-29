---
name: weigh-decision
description: Use when a decision is hard to reverse and has real alternatives, before committing to one: choosing a database, a framework, an architecture (event sourcing, CQRS, splitting into services) or a data model, replacing an earlier decision, or a change of approach the user is unsure about. Also when the user asks for a second opinion, for the case against a plan, or for a decision seen from different angles. Not for a choice that is cheap to undo, a factual question, or a code review.
---

# Sopesar una decisión

## Qué hace y qué no

Ante una decisión difícil de revertir, primero busca en la historia del proyecto lo que la contradice o lo que ya se probó, con cita. Después un subagente que no ve esta conversación arma el mejor caso en contra de la opción que se elegiría: quien la viene pensando deja de ver lo que la tira abajo. La síntesis muestra ese caso entero, dice si cambió la posición, y la persona decide.

No decide por la persona, no implementa nada y no registra una decisión antes de que la persona conteste. Es una sola ronda: no se le contesta al subagente ni se le pide que revise su respuesta.

## Cuándo no aplica

- La decisión es barata de deshacer, o tiene una sola opción real: se decide, se explica en una oración y se sigue.
- La pregunta es de hecho y no de criterio ("¿esto es lo bastante rápido?", "¿esta librería hace X?"): se responde leyendo, o con un experimento (llamá al Skill tool con `agent-workflow:run-spike`).
- La persona ya decidió y solo quiere que quede anotado: se suma la fila a `docs/decisiones.md`, como dice el paso 7.
- Es código ya escrito: eso es una revisión, no una decisión.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash.

### 1. La decisión

Escribir:

- **La pregunta**, en una oración que termine en una elección.
- **El problema** que se quiere resolver, con las palabras de la persona. Es distinto de la solución que propuso.
- **Las opciones**: de dos a cuatro, cada una con un nombre propio ("archivo JSON", no "opción A"). Entran la que propuso la persona, las alternativas reales y, si es una salida válida, no hacer nada.
- **El contexto mínimo**: los hechos que condicionan la elección, uno por línea. Un hecho que se puede buscar se busca ahora (una versión, qué hace hoy el código) y va con su `archivo:línea`; no se le pregunta a la persona. Lo que se supone va marcado `(inferido)`.

Si al escribirlo queda una sola opción real, vale "Cuándo no aplica" y se termina acá.

Terminado cuando hay una pregunta, un problema, de dos a cuatro opciones con nombre y los hechos con su fuente.

### 2. La historia del proyecto

`bash "${CLAUDE_SKILL_DIR}/historia.sh"`, solo, sin encadenarle ni filtrarle nada. Imprime todas las decisiones, los descartes y los experimentos del proyecto, cada fila con su `archivo:línea`. Se leen todas: por eso después se puede afirmar que algo no está.

Para cada opción, anotar las filas que:

- la **contradicen**: una decisión vigente dice otra cosa;
- la **repiten**: ya se probó y se descartó, o ya se midió;
- la **apoyan**.

Cada una con su `archivo:línea`, tal como la imprimió el script.

Una decisión "superada por" otra ya no rige: muestra cómo cambió el criterio, no cuenta como contradicción. Y contradecir una decisión vigente no prohíbe la opción: una decisión que cambia es una decisión nueva que reemplaza a la vieja, y necesita un motivo que la vieja no tenía. Se anota cuál sería.

Con `total: 0 filas`, el proyecto no tiene historia registrada: se dice y se sigue.

Acá se comprueba la vara. La decisión es difícil de revertir si alguna opción contradice una decisión vigente, o si deshacerla después obliga a migrar datos, a cambiar una interfaz que otros usan o a reescribir más de un módulo. Si nada de eso pasa, es barata de deshacer: vale "Cuándo no aplica" y se termina acá.

Terminado cuando cada opción tiene sus filas en contra y a favor, o "ninguna".

### 3. La posición propia, antes de escuchar

Escribir en el mensaje la opción que se elegiría, con sus razones y su riesgo principal. Queda escrita para comparar después y no se edita: así se ve si el caso en contra cambió algo.

Terminado cuando la posición está en un mensaje anterior al lanzamiento del subagente.

### 4. El caso en contra

Lanzar un subagente `general-purpose`, sin `model` porque su trabajo es juzgar, y sin pasarle esta conversación, con este paquete:

- la ruta del repo (`git rev-parse --show-toplevel`);
- la pregunta, el problema, las opciones y el contexto mínimo del paso 1, tal como quedaron escritos;
- las filas del paso 2 que tocan alguna opción: cada una entera y textual, como la imprimió `historia.sh` con su `archivo:línea`, sin decir a qué opción contradice o apoya;
- el nombre de la opción del paso 3, como "la opción a discutir", sin las razones ni quién la propuso;
- la instrucción: "Leé `${CLAUDE_SKILL_DIR}/en-contra.md` y seguilo. No modifiques nada."

Con las razones propias en el paquete, contestaría esas razones en vez de buscar las suyas.

Terminado cuando devolvió su respuesta, o se anotó que faltó.

### 5. Comprobar las citas

Antes de usar un hecho del repo que afirma el subagente: `grep -nF '<línea citada>' <archivo>`. Si la cita no aparece, ese hecho pasa a "Sin comprobar", junto con lo que él mismo puso ahí.

Terminado cuando cada hecho que va a aparecer en la síntesis tiene su cita confirmada o está en "Sin comprobar".

### 6. Síntesis

Mostrarle a la persona, en este orden:

```text
Decisión: <la pregunta>
Opciones: <los nombres>

Historia del proyecto:
  <archivo:línea> <la fila, en una línea>: <contradice | repite | apoya> <opción>
  (o "sin historia registrada")

El caso en contra de <la opción a discutir>:
  <sus objeciones, la más fuerte primero, y qué resolvería cada una>
  Elegiría: <opción>. Cambiaría si: <...>
La premisa: <si cuestionó el problema o trajo una opción que no estaba, cuál; si no, "no la cuestionó">
Mi posición antes: <opción>. Ahora: <igual | cambió a ...>, porque <...>
Sin comprobar: <cada cosa, y si un experimento la respondería>
Recomendación: <una opción>, <el motivo en una oración>
```

Reglas de la síntesis:

- La objeción más fuerte va siempre, aunque la recomendación no cambie, y se dice qué se responde a ella: un hecho que el subagente no tenía, o que se acepta ese riesgo.
- La recomendación es una opción, no una mezcla.
- Si lo que está sin comprobar definiría la decisión y un experimento lo respondería, la recomendación es hacer primero ese experimento, y se nombra la pregunta que tendría que contestar.

Terminado cuando la síntesis se mostró completa.

### 7. Decide la persona

Una sola pregunta: cuál opción, con la recomendada primero. Hasta que conteste, no se implementa ni se registra nada. Si no hay cómo preguntarle, la síntesis es el mensaje final y termina ahí.

Con su respuesta:

- Sumar una fila `DEC-xx` a `docs/decisiones.md`, como pide su encabezado: la decisión, el motivo y las alternativas descartadas (con la objeción más fuerte en una frase), "vigente" y quién.
- Si reemplaza a una decisión anterior, la fila nueva dice a cuál y por qué, y la vieja pasa a "superada por DEC-yy". No se edita nada más de la vieja.
- La fila se commitea sola (`git commit -- docs/decisiones.md`), según "Git" de `CLAUDE.md`. Si las reglas del proyecto no dejan commitear ahora, queda sin commitear y se dice.
- Si el proyecto no tiene `docs/decisiones.md`, no se crea: la decisión queda en el mensaje.

Si la persona no elige ninguna, o pide el experimento primero, no se registra nada.

Terminado cuando la decisión de la persona tiene su fila, o se dijo por qué no hay fila.
