# agent-workflow

> 🇪🇸 **¿Preferís leerlo en español?** La versión en español está más abajo: [ir a la versión en español](#versión-en-español).

A Claude Code plugin with our way of building software with AI agents. It covers the whole path of a piece of work: setting up the repository, understanding the business, writing the specification, building with the test first, reviewing, merging, handing unfinished work over and looking back at what to improve.

## Installation

```text
/plugin marketplace add salvanya/agent-workflow
/plugin install agent-workflow@agent-workflow
```

To try it from a local copy without installing it:

```bash
claude --plugin-dir "<path to this folder>"
```

## Skills

You start `setup-repo` by typing it. Claude starts the others when the moment comes, and you can also ask for them in your own words ("review this branch", "write down how we release"). The ones that write a proposal, a document or a design show it and wait for your answer first. Each skill does its own part and stops there: `write-spec` does not start building, and `test-first` does not review or merge.

| Skill | What it does | When to use it | It is working if |
|---|---|---|---|
| `/agent-workflow:setup-repo` | Installs the methodology in a repository, or updates it. It looks first, asks everything in one round, then copies what is missing and merges what is already there | Once per repository, and again after updating the plugin | Nothing is written before you answer, no line of yours is lost, and its verification ends with `0 FAIL` |
| `agent-workflow:model-domain` | Puts in order what the business said, in `docs/modelo.md`: facts, words with more than one meaning, contexts, and rules with the data each one spans and who confirmed it | Before the specification, when a request brings rules that span several pieces of data or words two people use differently. Not for simple create, update and delete work | Every row says where it comes from, and what nobody confirmed is marked `(inferido)` with who to ask |
| `agent-workflow:write-spec` | Turns a request into steps of `docs/especificacion.md` that can each be shown working, with acceptance criteria (`CA-xx`). It asks only what is yours to decide | Before building something the specification does not describe yet. Not for a bug, a refactor or deciding how to build | Each criterion says what would show it false, and what you did not know is listed as an open question |
| `agent-workflow:weigh-decision` | Quotes what the project already decided, discarded and measured, and has a subagent that does not see the conversation build the best case against the option on the table | Before a decision that is hard to reverse: a database, a framework, an architecture, a data model. Not for a choice that is cheap to undo | The strongest objection is shown even if the recommendation stands, and nothing is recorded before you answer |
| `agent-workflow:run-spike` | Answers a design question with throwaway code in its own folder and `exp/` branch, with the question and the criterion committed before the code | When talking or reading cannot settle it: is it fast enough, does this approach work. Not for building the feature | The answer comes with a measured number, and your work branch shows only new rows in `docs/` |
| `agent-workflow:design-ports` | Decides whether the work needs ports and adapters (hexagonal architecture), shows the design and, with your yes, writes the rule in `docs/arquitectura.md` with a script that checks the imports, and builds one slice | When logic depends on a remote service, a database or a queue, or is mixed with HTTP or storage code. Not for simple CRUD, a script or a prototype | Every port says what it runs with in production and in the tests, and `capas.sh comprobar` finds no problems |
| `agent-workflow:contract-first` | Decides whether the work needs a contract between a provider and its consumers and, with your yes, commits it alone before the code (OpenAPI, JSON Schema, Protocol Buffers) and builds each side against that file | When a change touches the data that two separately deployed programs exchange, or the mocks no longer match what is really sent. Not for calls inside one deployable | Each side has a test against the same file, and a change that would break a consumer is split in two |
| `agent-workflow:test-first` | Builds a behaviour or fixes a bug one test at a time, and a script keeps the evidence of each red and green. For large work it first writes a few acceptance tests for you to review | When code whose behaviour can be tested is about to be written or changed. Not for configuration, throwaway code, a rename or documentation | The report has one row per cycle with the failure seen, and no test changed between its red and its green |
| `agent-workflow:review-branch` | Has a subagent that did not see the conversation review the branch against its criteria, its scope, the project's rules, bugs and security; another one tries to refute what would reject it | When the work on a branch is done, before merging. Not for a pull request by number, a single file or a security audit of the repository | Each finding has its line and its evidence, and the verdict stops counting after a new commit |
| `agent-workflow:merge-branch` | Brings the main branch in, runs the checks and, on GitHub, opens a pull request that you merge. Without GitHub it asks you once and then moves the main branch to that same commit | When a branch is finished and reviewed. Not to merge a pull request that is already open | Claude never merges the pull request, and an unreviewed branch is not published |
| `agent-workflow:write-handoff` | Writes `HANDOFF.md`, which git ignores: the goal, what works and what is broken (checked at that moment), what was tried and why it failed, and the next steps | When you stop halfway and will go on later or in a fresh session. Not for the report of finished work | A session that reads only that file does not retry what failed, and tells you what it understood before changing anything |
| `agent-workflow:write-runbook` | Writes a process the team repeats in `docs/runbooks/<name>.md`, starting from the last time it was really done, and tests the document with a subagent that reads nothing else | When the same multi-step job was done by hand for the second time. Not for doing the process or automating it | Each step says how to see that it worked and what to do if it did not |
| `agent-workflow:run-retro` | Looks at finished work and proposes changes to what surrounds the agent (a check, a line in `CLAUDE.md`, a document), each with its evidence and exact text. It writes only what you approve | When a piece of work is done or went wrong, or you corrected the same thing more than once. Not to review code or fix the bug itself | A new check was seen failing before it was committed, and product bugs go in their own list |

## What `setup-repo` installs

The template lives in [skills/setup-repo/template/](skills/setup-repo/template/). Its content is written in Spanish.

- **`CLAUDE.md`** (stored as `CLAUDE.md.template`): the project rules: where the truth lives, how a session starts, how to work, when to stop and ask, git with pull requests, and verification with evidence (PASS, FAIL or NOT RUN). It leaves out what a current model already does on its own, and most rules say why they are there. What cannot be undone (a forced push, deleting an unmerged branch, throwing away uncommitted work) is a written rule: Claude asks you first, showing the exact command.
- **`docs/`**: the documentation map (`README.md`), a specification skeleton (`especificacion.md`), the project status (`estado.md`) and the technical decisions that are hard to reverse (`decisiones.md`).
- **`.claude/hooks/session-start.sh`**: at the start of a session it runs `git fetch origin` and puts into the context where the clone stands, signs of another session, a `HANDOFF.md` that is waiting, the steps in progress and the last five decisions in force. After compaction it prints only the last two. It never pulls.
- **`.claude/hooks/guard-git.sh`**: blocks `git commit` on `main`, except to finish a merge, and skipping the project's git hooks (`--no-verify`, `core.hooksPath`). It runs only for git commands, from Bash or PowerShell, and fails closed: if the script is missing or hangs, git commands are blocked (needs Claude Code 2.1.295 or later).
- **`.claude/settings.json`**: registers the hooks and denies reading `~/.ssh`. It denies no command and asks for none.
- **`.claude/agent-workflow/`**: `check-docs.sh`, which fails when the index of `docs/` or a row of the status and decision tables is incomplete; and an untouched copy of the `CLAUDE.md` template with its version, so a later version can be merged without losing what the team wrote.
- **`.gitattributes`** and **`.gitignore`**: `.sh` files always use LF so bash can run them on Windows, and what is local stays out of git.

It also offers the pieces for leaving Claude on a long task in the cloud, and installs only the ones you choose: `scripts/check.sh` with every check, a `Stop` hook that sends Claude back to work while it fails (three tries at most), a GitHub Actions workflow, `CODEOWNERS`, a `verify` skill, `REVIEW.md`, and rules that keep Claude from editing its own checks. At the end it lists what only you can set up.

Three scripts do the mechanical part: `copiar.sh` copies what is missing without overwriting, `verificar.sh` checks the result (with `--actualizar`, it tells apart what came from the template and what your team wrote) and `probar-piezas.sh` tries the optional pieces in a clean copy.

Many of these choices come from ["Rethinking Claude Code best practices"](https://claude.dev/blog/rethinking-claude-code-best-practices/) and ["Unhobbling agent harnesses"](https://claude.dev/blog/unhobbling-agent-harnesses/): say what has to be true at the end and why, and keep a fixed order only where it matters.

## Repository layout

```text
.claude-plugin/       plugin manifest, and the marketplace that installs it from here
skills/<name>/
  SKILL.md            what Claude follows
  <script>.sh         the mechanical part; its header documents what it does and its exit codes
  *.md                what only one path of the skill needs, or a subagent reads
skills/setup-repo/
  template/           files copied into the target repository
  piezas/             the files the optional pieces start from
tests/                behavior tests for the hooks and scripts
```

The tests are bash scripts: `bash tests/<name>.test.sh` (on Windows, from Git Bash).

## Adding a skill

1. Create `skills/<name>/SKILL.md`. The name is lowercase with hyphens and starts with a verb when possible (like `setup-repo`).
2. In the frontmatter, the `description` of a skill that Claude can start on its own says only when to use it ("Use when..."), not the steps it follows. A skill that only the user runs (`disable-model-invocation: true`) says what it does instead.
3. Add it to the two skills tables of this README and bump the version in `plugin.json`, `marketplace.json` and `skills/setup-repo/template/.claude/agent-workflow/version` (`bash tests/plantilla.test.sh` fails if they differ).

## License

[MIT](LICENSE)

---

# Versión en español

Plugin de Claude Code con nuestra forma de desarrollar software con agentes. Cubre todo el recorrido de un trabajo: preparar el repo, entender el negocio, escribir la especificación, construir con el test primero, revisar, mergear, traspasar lo que quedó a medias y mirar qué mejorar.

## Instalación

```text
/plugin marketplace add salvanya/agent-workflow
/plugin install agent-workflow@agent-workflow
```

Para probarlo sin instalarlo, desde una copia local:

```bash
claude --plugin-dir "<ruta a esta carpeta>"
```

## Skills

`setup-repo` la corrés vos, escribiéndola. Las demás las dispara Claude cuando llega el momento, y también se las podés pedir con tus palabras ("revisá esta rama", "dejá escrito cómo sacamos una versión"). Las que escriben una propuesta, un documento o un diseño lo muestran y esperan tu respuesta antes. Cada skill hace su parte y termina ahí: `write-spec` no empieza a construir, y `test-first` no revisa ni mergea.

| Skill | Qué hace | Cuándo se usa | Está funcionando si |
|---|---|---|---|
| `/agent-workflow:setup-repo` | Instala la metodología en un repo, o la actualiza. Primero mira, pregunta todo en una sola ronda y después copia lo que falta y combina lo que ya existe | Una vez por repo, y de nuevo después de actualizar el plugin | No se escribe nada antes de que respondas, no se pierde ninguna línea tuya y su verificación termina con `0 FAIL` |
| `agent-workflow:model-domain` | Ordena en `docs/modelo.md` lo que el negocio dijo: hechos, palabras con más de un significado, contextos, y reglas con los datos que abarca cada una y quién la confirmó | Antes de la especificación, cuando un pedido trae reglas que abarcan varios datos o palabras que dos personas usan distinto. No para un alta, baja y modificación simple | Cada fila dice de dónde sale, y lo que nadie confirmó lleva `(inferido)` y a quién preguntarle |
| `agent-workflow:write-spec` | Convierte un pedido en pasos de `docs/especificacion.md` que se pueden mostrar andando, con criterios de aceptación (`CA-xx`). Pregunta solo lo que te toca decidir a vos | Antes de construir algo que la especificación todavía no describe. No para un bug, un refactor ni decidir cómo se construye | Cada criterio dice qué lo mostraría falso, y lo que no sabías figura como pregunta abierta |
| `agent-workflow:weigh-decision` | Cita lo que el proyecto ya decidió, descartó y midió, y un subagente que no ve la conversación arma el mejor caso en contra de la opción que se discute | Antes de una decisión difícil de revertir: una base de datos, un framework, una arquitectura, un modelo de datos. No para una elección barata de deshacer | La objeción más fuerte aparece aunque la recomendación siga igual, y nada se registra antes de tu respuesta |
| `agent-workflow:run-spike` | Responde una pregunta de diseño con código descartable en su carpeta y su rama `exp/`, con la pregunta y el criterio commiteados antes que el código | Cuando no se resuelve charlando ni leyendo: si es lo bastante rápido, si un enfoque funciona. No para construir la funcionalidad | La respuesta llega con un número medido, y tu rama de trabajo muestra solo filas nuevas en `docs/` |
| `agent-workflow:design-ports` | Decide si el trabajo necesita puertos y adaptadores (arquitectura hexagonal), muestra el diseño y, con tu sí, escribe la regla en `docs/arquitectura.md` con un script que comprueba los imports, y construye una rebanada | Cuando la lógica depende de un servicio remoto, una base o una cola, o está mezclada con código de HTTP o de almacenamiento. No para un ABM simple, un script o un prototipo | Cada puerto dice con qué corre en producción y en los tests, y `capas.sh comprobar` no encuentra problemas |
| `agent-workflow:contract-first` | Decide si el trabajo necesita un contrato entre un proveedor y sus consumidores y, con tu sí, lo commitea solo antes que el código (OpenAPI, JSON Schema, Protocol Buffers) y construye cada lado contra ese archivo | Cuando un cambio toca los datos que se pasan dos programas que se despliegan por separado, o los mocks ya no coinciden con lo que se manda de verdad. No para llamadas adentro de un mismo programa | Cada lado tiene un test contra el mismo archivo, y un cambio que rompería a un consumidor se parte en dos |
| `agent-workflow:test-first` | Construye un comportamiento o arregla un bug de a un test por vez, y un script guarda la evidencia de cada rojo y cada verde. Si el trabajo es grande, primero escribe unos pocos tests de aceptación para que los revises | Cuando se va a escribir o cambiar código cuyo comportamiento se puede probar. No para configuración, código descartable, un cambio de nombre ni documentación | El informe tiene una fila por ciclo con la falla que se vio, y ningún test cambió entre su rojo y su verde |
| `agent-workflow:review-branch` | Un subagente que no vio la conversación revisa la rama contra sus criterios, su alcance, las reglas del proyecto, errores y seguridad; otro intenta refutar lo que la rechazaría | Cuando el trabajo de una rama está terminado, antes de mergear. No para un pull request por número, un solo archivo o una auditoría de seguridad del repo | Cada hallazgo trae su línea y su evidencia, y el veredicto deja de valer después de un commit nuevo |
| `agent-workflow:merge-branch` | Trae la rama principal, corre los chequeos y, en GitHub, abre un pull request que mergeás vos. Sin GitHub te pregunta una vez y mueve la rama principal a ese mismo commit | Cuando una rama está terminada y revisada. No para mergear un pull request que ya está abierto | Claude nunca mergea el pull request, y una rama sin revisar no se publica |
| `agent-workflow:write-handoff` | Escribe `HANDOFF.md`, que git ignora: el objetivo, qué anda y qué está roto (comprobado en ese momento), qué se intentó y por qué falló, y los próximos pasos | Cuando cortás por la mitad y vas a seguir después o en una sesión nueva. No para el reporte de un trabajo terminado | Una sesión que lee solo ese archivo no repite lo que falló, y te cuenta qué entendió antes de cambiar nada |
| `agent-workflow:write-runbook` | Deja escrito un proceso que el equipo repite en `docs/runbooks/<nombre>.md`, a partir de la última vez que se hizo de verdad, y prueba el documento con un subagente que no lee otra cosa | Cuando el mismo trabajo de varios pasos se hizo a mano por segunda vez. No para hacer el proceso ni automatizarlo | Cada paso dice cómo se ve que salió bien y qué hacer si no |
| `agent-workflow:run-retro` | Mira un trabajo terminado y propone cambios a lo que rodea al agente (un chequeo, una línea de `CLAUDE.md`, un documento), cada uno con su evidencia y su texto exacto. Escribe solo lo que aprobás | Cuando un trabajo terminó o salió mal, o corregiste lo mismo más de una vez. No para revisar código ni arreglar el bug | Un chequeo nuevo se vio fallar antes de commitearlo, y los bugs del producto van en su propia lista |

## Qué instala `setup-repo`

La plantilla está en [skills/setup-repo/template/](skills/setup-repo/template/):

- **`CLAUDE.md`** (guardado como `CLAUDE.md.template`): las reglas del proyecto: dónde está la fuente de verdad, cómo empieza una sesión, cómo trabajar, cuándo frenar y preguntar, git con pull requests y la verificación con evidencia (PASS, FAIL o NO CORRIDO). Deja afuera lo que un modelo actual ya hace solo, y la mayoría de las reglas dice por qué está. Lo que no se puede deshacer (un push forzado, borrar una rama sin mergear, tirar trabajo sin commitear) es una regla escrita: Claude te pregunta antes, con el comando exacto.
- **`docs/`**: el mapa de la documentación (`README.md`), un esqueleto de especificación (`especificacion.md`), el estado del proyecto (`estado.md`) y las decisiones técnicas difíciles de revertir (`decisiones.md`).
- **`.claude/hooks/session-start.sh`**: al empezar una sesión hace `git fetch origin` y deja en el contexto cómo está el clon, las señales de otra sesión, si hay un `HANDOFF.md` esperando, los pasos en curso y las últimas cinco decisiones vigentes. Después de una compactación imprime solo las dos últimas cosas. Nunca hace pull.
- **`.claude/hooks/guard-git.sh`**: bloquea `git commit` en `main`, salvo para terminar un merge, y saltearse los hooks de git del proyecto (`--no-verify`, `core.hooksPath`). Corre solo con comandos de git, desde Bash o PowerShell, y falla cerrado: si el script falta o se cuelga, los comandos de git se bloquean (requiere Claude Code 2.1.295 o posterior).
- **`.claude/settings.json`**: registra los hooks y niega leer `~/.ssh`. No deniega ningún comando ni pregunta por ninguno.
- **`.claude/agent-workflow/`**: `check-docs.sh`, que falla cuando el índice de `docs/` o una fila de las tablas de estado y decisiones está incompleto; y una copia sin tocar de la plantilla de `CLAUDE.md` con su versión, para combinar una versión nueva sin perder lo que escribió el equipo.
- **`.gitattributes`** y **`.gitignore`**: los `.sh` siempre van con LF para que bash los corra en Windows, y lo que es local queda fuera de git.

Además ofrece las piezas para dejarle a Claude un trabajo largo en la nube, e instala solo las que elijas: `scripts/check.sh` con todos los chequeos, un hook de cierre (`Stop`) que devuelve a Claude al trabajo mientras ese script falle (tres intentos como mucho), un workflow de GitHub Actions, `CODEOWNERS`, una skill `verify`, `REVIEW.md`, y reglas para que Claude no edite sus propios chequeos. Al final lista lo que solo podés configurar vos.

Tres scripts hacen la parte mecánica: `copiar.sh` copia lo que falta sin pisar nada, `verificar.sh` comprueba el resultado (con `--actualizar`, separa lo que trajo la plantilla de lo que escribió tu equipo) y `probar-piezas.sh` prueba las piezas opcionales en una copia limpia.

Muchas de estas elecciones salen de ["Rethinking Claude Code best practices"](https://claude.dev/blog/rethinking-claude-code-best-practices/) y ["Unhobbling agent harnesses"](https://claude.dev/blog/unhobbling-agent-harnesses/): decir qué tiene que ser cierto al final y por qué, y fijar un orden solo donde importa.

## Estructura del repo

```text
.claude-plugin/       manifiesto del plugin, y el marketplace que lo instala desde acá
skills/<nombre>/
  SKILL.md            lo que sigue Claude
  <script>.sh         la parte mecánica; su encabezado documenta qué hace y sus códigos de salida
  *.md                lo que usa un solo camino de la skill, o lee un subagente
skills/setup-repo/
  template/           archivos que se copian al repo destino
  piezas/             los archivos de los que parten las piezas opcionales
tests/                pruebas de comportamiento de los hooks y los scripts
```

Las pruebas son scripts de bash: `bash tests/<nombre>.test.sh` (en Windows, desde Git Bash).

## Agregar una skill

1. Crear `skills/<nombre>/SKILL.md`. El nombre va en minúsculas con guiones y empieza con un verbo cuando se puede (como `setup-repo`).
2. En el frontmatter, la `description` de una skill que Claude puede disparar por su cuenta dice solo cuándo usarla ("Use when..."), no qué pasos sigue. La de una skill que solo corre el usuario (`disable-model-invocation: true`) dice qué hace.
3. Sumarla a las dos tablas de skills de este README y subir la versión en `plugin.json`, `marketplace.json` y `skills/setup-repo/template/.claude/agent-workflow/version` (`bash tests/plantilla.test.sh` falla si no coinciden).

## Licencia

[MIT](LICENSE)
