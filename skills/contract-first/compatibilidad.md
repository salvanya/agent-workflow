# Cuando el cambio toca algo que un consumidor ya usa

Se lee en el paso 2, antes de proponer, cuando el trabajo quita, renombra o cambia algo que un consumidor ya recibe o manda, tenga contrato la frontera o no.

## Qué rompe y qué no

La regla: el proveedor puede mandar más y aceptar más. No puede mandar menos ni pedir más.

| Cambio | En lo que el proveedor manda | En lo que el proveedor recibe |
|---|---|---|
| Agregar un campo opcional | Compatible | Compatible |
| Agregar un campo obligatorio | Compatible | Incompatible: el consumidor viejo no lo manda |
| Quitar o renombrar un campo | Incompatible | Incompatible si el proveedor rechaza lo que no conoce |
| Cambiar un tipo o un formato (número a texto, otra forma de fecha) | Incompatible | Incompatible |
| Un campo que siempre venía pasa a poder faltar o venir en `null` | Incompatible: el consumidor no espera que falte | Compatible |
| Un campo opcional pasa a ser obligatorio | Compatible | Incompatible |
| Agregar un valor a un enumerado | Incompatible para el consumidor que decide según ese valor | Compatible |
| Quitar un valor de un enumerado | Compatible | Incompatible |
| Un error nuevo, o un código de estado distinto | Incompatible si el consumidor tiene que hacer algo distinto | No corresponde |
| Validar más estricto (un máximo menor, un formato nuevo) | No corresponde | Incompatible |

En un evento vale la columna de lo que se manda, y hay algo más: los mensajes viejos siguen en la cola con la forma anterior.

Si el proyecto tiene escrita su forma de versionar (en `docs/decisiones.md`, en la especificación o en `CLAUDE.md`), manda esa y lo que sigue no se usa.

## Un cambio incompatible no se hace de una vez

Se parte en dos trabajos. En este entra solo el primero.

**Este trabajo: agregar.**

1. El contrato suma lo nuevo al lado de lo viejo. Lo viejo queda marcado `deprecated`, con cuándo se quita en su descripción. La condición nombra a los consumidores ("cuando la web y la app de reparto lean `inicio`"), no solo una fecha.
2. El proveedor manda las dos formas y su verificación comprueba las dos.
3. Los consumidores de este repo pasan a lo nuevo.
4. Los de afuera no se pueden cambiar acá: el informe dice a quién hay que avisarle y qué tiene que cambiar.
5. Si el proyecto anota lo provisorio (la tabla de atajos de `docs/estado.md`), lo viejo va ahí, con la misma condición.

**Otro trabajo, más adelante: quitar.** Tiene su propia propuesta y su propio sí. Antes se comprueba que nadie lo lea: con `grep` en este repo, y preguntando por los de afuera. `contrato.sh` lista las líneas marcadas `deprecated`, así no se olvidan.

En el punto 4 de la propuesta van las dos partes, y queda dicho que la segunda no se hace ahora. Si la persona pide hacer el cambio de una vez, la propuesta nombra a quién deja sin andar y hasta cuándo.

## Las líneas que lista `rama`

`contrato.sh rama` lista cada línea del contrato que la rama quitó o cambió. Si el contrato nació en la rama, compara con su primera versión commiteada: el contrato de hoy de `existente.md`. No sabe cuáles rompen: una línea movida o una descripción corregida aparecen igual. En el informe, cada una lleva su fila de la tabla de arriba.

Si el proyecto ya tiene una herramienta que compara dos versiones de un contrato (`oasdiff`, `buf breaking`, `graphql-inspector`), se corre además y su salida va al informe.
