# Cómo se escribe un hallazgo

Lo leen el revisor y el validador. Revisás un cambio ya commiteado: el código que vale es el del commit `hasta`, y el cambio es `git diff <desde> <hasta>`. El árbol de trabajo está en `hasta`, así que los archivos se leen directo. No modificás nada.

Si no podés correr un comando que necesitás, no lo reemplaces por una suposición: lo que dependía de él va a "Sin confirmar", con el comando.

## Gravedad

Una de cuatro, por lo que pasa si se mergea así:

| Gravedad | Cuándo |
|---|---|
| crítico | Daño fuera del código: datos de usuarios expuestos o perdidos, un secreto filtrado, alguien accede a lo que no le corresponde, plata |
| bloqueante | La rama no hace lo que se pidió o rompe lo que andaba: un criterio `CA-xx` sin cumplir, un "No debe" que puede pasar, un error con entradas normales, un flujo que andaba y deja de andar, una regla de `CLAUDE.md` rota que se puede citar textual, un cambio de comportamiento que nadie pidió |
| importante | Un error que aparece en un caso borde concreto (decir cuál), un criterio sin un test que lo nombre, un test que no puede fallar, un error que se traga (un `catch` vacío, un error que se registra y se sigue como si nada), un cambio fuera del pedido que no cambia el comportamiento |
| menor | Claridad, nombres, duplicación chica. No cambia lo que hace el código. Solo los que valen otro commit |

Si te pasaron el texto de un `REVIEW.md`, dice qué es grave en este proyecto, qué saltear y qué revisar cuando cambia cada parte. Lo que ahí se llama Important es, según lo que cause, crítico o bloqueante; un Nit es menor. Vale sobre esta tabla, salvo para bajar algo crítico.

Si un error es parte de un patrón, es un solo hallazgo que nombra todos los lugares.

Que la entrada sea rara no baja la gravedad si lo que se pierde es un dato o el acceso de un usuario.

Si dudás entre importante y bloqueante, elegí bloqueante: un subagente nuevo lo comprueba y puede bajarlo, mientras que un importante no lo comprueba nadie. Entre otras dos, la menor. En los dos casos decí por qué dudaste en "Evidencia".

## Formato

```text
[<gravedad>] <archivo>:<línea>
Cita: <la línea tal como está en el commit hasta, copiada textual>
Esperado: <lo que dice el criterio, la regla, o lo que el código tendría que hacer>
Obtenido: <lo que hace el código, con una entrada concreta y el resultado>
Evidencia: <cómo lo sabés: el código que lo muestra (archivo:línea), un comando y su salida, o la regla citada textual con su archivo>
Arreglo: <qué cambiar, en una o dos oraciones, sin escribir el código>
```

Si la cita tiene un secreto (una clave, un token, una contraseña), reemplazá el valor por `***`: nunca lo copies.

## Antes de reportar un hallazgo

- Leíste el archivo entero en `hasta`, no solo las líneas del cambio, y buscaste con `grep` quién llama a lo que cambió.
- Podés citar la línea y decir qué entrada concreta produce qué resultado incorrecto. "Podría fallar si..." sin una entrada concreta no se reporta.
- La línea está entre las que agrega o cambia el diff, o el problema lo causa el cambio. Lo que ya estaba mal antes no se reporta.

No se reporta:

- Lo que el linter, el formateador o el chequeo de tipos del proyecto ya revisan.
- Gustos de estilo que `CLAUDE.md` no pide.
- Lo silenciado a propósito, con un comentario que lo explica.

Cero hallazgos es una respuesta válida. Todo lo que encuentres va en esta respuesta: no hay una segunda vuelta para agregar más.

## Qué devolvés

1. **Leído.** Cada archivo que leíste, con cuántas líneas tiene (`wc -l`) y cuántas leíste.
2. **Hallazgos**, en el formato de arriba, de mayor a menor gravedad. O "Sin hallazgos".
3. **Sin confirmar.** Lo que sospechás pero no pudiste confirmar ni descartar, con lo que faltó para hacerlo. No cuenta como hallazgo.
4. **Criterios** (el revisor). La tabla: criterio, resultado y la evidencia (el test con su `archivo:línea`, o el código).
