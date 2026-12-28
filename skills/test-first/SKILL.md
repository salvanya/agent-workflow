---
name: test-first
description: Use when production code is about to be written or changed and its behaviour can be tested: implementing a step or an acceptance criterion of the specification, adding a feature, changing what the code does, or fixing a bug. Also when the user asks for TDD, test-first, red-green-refactor, acceptance tests before the code or "a test that reproduces it". Not for writing the specification, a spike or other throwaway code, configuration or wiring with no behaviour of its own, a rename, or documentation.
---

# Construir con el test primero

## Qué hace y qué no

Construye un comportamiento, o arregla un bug, de a un test por vez: el test se ve fallar por el motivo que se esperaba, después va el código más chico que lo hace pasar, y al final una línea rota a propósito comprueba que los tests miran de verdad. `ciclo.sh` corre cada paso y guarda la evidencia.

No decide qué se construye (eso es la especificación), no persigue un porcentaje de cobertura, y no revisa ni integra la rama.

## Cuándo no aplica

- No hay comportamiento propio que probar: configuración, cableado entre piezas, un cambio de nombre. Un test ahí repite la implementación. Se hace el cambio y se corren los chequeos del proyecto.
- Es código descartable, como un spike.
- No se sabe qué tiene que hacer el código: falta el criterio. Primero se escribe (en un proyecto con especificación, llamá al Skill tool con `agent-workflow:write-spec`) o se le pregunta a la persona.
- Un test honesto no es práctico (depende de una pantalla, o de un servicio del que no hay una respuesta real para simular): no se escribe uno malo. Va al informe, con cómo se probó a mano.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash. `ciclo.sh` va último en su llamada, sin nada encadenado después: lo que sigue depende de con qué salió. Los comandos que recibe corren desde la raíz del proyecto.

### 1. Qué se construye y con qué se corre

`bash "${CLAUDE_SKILL_DIR}/ciclo.sh"` lista los criterios `CA-xx` de `docs/especificacion.md` y el test que nombra a cada uno.

- **Los comportamientos**, en el orden en que se van a construir: los criterios del pedido que figuran "sin test". Un criterio que dice más de una cosa (dos resultados, o un resultado y un "No debe") se parte: cada comportamiento es un ciclo, con el mismo código. Si el pedido no tiene criterio escrito, cada comportamiento se escribe en una oración (dado, cuando, entonces) y se muestra antes del primer test.
- **Si el pedido es un bug**, leer ahora [bug.md](bug.md): cambia qué se hace antes del primer rojo y suma compuertas antes de cerrar.
- **Si el trabajo es grande, la persona no va a estar mientras se construye, o pide tests de aceptación**, leer ahora [aceptacion.md](aceptacion.md): esos se escriben todos juntos, los revisa ella y quedan fijos antes del primer ciclo.
- **Los comandos**: el que corre toda la suite y el que corre un archivo de tests, de "Herramientas y comandos" de `CLAUDE.md` o de lo que usa el proyecto (`package.json`, `Makefile`, la integración continua). Los ciclos usan el de toda la suite si tarda segundos; si no, el de un archivo.
- Correr toda la suite antes de empezar. Si ya hay un test en rojo, se dice cuál y se pregunta antes de seguir.
- La rama, según "Git" de `CLAUDE.md`, antes del primer test.

Un comportamiento que la especificación no pide no se suma por cuenta propia: se propone en el informe del paso 5.

Terminado cuando hay una lista ordenada de comportamientos, cada uno con su criterio, se conocen los dos comandos y la suite está en verde.

### 2. Dónde se prueba

Un test entra por un borde público (una función exportada, una ruta HTTP, un comando): llama al código como quien lo usa y mira lo que esa persona vería.

- El borde por defecto es el de los tests que hoy cubren el código que se va a cambiar. Si un ciclo cambia otra capa (la ruta además de la función), su test entra por el borde de esa capa.
- Si aun así hay más de un borde razonable, o todavía no hay tests, se le propone a la persona en un mensaje: cada opción con qué atrapa y qué deja pasar, y primero la recomendada (el borde más alto que siga corriendo rápido). Se espera la respuesta. Si no hay cómo preguntar, se usa el borde por defecto y el informe dice cuál fue.
- Se simula solo lo que está en el borde del sistema: la red, el reloj, el azar, el disco, el servicio de otro. Nunca un módulo propio. El reloj o el cliente se pasan como parámetro.

Terminado cuando cada comportamiento tiene su borde y, si había que elegir, la persona lo confirmó.

### 3. Un ciclo por comportamiento

El test siguiente se escribe recién cuando el anterior quedó en verde: lo que enseña un ciclo cambia el test que sigue. Los de aceptación ya están escritos y no cuentan.

**Rojo**

1. Escribir un solo test, con las aserciones de ese comportamiento. El nombre dice el criterio y la capacidad (`CA-07: reprogramar deja libre el horario anterior`). El valor esperado sale del criterio o de un ejemplo hecho a mano, nunca de repetir la cuenta que hace el código.
2. Antes de correrlo, decidir qué falla se espera ver: el mensaje de la aserción o el error de lo que falta (`reprogramar is not a function`), no el nombre del test. `--espera` busca ese texto, literal, en una línea de la salida: se elige uno que no esté en el nombre de ningún test.
3. `bash "${CLAUDE_SKILL_DIR}/ciclo.sh" rojo CA-07 --espera "<esa falla>" -- <comando de tests>`

   | Sale con | Qué pasó | Qué se hace |
   |---|---|---|
   | 0 | Falló por lo esperado | Leer la línea `falla:` que imprime: si es la del test nuevo, seguir; si es de otro test, es un rojo falso y se corre de nuevo con otro texto. Si el mensaje es genérico y no dice de qué test es, la aserción lleva un mensaje propio |
   | 2 | El test pasó | O el test no prueba el comportamiento: se corrige. O el comportamiento ya existía: si el test sirve (un borde, algo que no puede cambiar), `bash "${CLAUDE_SKILL_DIR}/ciclo.sh" fija CA-07 -- <comando de tests>` lo registra en lugar de `rojo` y `verde` (no es un ciclo) y se commitea como `test:`; si no sirve, se borra |
   | 3 | Falló por otra cosa | Si el test no llega a su aserción (un import, la preparación), se arregla el test. Lo esperado se cambia solo si la falla nueva también muestra que falta el comportamiento: no se copia de la salida para que el rojo valga |
   | 4 | Hay código cambiado antes del test | Se deshace: primero el test |

   Si el comando no termina, se corta y se le pone un tiempo límite al test antes de su rojo.

4. Commit `test:` solo con el test, según "Git" de `CLAUDE.md`. El cuerpo lleva el comando y la línea `falla:`. Si el proyecto no deja commitear ahora, se sigue sin commitear: `ciclo.sh` no lo necesita.

**Verde**

5. El cambio más chico que hace pasar ese test: nada para tests que todavía no existen, nada defensivo para casos que no pueden pasar, ninguna abstracción antes de la tercera repetición. Lo que tienta va al informe.
6. `bash "${CLAUDE_SKILL_DIR}/ciclo.sh" verde`

   | Sale con | Qué pasó | Qué se hace |
   |---|---|---|
   | 0 | Pasa | Seguir |
   | 2 | Sigue en rojo | Se corrige el código, no el test |
   | 7 | El test cambió después del rojo | Si el test estaba mal, se corrige y se corre `rojo` de nuevo. Un test nunca se afloja para que pase |

7. Commit `feat:` o `fix:`.

**Cierre del ciclo**, en cada ciclo y no una vez al final

8. Si lo que tocó este ciclo dejó algo que ordenar (un nombre, una duplicación), ordenarlo: sin comportamiento nuevo y sin tocar tests.
9. `bash "${CLAUDE_SKILL_DIR}/ciclo.sh" refactor -- <comando de toda la suite>`, haya habido algo que ordenar o no: corre toda la suite con los tests sin tocar. Si sale con 2, algo se rompió: se arregla el código y se corre de nuevo. Si cambió algo, commit `refactor:`, o `fix:` si fue un arreglo.

Un test que cae en una de estas se reescribe antes de su rojo:

| Error | La señal |
|---|---|
| Atado a la implementación | Simula un módulo propio, mira algo privado o cuenta llamadas |
| Tautológico | El valor esperado se calcula igual que en el código |
| Simulación que miente | Devuelve algo que la dependencia real nunca devolvería |
| Pasa con nada | Pasaría igual si la función devolviera vacío |
| Todos juntos | Varios tests escritos antes de la primera línea de código |

Terminado cuando cada comportamiento de la lista tiene su ciclo cerrado, o se anotó por qué no (ya existía, no se puede probar).

### 4. El canario

Con todos los ciclos cerrados y la suite en verde:

1. Elegir una línea del código nuevo que decida algo (una condición, un límite, lo que se devuelve) y romperla con el cambio más chico que altera el resultado: `<` por `<=` antes que invertir la condición, y en una condición compuesta, una parte por vez. De dos roturas posibles, la más sutil.
2. `bash "${CLAUDE_SKILL_DIR}/ciclo.sh" canario -- <comando de toda la suite>`
3. Deshacer el cambio con la misma herramienta con la que se hizo, no con git. De a uno: se deshace antes de poner el siguiente.

| Sale con | Qué pasó | Qué se hace |
|---|---|---|
| 0 | Algún test falló | Deshacer y seguir |
| 2 | Ningún test lo vio | Deshacer. Falta un test para esa línea (un ciclo nuevo, paso 3), o la línea sobra y se borra con un refactor, o la especificación no dice qué pasa en ese caso: va al informe como pregunta, sin test |

Un canario como mínimo, uno por cada condición que decide a quién se le permite algo o qué se rechaza, y uno por cada test registrado con `fija`, en la línea que ese test mira: un test que nunca se vio fallar todavía no probó nada.

Abrir el archivo de dependencias del proyecto (`package.json`, `pyproject.toml`, `pom.xml`, `Cargo.toml`): si ya trae una herramienta de mutación (por ejemplo Stryker, `mutmut`, PIT o `cargo-mutants`), leer [mutantes.md](mutantes.md) y correrla además sobre lo que cambió. No se instala una sin pedido.

Terminado cuando al menos un canario fue visto por los tests y el código quedó igual que en el último verde.

### 5. Evidencia y cierre

`bash "${CLAUDE_SKILL_DIR}/ciclo.sh" evidencia` imprime la tabla de ciclos y cierra con dos líneas `informe:`, que repiten las partes de abajo. Si avisa que hay código distinto del último verde, el canario sigue puesto: se deshace.

El informe son estas partes, en este orden. Lo que el reporte final de `CLAUDE.md` pida además va después, sin repetir:

1. La salida de `evidencia` hasta la primera línea `informe:`, entera y sin resumir, en un bloque de código.
2. La suite entera: el comando y los números copiados de su salida, corrida en esta sesión después del último cambio de código o de tests.
3. Los canarios: qué línea se rompió y si lo vieron.
4. Lo que quedó sin cubrir: criterios sin test con su motivo, lo que se probó a mano, lo que tentó y no se hizo, y los comportamientos que la especificación no pide y convendría sumar.
5. Lo que se decidió sin preguntar, marcado `(inferido)`: entre eso, el borde de los tests si nadie lo confirmó.

Acá termina: revisar e integrar la rama es otro trabajo.

Terminado cuando el informe tiene la tabla, la suite corrida y lo que quedó sin cubrir.

## Modos de falla

| Falla | Cómo se evita |
|---|---|
| El código se escribe antes que el test | `rojo` no corre si hay código cambiado |
| El rojo no se vio, o falló por otra cosa | `rojo` busca la falla que se escribió antes de correrlo |
| El test se afloja para que pase | `verde` frena si el test cambió después del rojo |
| Todos los tests primero y después todo el código | Un ciclo por comportamiento; juntos van solo los de aceptación, que son pocos y los revisa la persona |
| El código se acomoda a los tests de aceptación, o al revés | Quedan fijos desde que la persona los aprobó, y al cerrar se compara la carpeta con ese commit |
| Tests que no miran nada, o que pasaron de entrada | El canario: una línea rota tiene que ponerlos en rojo |
| El verde trae de más, o rompe otra cosa | El cambio más chico, y `refactor` con toda la suite en cada ciclo |
| Se informa lo que no se corrió | La tabla sale del registro de `ciclo.sh`, no de la memoria |
