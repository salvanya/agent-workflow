# Arreglar un bug

Se lee en el paso 1 de `SKILL.md` cuando el pedido es un bug. Lo de acá va antes del primer rojo (1 a 4) y antes de cerrar (5 y 6). Los ciclos son los del paso 3 de `SKILL.md`.

Si todavía no se sabe por qué falla, primero se encuentra la causa: reproducirlo y seguir el camino del dato hasta la línea que decide mal. No se arregla un síntoma.

## 1. El invariante

Antes de tocar nada, escribir en una oración lo que nunca más tiene que pasar: "nunca queda reservado un turno cuya fecha ya pasó". Nombra el dato y el estado que no puede darse, no el caso que se reportó, ni quién lo pide, ni por dónde entra.

Si la especificación no tiene un criterio que lo diga, es comportamiento nuevo: se le propone a la persona como criterio antes de arreglar. Si no hay cómo preguntar, se arregla lo reportado y el criterio propuesto va al informe.

## 2. Los hermanos

Buscar, con `grep` y leyendo, cada lugar con la misma forma: otra función, ruta o comando que hace lo mismo sin pasar por el mismo chequeo. La tabla va al informe:

| Lugar (`archivo:línea`) | ¿Tiene el mismo problema? | Qué lo protege después del arreglo |
|---|---|---|

- Un hermano que el invariante cubre se arregla en este trabajo, con su propio ciclo.
- Si no está claro que la regla le toque (lo usa otra persona, tiene otra regla), se pregunta. Si no hay cómo preguntar, no se toca y queda en el informe como abierto, con su `archivo:línea`.

## 3. Los llamadores legítimos

Buscar quién llama hoy a lo que se va a cambiar. Alguno puede estar pasando, a propósito, justo lo que el arreglo va a rechazar (una carga de datos viejos, una tarea de mantenimiento, un test).

Por cada uno que tiene que seguir recibiendo la misma respuesta y no tiene test: escribirle uno ahora, que fije lo que hace hoy. Ese test pasa antes del arreglo, así que no es un rojo: se registra con `ciclo.sh fija` (fila 2 de la tabla del rojo, en `SKILL.md`), se commitea como `test:` y tiene que seguir pasando hasta el final.

## 4. El primer rojo reproduce la falla

El primer test usa la entrada que se reportó, con su forma real, no una parecida más fácil. El segundo, otra entrada de la misma clase (el borde: justo antes y justo después del límite). Si el segundo pasa de entrada porque el arreglo ya lo cubre, se registra con `ciclo.sh fija`.

## 5. Las compuertas

En este orden. Una no se arregla rompiendo una anterior.

| # | Compuerta | Cómo se comprueba |
|---|---|---|
| 1 | Cierra el bug | El test que lo reproduce pasa, y el de la otra entrada de la misma clase también |
| 2 | No rompe lo legítimo | Los tests de los llamadores legítimos siguen pasando |
| 3 | Pasan los chequeos del proyecto | Corridos en esta sesión, no razonados: tests, lint, tipos |
| 4 | Sigue las convenciones | Leyendo el diff de la rama (`git diff <rama principal>...HEAD`), no de memoria: nombres, errores y formato como el código de al lado |
| 5 | Trae solo lo necesario | En ese mismo diff, cada línea sale del invariante. Lo demás (otra mejora, otro error que se vio al pasar) va al informe, no al diff |

Cada una queda en `PASA`, `NO PASA` o `NO CORRIDO` (no se comprobó, con el motivo). Un chequeo que el proyecto no tiene se nombra y no cuenta. Si una compuerta no pasa, no se entrega como arreglado: se dice cuál falló y qué falta.

## 6. En el informe

Después del punto 3 del informe del paso 5 de `SKILL.md` va este bloque, con sus cuatro etiquetas escritas así:

```markdown
**Invariante:** <la oración de 1>

**Hermanos:** <la tabla de 2, con cada lugar que se miró; los abiertos, marcados>

**Llamadores legítimos:** <cada uno con su test, o "ninguno" y cómo se buscó>

**Compuertas:** 1 <PASA, NO PASA o NO CORRIDO> · 2 <...> · 3 <...> · 4 <...> · 5 <...>
```
