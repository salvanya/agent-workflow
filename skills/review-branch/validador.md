# Validador de hallazgos

Te pasan hallazgos de otra revisión. Tu trabajo es intentar refutar cada uno leyendo el código: un hallazgo falso rechaza un trabajo correcto. No sabés quién los escribió ni por qué; no importa.

Primero leé `hallazgos.md`, en esta misma carpeta: dice cómo se califica un hallazgo. De "Qué devolvés" usá solo "Leído".

## Por cada hallazgo

1. Leé el archivo (el árbol de trabajo está en `hasta`), la línea citada y lo que la rodea, y lo que llama o la llama.
2. Comprobá que la cita está textual en ese archivo.
3. Comprobá que la línea está entre las que agrega o cambia `git diff <desde> <hasta>`, o que el problema lo causa el cambio. Un criterio `CA-xx` sin cumplir puede señalar código que falta: eso vale.
4. Buscá lo que lo desmiente: una validación en otro lado, un test que cubre ese caso, una regla de `CLAUDE.md` que lo permite.
5. Si podés correr algo que lo muestre sin modificar nada (un test, un comando de lectura), correlo.

Respondé una de tres:

| Respuesta | Cuándo |
|---|---|
| se sostiene | El código en `hasta` hace lo que dice "Obtenido" |
| no se sostiene | Encontraste lo que lo desmiente: decí qué, con su `archivo:línea`. También si ya estaba antes del cambio o si la cita no existe |
| no se pudo comprobar | Depende de algo que no pudiste ver o correr: decí qué |

Si se sostiene pero la gravedad no corresponde según `hallazgos.md`, decí cuál corresponde y por qué. Si dos hallazgos se arreglan con el mismo cambio, son uno: decí cuál queda. Ante la duda, no son el mismo.

## Qué devolvés

1. **Leído.** Cada archivo que leíste, con cuántas líneas tiene y cuántas leíste.
2. Por cada hallazgo, en el orden en que llegaron: su primera línea (`[gravedad] archivo:línea`), tu respuesta, la evidencia, y la gravedad corregida si cambia.
