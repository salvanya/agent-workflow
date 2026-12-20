---
name: run-spike
description: Use when a design question cannot be settled by discussing it or by reading the code or the docs, and a small throwaway experiment would answer it: whether an approach works, whether something is fast enough, which of two options is better, how a library behaves. Also when the user asks for a spike, a prototype, a proof of concept, or to try something and see. Not for building the feature itself, fixing a bug, or a question that reading or one command already answers.
---

# Hacer un spike

## Qué hace y qué no

Un spike es código descartable que responde una pregunta. Esta skill lo arma en una carpeta aparte con su rama `exp/<nombre>`, escribe la pregunta y el criterio antes que el código, mide, y deja el resultado anotado en `docs/estado.md` para que ninguna sesión repita el experimento.

No toca la rama de trabajo ni lo que tiene sin commitear. No implementa la funcionalidad: lo que el spike valida se vuelve a escribir en la rama de trabajo, con sus tests, como cualquier otro cambio. La rama `exp/` nunca se integra, y no se publica ni se borra sin que la persona lo pida.

## Cuándo no aplica

- La pregunta se responde leyendo el código o la documentación, o con un comando que no necesita escribir nada: se responde así.
- Es un bug: se depura.
- Lo que se quiere es el código y no la respuesta: si la idea es quedarse con lo que se escriba, es la funcionalidad y va por el camino normal.
- Responderla necesita datos reales, credenciales o un efecto fuera del repo (una API paga, una base de producción): se frena y se pregunta.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash. `spike.sh` se corre siempre solo, sin encadenarle ni filtrarle nada, y desde la carpeta del proyecto.

### 1. La pregunta y el criterio

Antes de crear nada, definir:

- **La pregunta**, en una oración que se conteste con sí, no o un número. "¿`reservar` tarda menos de 50 ms con 50.000 turnos cargados?" sirve. "Ver cómo rinde `reservar`" no.
- **El criterio**: qué resultado diría que sí y cuál que no, con su número y cómo se mide. Si la persona no dio el número, se propone uno con su motivo y se marca `(inferido)`; no se le pregunta por eso.
- **El nombre**: dos o tres palabras en minúsculas, con guiones (`indice-por-fecha`).

Una pregunta por spike. Si aparece otra en el camino, se anota en "Respuesta" y es otro spike.

Terminado cuando hay una pregunta, un criterio con número y un nombre.

### 2. Abrir el spike

`bash "${CLAUDE_SKILL_DIR}/spike.sh" empezar <nombre>`. Anotar `carpeta`, `desde`, `no viaja` y `otras`.

- Termina con 2: ya hay un spike con ese nombre. `git show exp/<nombre>:SPIKE.md` muestra qué preguntó: si es la misma pregunta y está respondida, se usa esa respuesta y se termina acá; si es otra, se elige otro nombre.
- `otras` nombra los spikes que ya existen: si alguno suena a la misma pregunta, leer su `SPIKE.md` de la misma forma antes de repetirlo.
- `no viaja` lista lo que está sin commitear en la rama de trabajo. El spike sale del último commit y no lo tiene. Si la pregunta depende de eso, se copia a mano en la carpeta del spike lo que haga falta.

Todo lo que sigue se escribe adentro de `carpeta`. Nada del spike va en la carpeta del proyecto ni en una carpeta temporal.

Escribir `<carpeta>/SPIKE.md` con esta forma, con "Pregunta" y "Criterio" llenos y las otras tres secciones con "pendiente":

```markdown
# Spike: <la pregunta>

Abierto el <fecha> desde `<desde>`.

## Pregunta
## Criterio
## Cómo se corre
## Resultado
## Respuesta
```

Guardarlo solo, antes de escribir código: `bash "${CLAUDE_SKILL_DIR}/spike.sh" guardar <nombre> "<mensaje>"`, con un mensaje según "Git" de `CLAUDE.md` (por ejemplo `chore: Abre el spike <nombre>`). Los commits del spike se hacen siempre con `guardar`, no con `git commit`. El criterio commiteado antes que el código es lo que impide acomodarlo después al resultado.

Terminado cuando `guardar` contestó `archivos: 1`.

### 3. Escribir lo mínimo y medir

El código de un spike:

- Es lo mínimo que responde la pregunta. Sin tests, sin abstracciones, sin manejo de errores más allá de lo necesario para que corra, y con el estado en memoria, salvo que guardar datos sea la pregunta.
- Se corre con un solo comando. Ese comando va en "Cómo se corre" tal como se corrió.
- Usa el código real del proyecto cuando la pregunta es sobre él: la carpeta del spike tiene una copia entera del repo, así que se importa de ahí (`./src/...`). Una versión simplificada responde otra pregunta.
- Si compara opciones, las mide en la misma corrida y con los mismos datos.
- Una dependencia nueva se instala solo adentro de `carpeta`.

Correr el comando y copiar su salida textual en "Resultado". Si lo que se mide varía entre corridas, como un tiempo, se corre tres veces y van las tres salidas.

Llenar "Respuesta": sí, no o el número, contra el criterio tal como quedó escrito. El criterio ya no se edita: si resultó mal elegido o el resultado quedó cerca del límite, se dice en "Respuesta". Ahí va también lo que el spike no probó (otros tamaños, pedidos simultáneos, otra máquina).

Si la medición no contesta la pregunta, o contestarla pide más que un par de archivos chicos, frenar y contarle a la persona qué se vio: un spike que crece ya es la funcionalidad.

Guardar con `guardar`.

Terminado cuando `SPIKE.md` tiene las cinco secciones llenas, con la salida textual, y `guardar` contestó `commit: nada para guardar` o el commit con esos archivos.

### 4. Cerrar

`bash "${CLAUDE_SKILL_DIR}/spike.sh" cerrar <nombre>`. Anotar `puntero` y `criterio antes del código`.

| Termina con | Qué hacer |
|---|---|
| 0 | La carpeta se borró. La rama `exp/<nombre>` queda como la fuente del resultado |
| 3 | Falta `SPIKE.md` en la rama: volver al paso 3 |
| 4 | Quedó algo sin guardar: `guardar` y de nuevo |
| 6 | Se corrió desde adentro de la carpeta del spike: `cd` a la carpeta del proyecto y de nuevo |
| 7 | La carpeta no se pudo borrar: decírselo a la persona; la rama quedó bien |

Terminado cuando terminó con 0, o se avisó del 7.

### 5. Anotar el resultado

En la carpeta del proyecto, en la rama donde se estaba:

| Qué | Dónde |
|---|---|
| El resultado, siempre | Una fila en "Resultados de experimentos" de `docs/estado.md`: la pregunta con el `puntero`, la fecha, el número medido con la respuesta, y quién |
| Una opción que el spike probó y no cumplió el criterio | Una fila en "Descartado" de `docs/estado.md`, que nombra el `puntero`. Una opción que anda pero no hizo falta no se descarta: va en el resultado |
| Una decisión que el resultado deja con una sola opción y que cumple la vara de `docs/decisiones.md` (está en su encabezado: leerlo) | Una fila `DEC-xx` |

Si el resultado deja más de una opción, no se registra ninguna decisión: se le presentan a la persona en el paso 6.

Las filas se commitean solas, sin lo que estaba a medias (`git commit -- docs/estado.md docs/decisiones.md`, nombrando solo los archivos que cambiaron), según "Git" de `CLAUDE.md`. Si las reglas del proyecto no dejan commitear ahora (se está en la rama principal, o se commitea solo cuando la persona lo pide), quedan sin commitear y se dice. Si el proyecto no tiene esos archivos, no se crean: el resultado va entero en el mensaje del paso 6.

Terminado cuando el resultado tiene su fila, o se dijo por qué no.

### 6. Avisar

Un mensaje corto a la persona:

- la respuesta, con el número medido y el criterio;
- lo que el spike no probó;
- dónde quedó: el `puntero`, que la rama es local y no se publicó, y las filas que se sumaron a `docs/`;
- si `criterio antes del código` dio `no` o `no se sabe`, decirlo;
- el próximo paso en la rama de trabajo, que no se hizo. El código del spike no se copia ni se mergea: se vuelve a escribir con sus tests.

Terminado cuando la persona tiene la respuesta y sabe que la rama de trabajo no cambió, salvo por las filas de `docs/`.

## Modos de falla

| Falla | Cómo se evita |
|---|---|
| El spike termina siendo la funcionalidad | Vive en `exp/`, que nunca se integra; lo que valida se reescribe con tests |
| El criterio se acomoda al resultado | Pregunta y criterio se guardan solos antes del código, y `cerrar` dice si fue así |
| El código de prueba se mezcla con el trabajo a medias | Carpeta y rama propias; la rama de trabajo no se toca |
| El experimento se pierde en una carpeta temporal y otra sesión lo repite | Queda en `exp/<nombre>` y en "Resultados de experimentos"; `empezar` nombra los spikes anteriores |
| Un número sin evidencia | "Resultado" lleva el comando y su salida textual |
| Se mide una copia simplificada y no el código real | El spike importa el código del proyecto desde su carpeta |
| Se acumulan ramas `exp/` | `spike.sh lista` dice cuáles tienen el resultado registrado; borrarlas es decisión de la persona |
