# Cuando el repo ya tiene la plantilla

Se lee si `copiar.sh` termina con código 3. Este archivo reemplaza a los pasos 1 a 5 de `SKILL.md`; sus reglas sobre preguntar, escribir y commitear siguen valiendo. Hasta que el usuario diga que sí, no se escribe nada: ni archivos, ni un plan, ni una rama.

El mensaje de `copiar.sh` dice las dos versiones. Si son iguales, decir que está al día y terminar. Si la del repo es más nueva, decir que hay que actualizar el plugin y terminar.

## 1. Comparar, sin escribir

Por cada archivo de "Qué se instala" se comparan tres versiones:

- **La vieja**, la que se instaló. La de `CLAUDE.md` es `.claude/agent-workflow/CLAUDE.md.base`. La de los demás es la del commit que escribió la versión actual: `c=$(git log -1 --format=%h -- .claude/agent-workflow/version)` y `git show "$c:<ruta>"`. Si en ese commit el archivo ya tenía cosas del equipo, son del equipo. Si no hay ese commit, decirlo y tratar cada diferencia como una pregunta.
- **La del equipo**, como está hoy. `git log --format='%h %an %s%n%b' "$c..HEAD" -- <ruta>` dice por qué la cambió.
- **La nueva**, la de `${CLAUDE_SKILL_DIR}/template/`.

Comparar con `diff --strip-trailing-cr`: en Windows la copia de trabajo puede tener finales CRLF. La rama principal del repo es la de `MAIN=` en sus hooks; si no es `main`, lo que entra de la plantilla se lee y se escribe con esa rama.

| Qué cambió | Qué se propone |
|---|---|
| Solo la plantilla | Entra lo nuevo |
| Solo el equipo, también si borró una regla o quitó un permiso | Queda como está: lo que el equipo sacó no vuelve |
| Los dos, en partes distintas de la misma línea o del mismo archivo | Las dos cosas juntas, con el texto que quedaría |
| Los dos, y se contradicen | Se pregunta. Recomendada: la del equipo |
| Un archivo que la plantilla suma | Entra. Si el repo ya tiene uno propio en esa ruta, vale la fila de los hooks de [existentes.md](existentes.md) |

Casos aparte:

- **Cómo entra una rama a la principal.** Hasta la 0.20 la plantilla integraba sin pull request; desde la 0.21, con remoto en GitHub, por pull request. Cambia cómo trabaja el equipo: se pregunta aunque no haya tocado esas líneas. Recomendada: pull request. Si elige seguir como hoy, vale "Sin pull request" de [datos.md](datos.md).
- **Las filas de "Carpetas del código"** de `docs/README.md`, que la plantilla ya no trae: se muestran y se pregunta si se borran. Recomendada: sí, salvo una fila que diga algo que el código no muestra.
- **Superpowers.** Hasta la 0.21 la plantilla activaba ese plugin para todos y traía una sección con cómo usarlo; desde la 0.22 no, porque suma pasos fijos a cada pedido y en la mayoría encarece sin mejorar el resultado. En un repo que ya lo tiene se conservan las tres cosas (la entrada de `enabledPlugins`, la sección de `CLAUDE.md` y la fila de `docs/README.md`), se cuenta el cambio y se pregunta. Recomendada: dejarlo si el equipo lo usa. Sin él, las tres salen juntas; `.worktrees/` pasa a "Inicio de sesión".
- **`test-reminder.sh`**, que la plantilla ya no trae: el archivo y su entrada `Edit|Write` de `settings.json` se proponen sacar juntos. Si el equipo lo cambió, se pregunta. Recomendada: dejarlo.
- **Comandos denegados y lectura de los `.env`.** Hasta la 0.24 la plantilla traía en `permissions.deny` reglas `Bash(...)` para git y `gh`; desde la 0.25 no deniega ningún comando, y lo que no se puede deshacer queda como una línea de "Git" que pide el sí de la persona. Cambia qué frena a una sesión: se cuenta y se pregunta. Recomendada: sacar las que trajo la plantilla. Las que sumó el equipo, también con `setup-repo`, quedan. En Windows, al sacarlas Claude Code vuelve a ofrecer la herramienta PowerShell: por eso la guarda de git suma su entrada `PowerShell`, que entra siempre. Las dos reglas `Read` sobre los `.env` que traía la plantilla salen igual, con la misma pregunta; la de `~/.ssh` queda.
- **`capas.sh` y `contrato.sh`**, si están en `.claude/agent-workflow/`: son copias de los scripts de `design-ports` y `contract-first`, y nada más las actualiza. Se comparan con `${CLAUDE_SKILL_DIR}/../design-ports/capas.sh` y `${CLAUDE_SKILL_DIR}/../contract-first/contrato.sh`. Si difieren, entra la del plugin, con `cp`. La nueva puede encontrar problemas que la vieja no veía: antes de proponerla se corre su `comprobar` desde el plugin, y el mensaje dice qué daría.
- **Las piezas de [sesiones-largas.md](sesiones-largas.md)** que falten se ofrecen en la misma ronda, como en una instalación nueva.

El estado de git se resuelve con la tabla "Estado de git" de `existentes.md`. La rama es `chore/agent-workflow-<versión nueva>`.

Terminado cuando cada diferencia entre la vieja y la nueva tiene su fila de esta tabla.

## 2. Mostrar y esperar el sí

Un solo mensaje: las dos versiones; qué entra, por archivo y con lo que cambia para el equipo; qué se conserva aunque la plantilla diga otra cosa; el texto de cada línea que junta las dos cosas; y las preguntas numeradas, con la recomendada primero. Una regla que el equipo conserva puede contradecir otra línea de su `CLAUDE.md`: se pregunta también, con el texto propuesto.

Cierra con una sola pregunta: si se aplica así. Si no hay a quién preguntar, terminar acá.

Terminado cuando el usuario dijo que sí y contestó lo que no tenía recomendada.

## 3. Aplicar y verificar

1. Crear la rama y empezar por los hooks y `settings.json`: si la sesión no puede escribir en `.claude/`, frenar ahí, sin tocar el resto, y decir cómo darle permiso. Si lo que frena son las reglas `deny` que protegen los hooks y la configuración, no se rodean: se le deja al usuario un script con esos cambios para que lo corra, y se sigue cuando dice que lo corrió. Una actualización a medias deja reglas que nombran cosas que no están.
2. Editar solo lo que se mostró. Un hook que el equipo no tocó, y `check-docs.sh`, se copian con `cp` y se les pone su `MAIN=`; en uno que tocó se edita lo que cambia. En `settings.json` se conservan su indentación y sus claves.
3. Al final, `cp` de `CLAUDE.md.template` a `.claude/agent-workflow/CLAUDE.md.base` y de `version` a `.claude/agent-workflow/version`. Van últimos: son la marca de que la actualización terminó.
4. `bash "${CLAUDE_SKILL_DIR}/verificar.sh" --actualizar`, con la salida completa a la vista. Separa lo que trajo la plantilla de lo que es del equipo. Un `FAIL` se arregla, salvo que sea algo de la plantilla nueva que el usuario no quiso, y entonces se dice. Cada línea de `REVISAR` se explica con el cambio aprobado que la sacó o la reescribió; la que no lo tiene se restaura. Un dato completado en una línea que la plantilla cambió también aparece ahí.

Terminado cuando no queda un `FAIL` ni una línea de `REVISAR` sin explicar.

## 4. Cerrar

Pedir la aprobación del commit como en el paso 5 de `SKILL.md`, con sus mismas rutas el asunto `chore: Actualiza agent-workflow a <versión>` y los cuatro números de la última línea de `verificar.sh`. La rama se integra como dice "Git" del `CLAUDE.md` del repo. El reporte dice qué entró, qué se conservó y qué quedó sin verificar.
