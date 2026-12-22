---
name: design-ports
description: Use when hexagonal architecture or ports and adapters may be needed: about to build or change a feature whose logic depends on something outside the process (a third-party or remote service, a database, a queue, files, the clock), business rules mixed with HTTP, storage or network code, tests that need the real database, file or network to run, a request to decouple the logic from a framework, a database or a provider, or work in a project that has `docs/arquitectura.md`. Not for simple CRUD, a script, a prototype or a spike.
---

# Diseñar puertos y adaptadores

## Qué hace y qué no

Decide si el trabajo necesita puertos y adaptadores (arquitectura hexagonal), y si los necesita: muestra la propuesta, espera el sí, deja la regla escrita en `docs/arquitectura.md` con un comando que falla cuando se rompe, y construye una sola rebanada con esa forma.

No reordena todo el código de una vez, no escribe un adaptador de test para cada dependencia y no toca el proyecto antes del sí.

Las palabras, con un solo significado:

- **Caso de uso**: una cosa que el sistema hace por alguien, de la entrada al resultado. Coordina las reglas y lo que necesita de afuera, sin conocer HTTP, archivos ni proveedores.
- **Puerto**: lo que un caso de uso necesita de afuera del proceso, dicho como capacidad ("cobrar un pedido") y no como tecnología ("cliente HTTP de la pasarela de pagos"). El caso de uso lo recibe como parámetro, y se define junto a él.
- **Adaptador**: el código que conecta con una tecnología. De salida: cumple un puerto. De entrada: recibe un pedido (una ruta HTTP, un comando) y llama a un caso de uso.
- **Composición**: el lugar que crea los adaptadores y se los pasa a los casos de uso. Hay una por punto de entrada (el servidor, un comando), y nadie más los crea.
- **Regla de dependencias**: los imports apuntan hacia adentro. Las reglas no importan nada de afuera, los casos de uso importan las reglas, los adaptadores importan a los dos y la composición importa todo.

## Cuándo no aplica

- Datos que entran y salen casi sin reglas (un ABM): la indirección cuesta más de lo que da.
- Un script, un prototipo o un spike.
- Nada del trabajo sale del proceso, o lo que sale se puede usar de verdad en los tests (ver la tabla del paso 1).
- El código ya es claro, está en un lugar y no está costando cambiarlo ni probarlo.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash.

### 1. Mirar

`bash "${CLAUDE_SKILL_DIR}/capas.sh"`, solo, sin encadenarle nada. Dice si hay `docs/arquitectura.md`, y qué capas y puertos declara.

Después leer: el paso de la especificación que se va a construir, `docs/decisiones.md` si existe, y el código y los tests que el trabajo toca.

Listar cada cosa que el trabajo usa de afuera del proceso, con su `archivo:línea` si ya está en el código, y clasificarla. El tipo dice con qué corre en los tests:

| Tipo | Ejemplos | En los tests |
|---|---|---|
| Con sustituto local | Un archivo en una carpeta temporal, una base que corre en memoria con el mismo motor | El mismo adaptador de producción, sobre el sustituto. Otro en memoria solo si, ya con el sustituto en uso, la suite queda lenta o da resultados distintos entre corridas |
| Remota y propia | Otro servicio del equipo, por red | Un adaptador en memoria |
| Externa | Un servicio de terceros: correo, pagos, mapas | Un adaptador en memoria |
| Reloj, azar, identificadores | "Vence a los 30 días", un código único | Un parámetro (`ahora`) alcanza. Puerto solo si varios casos de uso lo necesitan |

Lo que corre en el proceso (un cálculo, estado en memoria) no es de afuera: se importa y se usa.

Terminado cuando cada dependencia tiene su tipo.

### 2. Decir si aplica

Aplica cuando se cumplen las dos: al menos una dependencia necesita un adaptador en memoria, y hay un caso de uso con reglas propias (decide, rechaza o coordina más de una cosa). Si el caso de uso no existe todavía, se juzga lo que el trabajo le va a pedir.

- **No aplica:** decirlo en dos líneas, con el motivo y con qué cambio lo haría aplicar más adelante. El trabajo se construye sin esta skill. Acá termina.
- **Hay `docs/arquitectura.md` y el trabajo entra en sus capas y puertos:** no hay nada que proponer. Seguir en el paso 5 con la regla escrita.
- **Hay `docs/arquitectura.md` y hace falta un puerto o una capa que no tiene:** se propone solo eso.
- **Contradice una decisión vigente** de `docs/decisiones.md`: eso va primero en la propuesta, con su `DEC-xx`.

Además, en cualquiera de los casos en que se propone: si el trabajo mueve código que ya anda (una ruta o una función que hoy mezcla reglas con archivos o red), leer [migrar.md](migrar.md) antes de proponer.

Terminado cuando se dijo si aplica y por qué.

### 3. Proponer y esperar el sí

Un mensaje, en este orden:

1. **Por qué aplica**: lo que hoy cuesta, con `archivo:línea`. Si el código no existe todavía, qué costaría sin esto.
2. **Casos de uso** de este trabajo, de uno a tres: qué recibe y qué devuelve cada uno, en valores simples y tipos del dominio.
3. **Dependencias**: la tabla del paso 1, con el tipo de cada una y con qué corre en los tests.
4. **Puertos**: el nombre por capacidad, sus operaciones (las menos posibles), qué devuelve cada una y qué errores puede dar, con qué corre en producción y con qué en los tests. Un puerto del que no se puede decir qué cambia entre producción y los tests no va.
5. **Capas**: la tabla que se va a escribir (ver el paso 4), con las carpetas o archivos de cada una.
6. **Qué se pierde**: más archivos, un salto más para seguir una llamada y un adaptador en memoria que mantener igual al real.
7. **Una alternativa con menos**, y cuándo sería mejor.
8. **Lo que se vio y queda afuera**: fallas que ya estaban, con `archivo:línea`. No se arreglan en este trabajo ni se ofrecen en la pregunta. La excepción es una falla que impide cumplir un criterio de este trabajo: entra en él, y se dice acá cuál criterio.
9. **Una sola pregunta**: si va así. Dice qué se escribe con el sí.

El sí aprueba el diseño y nada más. Lo que la especificación no contesta sobre el comportamiento queda como supuesto con `(inferido)`, en la propuesta y donde después se escriba: el sí no lo confirma. Si sin esa respuesta no se pueden elegir los puertos, se pregunta eso primero, solo, y la propuesta va después.

El turno termina ahí. Antes del sí se puede leer, y correr la suite si no escribe en datos reales ni sale a la red; no se crea ni se edita ningún archivo del proyecto, tampoco un plan ni una rama. Si el proyecto pide un plan escrito, la propuesta es el plan mostrado, y el archivo se escribe después del sí, en el commit del paso 4. Si no hay cómo preguntar, el mensaje final es la propuesta. Si la persona pide cambios, se propone de nuevo.

Terminado cuando la persona contestó.

### 4. Escribir la regla antes del código

Con el sí:

1. Si no hay `docs/arquitectura.md`: `bash "${CLAUDE_SKILL_DIR}/capas.sh" crear`.
2. Llenar las dos tablas con lo aprobado. Las rutas van entre comillas invertidas. Una capa puede ser una carpeta o un archivo: el código que ya está bien ubicado no se mueve para que coincida con un nombre.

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

   "No importa" lleva nombres de otras capas y, entre comillas invertidas, textos que no pueden aparecer en un import. Para las reglas y los casos de uso van los módulos con que este proyecto habla con afuera (archivos, red, la base, el proveedor): los de este proyecto, no los del ejemplo.
3. En "Composición", el archivo de cada punto de entrada.
4. La decisión, en una fila `DEC-xx` de `docs/decisiones.md`, con el motivo y la alternativa que se descartó. Si el proyecto no tiene ese archivo, va en el cuerpo del commit.
5. `bash "${CLAUDE_SKILL_DIR}/capas.sh" instalar` copia el script al proyecto, para que el chequeo corra sin el plugin, e imprime su comando: va a la lista de comandos de `CLAUDE.md`, si hay una.
6. Si `docs/README.md` es un índice, la fila de `arquitectura.md`.
7. Correr `bash .claude/agent-workflow/capas.sh comprobar`. Tiene que dar `problema:` por cada carpeta sin código y cada adaptador que todavía no existe, y por nada más. Es la lista de lo que falta construir: no se borra ninguna fila para que pase.
8. Commitear estos archivos, según "Git" de `CLAUDE.md`.

Terminado cuando la regla está commiteada y cada `problema:` es de algo que falta construir.

### 5. Construir una rebanada

Cada comportamiento se construye llamando al Skill tool con `agent-workflow:test-first`. Dentro de sus ciclos:

- **El primer ciclo es el caso de uso**, afirmando el resultado, con los adaptadores que la tabla del paso 1 da para los tests. Sin HTTP ni red.
- **En el borde del caso de uso, valores simples y tipos del dominio.** El pedido HTTP, la fila de la base y la respuesta del proveedor no entran ni salen.
- **Se traduce solo en los adaptadores.** El de entrada convierte el pedido en la entrada del caso de uso, y el resultado y cada error en una respuesta. El de salida convierte los datos al formato de su tecnología, y las fallas de ella en los errores que declara el puerto.
- **La validación que el trabajo pide va en el adaptador de entrada**, no en el caso de uso. No se suma validación que ningún criterio pide.
- **Una suite de contrato por cada puerto con adaptador en memoria**: los mismos tests corren contra los dos adaptadores, el real contra un servidor de prueba local. Cubre lo que el puerto promete: cada resultado y cada error que declara. Lo que es propio de una tecnología (un tiempo de espera, un código de estado) se prueba aparte, en su adaptador. Si el real no se puede correr en la suite, se dice como `NO CORRIDO`.
- **El adaptador de entrada prueba solo la traducción** (qué respuesta da cada resultado), y **al menos un test cruza la composición** con los adaptadores reales sobre sustitutos locales.
- En un lenguaje sin interfaces, el puerto es un comentario junto al caso de uso: sus operaciones, lo que devuelven y sus errores.

Solo la rebanada de este trabajo. Las otras rutas del mismo archivo se pueden mudar al adaptador de entrada sin cambiar lo que hacen ni a qué llaman; el informe las nombra como pendientes de caso de uso. El resto del código queda como está.

Terminado cuando el caso de uso pasa sus tests sin HTTP ni red, cada puerto con adaptador en memoria tiene su suite de contrato y un test cruza la composición.

### 6. Comprobar que la regla muerde

1. `bash .claude/agent-workflow/capas.sh comprobar`: tiene que terminar con "sin problemas".
2. Agregar en un archivo de la capa de aplicación un import que la regla prohíbe, y correrlo de nuevo: tiene que dar `problema:` con ese archivo y esa línea. Deshacer el cambio con la misma herramienta que lo hizo, ver con `git diff` que el archivo quedó igual, y correrlo otra vez: "sin problemas". 
3. `capas.sh` lee texto: no ve un alias que esconde el nombre de la carpeta, un import armado en ejecución ni algo que se usa sin importarlo (un `fetch` global). Si el proyecto ya tiene una herramienta que mira dependencias, leer [herramientas.md](herramientas.md).
4. La suite entera, y los comandos de "Verificación" de `CLAUDE.md`.
5. Actualizar las tablas de `docs/arquitectura.md` si lo construido difiere de lo propuesto, y decir en qué.

El informe es el de `test-first`, con un bloque **Arquitectura** antes de su tabla: los casos de uso; cada puerto con lo que usa en producción y en los tests; las dos líneas que imprime `comprobar`, copiadas; la violación plantada (qué import, en qué línea y qué dijo); lo que `capas.sh` no ve en este proyecto; lo que se decidió sin preguntar, con `(inferido)`; y, si se movió código, cuál sería la rebanada siguiente.

Terminado cuando `comprobar` pasa, se lo vio fallar con una violación plantada y la suite está en verde.

## Modos de falla

| Falla | Cómo se evita |
|---|---|
| Hexagonal en todo, también donde no hay reglas | El paso 2 pide las dos condiciones, y si no se cumplen termina ahí |
| Un adaptador en memoria para cada dependencia | La tabla del paso 1: lo que tiene sustituto local se prueba con el adaptador real |
| Se construye, o se escribe un plan, sin mostrar el diseño | El paso 3 termina el turno sin tocar el proyecto |
| Las reglas importan la base, el framework o el proveedor | La columna "No importa" y `comprobar` |
| Lógica de negocio en un adaptador | El primer ciclo es el caso de uso; el adaptador de entrada solo prueba la traducción |
| El adaptador en memoria deja de parecerse al real | La suite de contrato corre contra los dos |
| La regla queda escrita y nadie la comprueba | El comando en `CLAUDE.md` y la violación plantada del paso 6 |
| Se arregla un bug de paso, o se reordena todo el código | La propuesta lo nombra como afuera; una rebanada por trabajo |
