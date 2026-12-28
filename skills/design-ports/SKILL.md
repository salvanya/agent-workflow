---
name: design-ports
description: Use when hexagonal architecture or ports and adapters may be needed: about to build or change a feature whose logic depends on something outside the process (a third-party or remote service, a database, a queue, files, the clock), business rules mixed with HTTP, storage or network code, tests that need the real database, file or network to run, a request to decouple the logic from a framework, a database or a provider, or work in a project that has `docs/arquitectura.md`. Not for simple CRUD, a script, a prototype or a spike.
---

# Diseñar puertos y adaptadores

## Qué se busca

Que las reglas del negocio se puedan probar y cambiar sin levantar HTTP, archivos ni servicios de otros, y que esa separación no se pierda con el tiempo. Queda la regla escrita en `docs/arquitectura.md`, un comando que falla cuando alguien la rompe, y una sola rebanada construida con esa forma.

La indirección cuesta (más archivos, un salto más por llamada, un adaptador en memoria que mantener igual al real): por eso primero se decide si hace falta, y la persona aprueba el diseño antes de que se toque el proyecto.

Las palabras, con un solo significado:

- **Caso de uso**: una cosa que el sistema hace por alguien, de la entrada al resultado. Coordina las reglas y lo que necesita de afuera, sin conocer HTTP, archivos ni proveedores.
- **Puerto**: lo que un caso de uso necesita de afuera del proceso, dicho como capacidad ("cobrar un pedido") y no como tecnología ("cliente HTTP de la pasarela de pagos"). El caso de uso lo recibe como parámetro, y se define junto a él.
- **Adaptador**: el código que conecta con una tecnología. De salida: cumple un puerto. De entrada: recibe un pedido (una ruta HTTP, un comando) y llama a un caso de uso.
- **Composición**: el lugar que crea los adaptadores y se los pasa a los casos de uso. Hay una por punto de entrada, y nadie más los crea.
- **Regla de dependencias**: los imports apuntan hacia adentro. Las reglas no importan nada de afuera, los casos de uso importan las reglas, los adaptadores importan a los dos y la composición importa todo.

## Cuándo no aplica

Aplica cuando se cumplen las dos: al menos una dependencia necesita un adaptador en memoria (tabla de abajo), y hay un caso de uso con reglas propias, que decide, rechaza o coordina más de una cosa. Si todavía no existe, se juzga lo que el trabajo le va a pedir.

No aplica a un ABM casi sin reglas, un script, un prototipo, un spike, ni a código claro que está en un lugar y no cuesta cambiar ni probar. Si no aplica, decirlo en dos líneas, con el motivo y con qué cambio lo haría aplicar más adelante, y construir el trabajo sin esta skill.

## 1. Decidir

`bash "${CLAUDE_SKILL_DIR}/capas.sh"` (en Windows, en Git Bash) dice si hay `docs/arquitectura.md` y qué capas y puertos declara. El resto sale del paso de la especificación, `docs/decisiones.md`, y el código y los tests que el trabajo toca.

Cada cosa que el trabajo usa de afuera del proceso, con su `archivo:línea` si ya está en el código, cae en un tipo, que dice con qué corre en los tests:

| Tipo | Ejemplos | En los tests |
|---|---|---|
| Con sustituto local | Un archivo en una carpeta temporal, una base que corre en memoria con el mismo motor | El mismo adaptador de producción, sobre el sustituto. Otro en memoria solo si, ya con el sustituto en uso, la suite queda lenta o da resultados distintos entre corridas |
| Remota y propia | Otro servicio del equipo, por red | Un adaptador en memoria |
| Externa | Un servicio de terceros: correo, pagos, mapas | Un adaptador en memoria |
| Reloj, azar, identificadores | "Vence a los 30 días", un código único | Un parámetro (`ahora`) alcanza. Puerto solo si varios casos de uso lo necesitan |

Lo que corre en el proceso (un cálculo, estado en memoria) no es de afuera: se importa y se usa.

- Si `docs/arquitectura.md` ya cubre el trabajo, no hay nada que proponer: seguir en el punto 4. Si falta un puerto o una capa, se propone solo eso.

Si alguna parte del trabajo va a mover o partir código que ya anda (una ruta o una función que hoy mezcla reglas con archivos o red), leer ahora [migrar.md](migrar.md): cambia la propuesta y el orden de la construcción. Mover y agregar a la vez esconde lo que se rompió.

## 2. Proponer y esperar el sí

Un mensaje que le alcance a la persona para decidir sin abrir el código:

- si contradice una decisión vigente, eso primero, con su `DEC-xx`;
- por qué aplica: lo que hoy cuesta, con `archivo:línea`, o qué costaría sin esto;
- los casos de uso de este trabajo, de uno a tres: qué recibe y qué devuelve cada uno, en valores simples y tipos del dominio;
- las dependencias, con su tipo y con qué corren en los tests;
- los puertos: nombre por capacidad, las menos operaciones posibles, qué devuelve cada una y qué errores puede dar, con qué corre en producción y con qué en los tests. Un puerto del que no se puede decir qué cambia entre producción y los tests no va;
- la tabla de capas que se va a escribir;
- qué se pierde, y una alternativa con menos, con cuándo sería mejor;
- las fallas que ya estaban, con `archivo:línea`. No se arreglan en este trabajo ni se ofrecen en la pregunta, salvo la que impide cumplir un criterio de este trabajo: esa entra, y se dice cuál criterio;
- una sola pregunta, si va así, que dice qué se escribe con el sí.

El sí aprueba el diseño y nada más: lo que la especificación no contesta sobre el comportamiento queda con `(inferido)`, acá y donde después se escriba. Si sin esa respuesta no se pueden elegir los puertos, se pregunta eso primero, solo.

El turno termina ahí. Hasta el sí no se crea ni se edita ningún archivo del proyecto, tampoco un plan ni una rama; se puede leer, y correr la suite si no escribe en datos reales ni sale a la red. Si el proyecto pide un plan escrito, la propuesta es el plan, y el archivo va con el commit del punto 3. Si no hay cómo preguntar, el mensaje final es la propuesta.

## 3. Escribir la regla, antes del código

Va en su propio commit y antes, para que el código se construya contra la regla y no al revés.

1. Si no hay `docs/arquitectura.md`: `bash "${CLAUDE_SKILL_DIR}/capas.sh" crear`. Llenar las dos tablas con lo aprobado y, en "Composición", el archivo de cada punto de entrada:

   ```markdown
   | Capa | Carpetas | No importa |
   |---|---|---|
   | dominio | `src/pedidos/dominio` | aplicacion, adaptadores, composicion, `node:` |
   | aplicacion | `src/pedidos/aplicacion` | adaptadores, composicion, `node:fs`, `node:http` |
   | adaptadores | `src/pedidos/adaptadores` | composicion |
   | composicion | `src/main.js` | |

   | Puerto | Qué capacidad da | Definido en | Adaptador de producción | Adaptador de test |
   |---|---|---|---|---|
   | Cobros | Cobrarle un pedido al cliente | `src/pedidos/aplicacion/pagar-pedido.js` | `src/pedidos/adaptadores/cobros-pasarela.js` | `src/pedidos/adaptadores/cobros-en-memoria.js` |
   | Pedidos | Guardar y leer los pedidos | `src/pedidos/aplicacion/pagar-pedido.js` | `src/pedidos/adaptadores/pedidos-en-archivo.js` | el mismo, sobre una carpeta temporal |
   ```

   Las rutas van entre comillas invertidas. Una capa puede ser una carpeta o un archivo: el código que ya está bien ubicado no se mueve para que coincida con un nombre. "No importa" lleva nombres de otras capas y, entre comillas invertidas, textos que no pueden aparecer en un import: para las reglas y los casos de uso, los módulos con que este proyecto habla con afuera, no los del ejemplo.
2. La decisión, en una fila `DEC-xx` de `docs/decisiones.md`, con el motivo y la alternativa descartada; sin ese archivo, en el cuerpo del commit. Si `docs/README.md` es un índice, la fila de `arquitectura.md`.
3. `bash "${CLAUDE_SKILL_DIR}/capas.sh" instalar` copia el script al proyecto, para que el chequeo corra sin el plugin, e imprime su comando: va a la lista de comandos de `CLAUDE.md`, si hay una.
4. `bash .claude/agent-workflow/capas.sh comprobar` tiene que dar `problema:` solo por lo que falta construir (carpetas sin código, adaptadores que no existen). No se borra una fila para que pase.
5. Commitear estos archivos, según "Git" de `CLAUDE.md`.

## 4. Construir una rebanada

Cada comportamiento, con el Skill tool y `agent-workflow:test-first`. El orden importa: si se mueve código que ya anda, primero los tests que fijan lo que hace hoy, después la mudanza con la suite en verde y recién después lo nuevo; y lo nuevo empieza por el caso de uso, sin HTTP, que es donde se ve si la separación sirve. Lo que tiene que quedar:

- El caso de uso probado por su resultado, sin HTTP ni red, con valores simples y tipos del dominio en su borde: el pedido HTTP, la fila de la base y la respuesta del proveedor no entran ni salen.
- La traducción, solo en los adaptadores: el de entrada convierte el pedido, el resultado y cada error; el de salida convierte los datos, y las fallas de su tecnología en los errores que declara el puerto. La validación que el trabajo pide va en el de entrada; la que ningún criterio pide no se suma.
- Una suite de contrato por cada puerto con adaptador en memoria: los mismos tests corren contra los dos adaptadores, el real contra un servidor de prueba local, y cubren cada resultado y cada error que el puerto declara. Sin ella, el de memoria puede mentir y los tests no se enteran. Lo propio de una tecnología (un tiempo de espera) se prueba aparte. Si el real no se puede correr en la suite, se dice como `NO CORRIDO`.
- El adaptador de entrada, probado solo por su traducción, y al menos un test que cruza la composición con los adaptadores reales sobre sustitutos locales.
- En un lenguaje sin interfaces, el puerto escrito como comentario junto al caso de uso: operaciones, lo que devuelven y sus errores.

Solo la rebanada de este trabajo. Las otras rutas del mismo archivo se pueden mudar al adaptador de entrada sin cambiar lo que hacen; el informe las nombra como pendientes. El resto del código queda como está.

## 5. Comprobar e informar

- `bash .claude/agent-workflow/capas.sh comprobar` termina con "sin problemas", y pasan la suite entera y los comandos de "Verificación" de `CLAUDE.md`.
- Si la tabla de capas es nueva o cambió en este trabajo, verla fallar una vez: agregar en la capa de aplicación un import prohibido, correr `comprobar` (tiene que nombrar ese archivo y esa línea), deshacerlo con la misma herramienta, mirar `git diff` y correrlo de nuevo. Una regla con una ruta mal escrita pasa siempre. Si la tabla no cambió, no se repite.
- `capas.sh` lee texto: no ve un alias, un import armado en ejecución ni algo que se usa sin importarlo (un `fetch` global). Si el proyecto ya tiene una herramienta que mira dependencias, leer [herramientas.md](herramientas.md).
- Las tablas de `docs/arquitectura.md` dicen lo que se construyó.

El informe es el de `test-first`, con un bloque **Arquitectura** antes de su tabla: los casos de uso; cada puerto con lo que usa en producción y en los tests; la salida de `comprobar`, y la de la violación plantada si la hubo; lo que `capas.sh` no ve en este proyecto; lo que cambió respecto de lo propuesto; lo que se decidió sin preguntar, con `(inferido)`; y, si se movió código, cuál sería la rebanada siguiente.

Terminado cuando el caso de uso pasa sus tests sin HTTP ni red, cada puerto con adaptador en memoria tiene su suite de contrato, un test cruza la composición, `comprobar` pasa y la suite está en verde.
