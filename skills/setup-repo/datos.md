# Datos que completa setup-repo

Se lee en el paso 1 (qué averiguar) y en el paso 3 (cómo escribirlo). Cada dato reemplaza un texto entre `< >` de la plantilla.

La columna "Paso 2" dice cómo llega cada dato al usuario:

- **Se muestra**: va en "Lo que encontré". Lo que el usuario no corrige queda confirmado.
- **Se pregunta**: va como pregunta numerada. "Recomendada" es la respuesta que va primero y la que acepta un "dale". "Abierta" quiere decir que no tiene recomendada.

Lo que el repo configura pero no escribe (cómo se instalan las dependencias, un linter o un formateador que figura entre las dependencias sin un script ni un hook que lo corra) se propone con el comando habitual de esa herramienta y se marca "propuesto: no está escrito en el repo". Si la herramienta hace más de una cosa de la lista (`ruff` revisa y formatea), se propone un comando por cada una. Un comando propuesto que el usuario confirma cuenta como que el proyecto lo tiene.

Si `CLAUDE.md` ya existía, los datos de una sección se escriben solo si esa sección o sus reglas se agregan. Cuando eso depende de una respuesta, se muestran o se preguntan condicionados: ver "`CLAUDE.md`" en `existentes.md`.

## En `CLAUDE.md`

| Dato | De dónde sale | Paso 2 | Cómo se escribe |
|---|---|---|---|
| Descripción del proyecto | `README.md`: una propuesta de una o dos líneas, qué es y para quién | Se pregunta. Recomendada: la propuesta. Sin `README.md`: abierta | En la línea 3, en lugar del texto entre `< >`. Si `CLAUDE.md` ya existía, no se pregunta ni se escribe: ese archivo ya tiene su encabezado |
| Autores | `git log --all --format='%an' \| sort -u`. Sin commits: `git config user.name` | Se pregunta, por cada autor: su usuario de GitHub (abierta: es un dato de una persona, no se deduce de la sesión de `gh` ni del remoto) y su nombre de pila (recomendada: la primera palabra del nombre, con mayúscula inicial) | Una fila por autor: `` `usuario`, `Nombre como figura en git log` `` en la primera columna y el nombre de pila en la segunda. Las filas de ejemplo que sobren se borran; la fila "Cualquier otro" queda |
| Remoto | `git remote get-url origin`, sin el host ni el `.git` final | Con remoto: se muestra. Sin remoto: se pregunta qué `usuario/repo` va a tener (abierta) | En la línea "Remoto" de "Git". Sin remoto, la primera oración queda "Remoto: todavía no hay; va a ser `origin` en GitHub (`usuario/repo`)." o, si no se sabe el nombre, "Remoto: todavía no hay. Cuando exista, se anota acá." Si el host no es GitHub: cambiar "en GitHub" por el host y preguntar (abierta) con qué comando se abre ahí un pull request, en lugar de `gh pr create` |
| Cómo entra una rama a la principal | El remoto y, si es de GitHub, `gh repo view --json isPrivate,viewerPermission` y las últimas integraciones (`gh pr list --state merged --limit 5`); sin `gh`, alcanza con el remoto | Con remoto en GitHub: se muestra que entra por pull request y lo mergea una persona. Sin remoto, o en otro host sin un comando para abrir pull requests: se muestra que se integra desde acá, con el sí de la persona. Si el equipo tiene escrito que integra sin pull request: se pregunta. Recomendada: pull request, porque es donde corre la integración continua y donde se mira el cambio antes de que llegue a todos | Por pull request: queda como en la plantilla. Desde acá: ver "Sin pull request", abajo |
| Rama principal | `GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never git ls-remote --symref origin HEAD`: la rama de la línea `ref: refs/heads/<rama>`. Si no hay remoto, da error o no trae esa línea: la rama local `main`; si no existe, `master`; si tampoco, la rama actual | Si salió del remoto, o de una rama local `main` o `master`: se muestra, con el error del remoto si existe y no respondió. Si salió de la rama actual: se pregunta. Recomendada: la actual | Si no es `main`: cambiar `MAIN=main` en los tres hooks, y `main` por esa rama en el texto que vino de la plantilla (`grep -n 'main' CLAUDE.md docs/estado.md`) |
| Comandos: instalar dependencias, tests, lint, formato, chequeo de tipos, levantar el entorno | Los scripts del proyecto (`package.json`, `Makefile`, `pyproject.toml`), las instrucciones de `README.md` y los comandos de los hooks que ya tenga `.claude/settings.json`, escritos como se corren (`npm test`, `npm run lint`) | Se pregunta: confirmar la lista entera, que dice "no tiene" donde no se encontró nada. Recomendada: la lista. Además, por cada uno de tests, lint y chequeo de tipos que el proyecto no tenga, se pregunta qué hacer con su mención. Recomendada: sacarla hasta que exista. La otra opción: dejarla como objetivo | En el bloque de "Herramientas y comandos", una línea por comando. El de instalar dependencias va también en la oración "La primera vez en cada máquina"; si el proyecto no tiene ninguno, esa oración se borra. La línea de un comando que no existe se borra. En `<lint y formato>` van los que existan, cada uno en su línea. La línea de `check-docs.sh` queda. Sacar una mención es quitar su nombre de "tests, lint y chequeo de tipos" (en "Git") y de "tests, lint, chequeo de tipos y `check-docs.sh`" (en "Verificación"), acomodando la coma y la "y" |
| Un solo test | El comando del runner con `<archivo>` como argumento (`npx vitest run <archivo>`) | No va al paso 2 | `<archivo>` queda así, sin completar |
| `.env` | `ls -a`: si existe `.env.example` (sin leerlo) o un script que lo genere | Se pregunta si el proyecto usa un `.env` y con qué comando se crea. Recomendada: con `.env.example`, "sí, con `cp .env.example .env`"; con un script, ese script; sin ninguno de los dos, "no usa" | Con `.env`: el comando reemplaza `<script que crea el .env con secretos al azar>`. Sin `.env`: en "La primera vez..." se borran " y `<script que crea el .env con secretos al azar>`" y la oración "El `.env` no se sube.", y en "Inicio de sesión", " y su `.env`" |
| Entorno local | El comando que levanta el proyecto, si hay uno | Va en la lista de comandos | Sin entorno que levantar: se borra su línea del bloque y, en "Inicio de sesión", ", y dos entornos levantados a la vez chocan por los puertos" |
| Lenguaje del bloque de comandos | `uname -s`: si empieza con `MINGW` o `MSYS`, `powershell`; si no, `bash` | Se pregunta qué terminal usa el equipo. Recomendada: la detectada | En la línea que abre el bloque de código |
| Línea opcional de `--squash` | No sale del repo | Se pregunta si al integrar se juntan los commits en uno. Recomendada: no, así se conservan los commits chicos de cada rama | Si no: se borra la línea. Si sí: queda el texto sin "Opcional:", sin los `< >` y sin la frase final "Si no lo querés...", empezando con mayúscula |
| Reglas `deny` de este proyecto | Los nombres de los archivos ignorados, sin abrirlos (`git ls-files --others --ignored --exclude-standard --directory`): los que por el nombre guardan claves o datos reales. Y los comandos que publican, despliegan o borran datos (`package.json`, `Makefile`, los workflows, `README.md`) | Se pregunta, con la lista de reglas y qué frena cada una. Recomendada: sumarlas. Si no se encontró nada: se pregunta qué comando de este proyecto no se puede deshacer (abierta) | En `permissions.deny` de `.claude/settings.json`: `Read(/<ruta>)` por archivo y `Bash(<comando>*)` por comando (`Bash(npm publish*)`). Una regla de `Bash` mira solo el texto: si el comando se corre de dos maneras (`npm run deploy`, `./deploy.sh`), van las dos |
| Lista de plugins | Las claves de `enabledPlugins` del `.claude/settings.json` ya combinado | No va al paso 2 | Cada clave completa (`superpowers@claude-plugins-official`) entre comillas invertidas. Una sola: "activa el plugin común `x`". Varias: separadas por coma y con "y" antes de la última |

### Sin pull request

Cuando una rama se integra desde acá, en "Git" y en "Superpowers" de `CLAUDE.md` se reemplazan estos textos, y nada más:

| Dice | Queda |
|---|---|
| "sus commits y su pull request, por separado" | "sus commits y su merge a `main`, por separado" |
| "la rama se revisa y entra a `main` por pull request: ..." hasta "cómo deshacerlo." | "la rama se revisa y después se integra a `main`, sin pull request: se trae `main` a la rama, se corren los chequeos sobre ese resultado y, con el sí de la persona, `main` avanza a ese mismo commit y se publica." |
| La línea "El merge lo hace la persona, ..." | Se borra |
| "el pull request se integra con "Squash and merge"" (si se eligió) | "el merge a `main` se hace con `git merge --squash`" |
| "Se publican las ramas de trabajo; `main` avanza solo por pull request." | "Se publican las ramas de trabajo y `main` después del merge." |
| "se sigue "Git": pull request, sin merge local." | "se sigue "Git": merge local a `main`, sin pull request." |

## En `docs/`

| Dato | De dónde sale | Paso 2 | Cómo se escribe |
|---|---|---|---|
| Filas de ejemplo | Son las filas con texto entre `< >` de `docs/estado.md` y `docs/decisiones.md` | No va al paso 2 | Se borran. Las tablas quedan con el encabezado y sin filas |
| `docs/especificacion.md` | Es el esqueleto de la plantilla | No va al paso 2 | Queda como se copió: su texto explica qué va en cada sección y el contenido lo escribe el equipo |
