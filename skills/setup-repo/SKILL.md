---
name: setup-repo
description: Use when starting a new repository or adopting the team's way of working with Claude Code in an existing one, when a repo lacks CLAUDE.md, docs/estado.md, docs/decisiones.md or the git guard hooks, or when asked to set up, bootstrap or apply the agent-workflow methodology to a project.
---

# Preparar un repo con la metodología

## Principio

La plantilla en `${CLAUDE_SKILL_DIR}/template/` define cómo trabaja el equipo: la especificación como fuente de verdad, un estado y un registro de decisiones compartidos, una rama por funcionalidad y verificación antes de dar algo por terminado. Esta skill la instala en un repo **sin pisar lo que ya existe y sin inventar datos**: lo que no se puede averiguar en el repo se le pregunta al usuario.

## Qué se copia

| Origen en `template/` | Destino en el repo |
|---|---|
| `CLAUDE.md.template` | `CLAUDE.md` |
| `.claude/settings.json` | `.claude/settings.json` |
| `.claude/hooks/session-start.sh`, `guard-git.sh` | `.claude/hooks/` |
| `.gitattributes`, `.gitignore` | raíz |
| `docs/README.md`, `especificacion.md`, `estado.md`, `decisiones.md` | `docs/` |

La plantilla de `CLAUDE.md` se guarda con otro nombre para que Claude Code no la cargue como instrucciones mientras se edita el plugin.

## Pasos

1. **Ubicarse.** Trabajar en la raíz del repo (`git rev-parse --show-toplevel`). Si no es un repo git, preguntar antes de correr `git init`. Las rutas pueden tener espacios, `&` o `ñ`: citarlas siempre. Los comandos de esta skill son de bash: en Windows, correrlos en Git Bash.

   Antes de tocar archivos:
   - Anotar la rama actual: el paso 4 la usa.
   - Si hay cambios sin commitear, preguntar al usuario qué hacer con ellos antes de cambiar de rama.
   - Crear la rama `chore/agent-workflow` (`git switch -c chore/agent-workflow`). Si ya existe, preguntar si se sigue en ella.
2. **Revisar qué existe.** Para cada destino de la tabla:
   - No existe: se copia con `cp`, para que los `.sh` conserven los finales LF.
   - `.gitignore` o `.gitattributes`: agregar solo las líneas que falten.
   - `.claude/settings.json`: combinar el JSON. Conservar todas las claves que ya tenía. Unir las listas de `permissions.deny` y de `permissions.ask`. Sumar los hooks de `SessionStart` (son dos: el de inicio y el de después de compactar) y de `PreToolUse`, salvo los que ya estén con el mismo `command`. Agregar los `enabledPlugins` que falten.
   - `CLAUDE.md` u otro archivo de `docs/`: mostrar al usuario qué secciones de la plantilla faltan y preguntar cómo integrarlas. Nunca sobrescribir. `docs/especificacion.md` se trata en el paso 5.
3. **Completar lo que está entre `< >` en `CLAUDE.md`.** Cada dato sale de un lugar:

   | Dato | De dónde sale y cómo se escribe |
   |---|---|
   | Descripción del proyecto | Preguntar |
   | Tabla de autores | Una fila por autor de `git log --all --format='%an' \| sort -u` (o `git config user.name` si no hay commits). La primera columna lleva su usuario de GitHub y su nombre tal como figura en `git log`. La segunda, su nombre de pila. Preguntar el usuario y el nombre de pila. Borrar las filas de ejemplo que sobren |
   | Remoto `<usuario>/<repo>` | La ruta de `git remote get-url origin`, sin el host ni el `.git` final. Si el remoto no está en GitHub, corregir también "en GitHub" y la mención a `gh pr create`. Si no hay remoto, preguntar |
   | Comandos | Los scripts de `package.json`, `pyproject.toml`, `Makefile`, etc., escritos como se corren (`npm run lint`). Confirmarlos con el usuario. Un comando que el proyecto no tiene se borra: del bloque de código su línea, y de la frase "La primera vez..." su parte. Si falta lint o chequeo de tipos, preguntar cómo ajustar las secciones "Verificación" y "Git", que los exigen |
   | Un solo test | El comando del runner con `<archivo>` como argumento (por ejemplo, `npx vitest run <archivo>`). El `<archivo>` queda así, sin completar |
   | Lenguaje del bloque de comandos | `powershell` o `bash`, según la terminal que use el equipo. Preguntar si no está claro |
   | Lista de plugins | Los `enabledPlugins` del `settings.json` resultante, entre comillas invertidas |
   | Línea opcional de `--squash` | Preguntar si la quiere. Si no, borrar la línea |
   | Test que valida el índice | Borrar la frase, salvo que el usuario diga que existe un test que revisa `docs/README.md` |

4. **Rama principal.** Averiguarla con `GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git ls-remote --symref origin HEAD`: es la rama de la línea `ref: refs/heads/<rama>  HEAD`. Si no hay remoto o no responde, usar la rama anotada en el paso 1. Si no es `main`, cambiar `MAIN=main` en los dos hooks y las menciones a `main` en `CLAUDE.md` y en `docs/`.
5. **Documentos.**
   - En `docs/estado.md` y `docs/decisiones.md`, borrar las filas de ejemplo con `< >` y dejar las tablas vacías.
   - `docs/especificacion.md`, si se copió el esqueleto: queda como está. Todo su texto explica qué va en cada sección; el contenido lo escribe el equipo, no esta skill.
   - `docs/especificacion.md`, si ya existía: comparar sus secciones con las del esqueleto por lo que contienen, no por el nombre (por ejemplo, "Requisitos" puede ser la de los pasos y "Contexto" puede cubrir "Objetivo"). En una sola pregunta, mostrarle al usuario esa correspondencia y lo que falta, y preguntar si la correspondencia está bien y si se suma lo que falta. Lo que falta se copia del esqueleto tal cual: el texto bajo el título, las secciones sin correspondiente con todo su texto y su tabla, y, en la sección de los pasos, el texto y el bloque "Formato de cada paso", al principio de esa sección. Las secciones nuevas van en el orden del esqueleto, junto a las que les corresponden; las propias del proyecto quedan donde están. No se toca lo ya escrito ni se suma fila al historial: el contenido no cambia.
   - En los dos casos, avisar al usuario qué secciones quedan por completar y, si había pasos escritos, que todavía no tienen criterios `CA-xx`.
   - En "Secciones de la especificación" de `docs/README.md`, dejar una fila por cada sección que tenga el archivo al terminar, en su orden. Una sección con el mismo nombre que en la plantilla conserva su descripción; otra se describe a partir de lo que contiene. En "Dónde se define cada código", `CA-xx` apunta a la sección de los pasos con su nombre real.
   - En "Carpetas del código" de `docs/README.md`, listar las carpetas de primer nivel con código propio. Quedan afuera `docs/`, las carpetas ocultas, las dependencias (`node_modules/`, `.venv/`) y la salida de compilación (`dist/`, `build/`). Preguntar al usuario qué tiene cada una.
6. **Verificar** y mostrar la salida. Un `grep` que no encuentra nada termina con código 1, y eso es lo esperado. Si `docs/` ya tenía archivos propios, revisar a mano lo que el primer `grep` encuentre en ellos (puede ser código como `Array<string>`):
   ```bash
   grep -rn '<[^>]*>' CLAUDE.md docs/ | grep -v -e '<archivo>'   # sin resultados
   bash -n .claude/hooks/session-start.sh && bash -n .claude/hooks/guard-git.sh
   grep -c $'\r' .claude/hooks/*.sh                                                          # 0 en cada archivo
   node -e "JSON.parse(require('fs').readFileSync('.claude/settings.json','utf8'))"           # o python -m json.tool
   echo '{"tool_input":{"command":"git commit -m x"}}' | bash .claude/hooks/guard-git.sh; echo $?   # 0 en la rama chore/
   echo '{"tool_input":{"command":"git commit --no-verify -m x"}}' | bash .claude/hooks/guard-git.sh; echo $?   # 2 en cualquier rama
   hook="$PWD/.claude/hooks/guard-git.sh"; t=$(mktemp -d); git init -q -b main "$t"
   (cd "$t" && echo '{"tool_input":{"command":"git commit -m x"}}' | bash "$hook"); echo $?; rm -rf "$t"   # 2: bloquea en main
   bash .claude/hooks/session-start.sh --indice; echo $?   # 0; sin pasos en curso ni decisiones no imprime nada
   ```
   El repo temporal de la última prueba se crea con la rama principal del paso 4 (`-b main` o la que corresponda).
7. **Cerrar.**
   - Proponer el commit en `chore/agent-workflow` con los archivos de la tabla "Qué se copia" y el mensaje "chore: Agrega metodología agent-workflow" (la regla de commits del `CLAUDE.md` instalado ya rige). Esperar la respuesta del usuario. Si el repo ya tenía archivos y `.gitattributes` es nuevo, incluir `git add --renormalize .` para normalizar los finales de línea.
   - Avisar que hasta que se commitee, el hook de inicio de sesión va a mostrar estos cambios como "señales de otra sesión".
   - Pedirle que abra el repo en Claude Code y lo acepte como confiable para que corran los hooks.
   - Avisar que `guard-git.sh` falla cerrado (si el script falta o se cuelga, los comandos de git se bloquean) solo desde Claude Code 2.1.295: mostrar `claude --version` y, si es anterior, decir que ahí un hook roto deja pasar los comandos.
   - El merge a `main` sigue las reglas de git del `CLAUDE.md` instalado.

## Errores comunes

| Error | Corrección |
|---|---|
| Sobrescribir un `CLAUDE.md` o `settings.json` existente | Combinar como indica el paso 2 |
| Inventar descripciones, comandos, autores o rutas de ejemplo | Sacarlos del repo o preguntar |
| Dejar datos sin completar o filas de ejemplo | Correr la verificación del paso 6 |
| Hooks con finales de línea CRLF: bash falla en Windows | Comprobar `.gitattributes` y convertir a LF |
| Editar en `main` | Crear la rama `chore/agent-workflow` en el paso 1 |
