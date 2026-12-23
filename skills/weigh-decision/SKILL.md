---
name: weigh-decision
description: Use when a decision is hard to reverse and has real alternatives, before committing to one: choosing a database, a framework, an architecture (event sourcing, CQRS, splitting into services) or a data model, replacing an earlier decision, or a change of approach the user is unsure about. Also when the user asks for a second opinion, for the case against a plan, or for a decision seen from different angles. Not for a choice that is cheap to undo, a factual question, or a code review.
---

# Sopesar una decisión

## Qué hace y qué no

Ante una decisión difícil de revertir, primero busca en la historia del proyecto lo que la contradice o lo que ya se probó, con cita. Después tres subagentes que no ven esta conversación opinan cada uno desde un ángulo: escéptico, pragmático y crítico. La síntesis muestra el desacuerdo en vez de promediarlo, y la persona decide.

No decide por la persona, no implementa nada y no registra una decisión antes de que la persona conteste. Es una sola ronda: las voces no se contestan entre sí.

## Cuándo no aplica

- La decisión es barata de deshacer, o tiene una sola opción real: se decide, se explica en una oración y se sigue. Tres subagentes para eso es gasto.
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

Escribir en el mensaje, antes de lanzar a nadie: la opción que se elegiría, hasta tres razones y su riesgo principal. Queda escrita para comparar después y no se edita.

Terminado cuando la posición está en un mensaje anterior al lanzamiento de las voces.

### 4. Tres voces

Lanzar tres subagentes `general-purpose` a la vez, sin pasarles esta conversación. A los tres, el mismo paquete:

- la ruta del repo (`git rev-parse --show-toplevel`);
- la pregunta, el problema, las opciones y el contexto mínimo del paso 1, tal como quedaron escritos;
- las filas del paso 2 que tocan alguna opción: cada una entera y textual, como la imprimió `historia.sh` con su `archivo:línea`. Sin resumirla y sin decir a qué opción contradice o apoya: eso lo juzga cada voz;
- su ángulo: a uno "escéptico", a otro "pragmático", a otro "crítico";
- la instrucción: "Leé `${CLAUDE_SKILL_DIR}/voz.md` y seguilo. No modifiques nada."

En el paquete no van la posición del paso 3, quién propuso cada opción ni cuál prefiere la persona. Las opciones van en orden alfabético.

Si una voz no elige una opción o no devuelve la forma pedida, se lanza una vez más con un subagente nuevo. Si vuelve a fallar, la síntesis dice que esa voz faltó.

Terminado cuando las tres devolvieron su respuesta, o se anotó cuál faltó.

### 5. Comprobar las citas

Antes de usar un hecho del repo que afirma una voz: `grep -nF '<línea citada>' <archivo>`. Si la cita no aparece, ese hecho pasa a "Sin comprobar". Lo que cada voz puso en su "Sin comprobar" se junta ahí también.

Terminado cuando cada hecho que va a aparecer en la síntesis tiene su cita confirmada o está en "Sin comprobar".

### 6. Síntesis

Mostrarle a la persona, en este orden:

```text
Decisión: <la pregunta>
Opciones: <los nombres>

Historia del proyecto:
  <archivo:línea> <la fila, en una línea>: <contradice | repite | apoya> <opción>
  (o "sin historia registrada")

Voces:
  Escéptico: <opción>. <su razón más fuerte>. Cambiaría si: <...>
  Pragmático: <opción>. <su razón más fuerte>. Cambiaría si: <...>
  Crítico: <opción>. <su razón más fuerte>. Cambiaría si: <...>

Acuerdo: <en qué coinciden las tres; "ninguno" si en nada>
Disenso más fuerte: <la mejor objeción contra la recomendación, de quién es, y qué la resolvería>
La premisa: <si una voz cuestionó el problema o trajo una opción que no estaba, cuál; si no, "nadie la cuestionó">
Mi posición antes: <opción>. Ahora: <igual | cambió a ...>, porque <...>
Sin comprobar: <cada cosa, y si un experimento la respondería>
Recomendación: <una opción>, <el motivo en una oración>
```

Reglas de la síntesis:

- El disenso más fuerte va siempre. Si las tres voces coinciden con la recomendación, va el riesgo más serio que alguna nombró.
- Ninguna voz se descarta sin decir por qué.
- Si dos voces van contra la posición del paso 3, es una señal: se cambia, o se nombra el hecho que esas voces no tenían.
- No se promedia: la recomendación es una opción, no una mezcla de las tres.
- Si lo que está sin comprobar definiría la decisión y un experimento lo respondería, la recomendación es hacer primero ese experimento, y se nombra la pregunta que tendría que contestar.

Terminado cuando la síntesis se mostró completa.

### 7. Decide la persona

Una sola pregunta: cuál opción, con la recomendada primero. Hasta que conteste, no se implementa ni se registra nada. Si no hay cómo preguntarle, la síntesis es el mensaje final y termina ahí.

Con su respuesta:

- Sumar una fila `DEC-xx` a `docs/decisiones.md`, como pide su encabezado: la decisión, el motivo y las alternativas descartadas (con el disenso más fuerte en una frase), "vigente" y quién.
- Si reemplaza a una decisión anterior, la fila nueva dice a cuál y por qué, y la vieja pasa a "superada por DEC-yy". No se edita nada más de la vieja.
- La fila se commitea sola (`git commit -- docs/decisiones.md`), según "Git" de `CLAUDE.md`. Si las reglas del proyecto no dejan commitear ahora, queda sin commitear y se dice.
- Si el proyecto no tiene `docs/decisiones.md`, no se crea: la decisión queda en el mensaje.

Si la persona no elige ninguna, o pide el experimento primero, no se registra nada.

Terminado cuando la decisión de la persona tiene su fila, o se dijo por qué no hay fila.

## Modos de falla

| Falla | Cómo se evita |
|---|---|
| Se vuelve a proponer lo que ya falló | `historia.sh` lista todo lo decidido, descartado y medido, y cada opción se cruza con esas filas |
| Las voces repiten lo que se venía pensando | No reciben la conversación, ni la posición propia, ni quién propuso qué, y las filas de la historia les llegan textuales y sin interpretar |
| La síntesis esconde el desacuerdo | El disenso más fuerte va siempre, y no se promedia |
| Se escucha a las voces y se recomienda lo de antes sin más | La posición propia queda escrita antes, y la síntesis dice si cambió y por qué |
| Una voz inventa un hecho del repo | Cada hecho va con cita, y `grep -F` la confirma antes de usarla |
| Tres subagentes para una decisión chica | El paso 1 corta si queda una sola opción, y el paso 2 si es barata de deshacer |
| La decisión se registra sola | Decide la persona; la fila `DEC-xx` se escribe con su respuesta |
