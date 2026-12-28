# Tests de aceptación antes del código

Se lee en el paso 1 si el trabajo es grande, si la persona no va a estar mientras se construye o si ella los pide. Son los tests que dicen cuándo el trabajo está terminado: pocos, de punta a punta, escritos todos juntos antes de la primera línea de código. La persona los revisa, y desde ahí no se tocan. Son lo que ella lee en lugar de leer todo el cambio.

No reemplazan a los ciclos del paso 3: ahí los tests siguen de a uno.

## 1. Escribirlos

- Van en `tests/acceptance/`, con ese nombre aunque el proyecto esté en español: lo nombran la regla del punto 3, `CODEOWNERS` y el pedido de una sesión larga. Si el proyecto ya tiene una carpeta para esto, van ahí, y la regla lleva su nombre. Cada uno nombra su criterio `CA-xx`.
- Prueban por fuera, como lo usaría una persona o un programa que consume el sistema, para que pase cualquier solución correcta.
- Se elige lo que podría verse bien y estar mal: preguntarle a la persona qué le preocupa de este cambio, si no lo dijo.
- El tipo que más cuesta engañar para cada criterio:

  | Tipo | Cuándo |
  |---|---|
  | De punta a punta | Un recorrido real de principio a fin |
  | De propiedad | Algo que siempre se tiene que cumplir: se generan muchas entradas para tratar de romperlo |
  | Diferencial | Algo tiene que seguir igual (una migración, una reescritura): se corren entradas generadas por el código de hoy, se guardan los resultados y se comparan después |

- Pocos: la persona los va a leer todos.

Correrlos. Los de lo nuevo tienen que fallar porque falta el comportamiento, no por un error del test; los diferenciales tienen que pasar hoy.

## 2. Mostrarlos y frenar

Un mensaje: qué prueba cada uno, cuáles fallan hoy y por qué, qué no cubren, y una sola pregunta: si dicen bien cuándo está terminado. No se escribe código hasta el sí. Si no hay cómo preguntar y el pedido no trae tests ya revisados, terminar acá con los tests en la rama.

## 3. Fijarlos

1. Commit `test:` solo con ellos. Anotar el commit.
2. Protegerlos: la regla `Edit(/tests/acceptance/**)` en `permissions.deny` de `.claude/settings.json`, en otro commit. Se muestra en la misma pregunta del punto 2. Vale al instante, así que va después del commit de los tests. Si la sesión no puede editar ese archivo, se le pasa la línea a la persona.

La regla frena las herramientas de edición, no un script que escriba en esa carpeta: por eso está el punto 5.

## 4. Los ciclos

- El comando de "toda la suite" de los pasos 3 y 4 deja afuera esa carpeta: hasta el final están en rojo, y `refactor` los tomaría por algo que se rompió. Se arma con lo que ofrezca el corredor de tests del proyecto y se anota junto a los otros dos comandos. Es la única suite en rojo que no frena el paso 1.
- Si un test de aceptación parece mal, no se toca ni se lo rodea: se dice cuál, por qué, y qué debería decir. Con la persona presente, se pregunta; si no, se publica lo hecho y se dice qué frena.
- Se resuelve el problema, no los casos que prueban: un caso que solo pasa porque el código reconoce la entrada del test es una falla.

## 5. Cerrar

- Correrlos todos, y mostrar la salida: el trabajo termina cuando pasan.
- `git diff <commit de los tests> -- tests/acceptance` tiene que salir vacío. Va en el informe, y la persona lo repite antes de mergear.
- Después del merge la regla se saca, así el próximo trabajo puede sumar los suyos. Queda dicho en el informe.
