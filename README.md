# agent-workflow

> 🇪🇸 **¿Preferís leerlo en español?** La versión en español está más abajo: [ir a la versión en español](#versión-en-español).

A Claude Code plugin with our way of building software with AI agents: how to set up a repository and how to work in it.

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

| Skill | What it does | When to use it | It is working if |
|---|---|---|---|
| `/agent-workflow:setup-repo` | Installs the methodology in a repository: it looks first, asks everything in one round, then copies what is missing and merges what is already there | Once per repository, new or existing. Not to update a repository that already has it: that is not covered yet | Nothing is written before you answer its questions, no file you already had loses a line, and its verification ends with `0 FAIL` |

`setup-repo` runs only when you type it: Claude does not start it on its own.

## What `setup-repo` installs

The template lives in [skills/setup-repo/template/](skills/setup-repo/template/). Its content is written in Spanish.

- **`CLAUDE.md`** (stored as `CLAUDE.md.template`): the project rules. It covers the source of truth, project status, decisions, session start, how to write in `docs/`, how to work (announcing the size of the task, checking the real code before acting, questions, when to stop, root causes, checking what subagents report, turning repeated corrections into rules), git, working alongside `superpowers` and verification with evidence (PASS, FAIL or NOT RUN; anything opened during the work ends confirmed, ruled out with a reason, or pending). Its list of commands includes `check-docs.sh`.
- **`docs/`**: the documentation map (`README.md`); a specification skeleton (`especificacion.md`) with a domain glossary and acceptance criteria `CA-xx`; the project status (`estado.md`, with what was discarded and shortcuts `A-xx`); and the technical decisions (`decisiones.md`, `DEC-xx`), only for those that are hard to reverse, surprising without context and the result of a real trade-off.
- **`.claude/hooks/session-start.sh`**: when a session starts, resumes or is cleared, it runs `git fetch origin` and puts into the context the branch, how far behind `origin/main` it is, uncommitted changes, worktrees, signs of another session and an index of the work: the steps in progress from `estado.md` and the last five decisions still in force. After compaction it prints only that index, with no fetch. It never pulls, and it keeps its output under Claude Code's 10,000-character limit for hooks.
- **`.claude/hooks/guard-git.sh`**: blocks `git commit` on `main`, except to finish a merge with conflicts. On any branch, it blocks skipping the project's git hooks: `--no-verify` (and `-n` on commit) and setting `core.hooksPath`. It runs only for git commands and fails closed: if the script is missing or hangs, git commands are blocked instead of let through (needs Claude Code 2.1.295 or later).
- **`.claude/settings.json`**: denies `git push --force`, `git branch -D` and reading `.env` files (including `.env.example`) and `~/.ssh`; makes Claude Code ask the person before `git reset --hard`, `git clean`, `git checkout -- <path>` and `git restore`, which discard uncommitted work; registers the hooks and enables the `superpowers` plugin.
- **`.claude/agent-workflow/check-docs.sh`**: a command that `CLAUDE.md` lists among the checks to run before calling a task done. It fails when the index in `docs/README.md` no longer matches the files of `docs/`, the sections of the specification or the top-level folders of the code, and when a row of `estado.md` or `decisiones.md` lacks its code or its date. Each message says where the problem is and what to write.
- **`.claude/agent-workflow/CLAUDE.md.base`** and **`version`**: an untouched copy of the `CLAUDE.md` template as it was installed, and its version. They are there so a later version of the template can be merged without losing what the team wrote. The update itself is not built yet.
- **`.gitattributes`**: normalizes line endings. `.sh` files always use LF so bash can run them on Windows.

The skill does the mechanical part with two scripts: `copiar.sh` lists what the repository lacks and copies it without overwriting anything, and `verificar.sh` checks the result (nothing left to fill in, hooks, settings, `docs/`, and that no line that was already committed was lost).

## Repository layout

```text
.claude-plugin/
  plugin.json         plugin manifest
  marketplace.json    lets you install it from this repository
skills/
  setup-repo/
    SKILL.md            the steps
    datos.md            what to find out in the repository and how to write it
    existentes.md       what to do when the repository already has files
    recomendaciones.md  optional plugins and hooks it suggests
    copiar.sh           lists what is missing and copies without overwriting
    verificar.sh        checks an installation
    template/           files copied into the target repository
tests/                  behavior tests for the hooks and scripts
```

The tests are bash scripts: `bash tests/<name>.test.sh` (on Windows, from Git Bash).

## Adding a skill

1. Create `skills/<name>/SKILL.md`. The name is lowercase with hyphens and starts with a verb when possible (like `setup-repo`).
2. In the frontmatter, the `description` of a skill that Claude can start on its own says only when to use it ("Use when..."), not the steps it follows. A skill that only the user runs (`disable-model-invocation: true`) says what it does instead.
3. Add it to the skills table in this README and bump the version in `plugin.json`, `marketplace.json` and `skills/setup-repo/template/.claude/agent-workflow/version` (`bash tests/plantilla.test.sh` fails if they differ).

## License

[MIT](LICENSE)

---

# Versión en español

Plugin de Claude Code con nuestra forma de desarrollar software con agentes: cómo se prepara un repo y cómo se trabaja en él.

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

| Skill | Qué hace | Cuándo se usa | Está funcionando si |
|---|---|---|---|
| `/agent-workflow:setup-repo` | Instala la metodología en un repo: primero mira, pregunta todo en una sola ronda y después copia lo que falta y combina lo que ya existe | Una vez por repo, nuevo o existente. No sirve para actualizar un repo que ya la tiene: eso todavía no está cubierto | No se escribe nada antes de que respondas sus preguntas, ningún archivo que ya tenías pierde una línea y su verificación termina con `0 FAIL` |

`setup-repo` corre solo cuando la escribís: Claude no la dispara por su cuenta.

## Qué instala `setup-repo`

La plantilla está en [skills/setup-repo/template/](skills/setup-repo/template/):

- **`CLAUDE.md`** (guardado como `CLAUDE.md.template`): las reglas del proyecto. Cubre la fuente de verdad, el estado, las decisiones, el inicio de sesión, cómo se escribe en `docs/`, cómo trabajar (anunciar el tamaño del trabajo, mirar el código real antes de actuar, preguntar, cuándo frenar, causa raíz, verificar lo que reporta un subagente, convertir en regla lo que se corrige dos veces), git, la convivencia con `superpowers` y la verificación con evidencia (PASS, FAIL o NO CORRIDO; lo que se abre durante el trabajo termina confirmado, descartado con su razón o pendiente). Su lista de comandos incluye `check-docs.sh`.
- **`docs/`**: el mapa de la documentación (`README.md`); un esqueleto de especificación (`especificacion.md`) con glosario del dominio y criterios de aceptación `CA-xx`; el estado del proyecto (`estado.md`, con lo descartado y los atajos `A-xx`); y las decisiones técnicas (`decisiones.md`, `DEC-xx`), solo las difíciles de revertir, sorprendentes sin contexto y con alternativas reales.
- **`.claude/hooks/session-start.sh`**: al abrir, retomar o limpiar la sesión hace `git fetch origin` y deja en el contexto la rama, el atraso respecto de `origin/main`, los cambios sin commitear, los worktrees, las señales de otra sesión y un índice del trabajo: los pasos en curso de `estado.md` y las últimas cinco decisiones vigentes. Después de una compactación imprime solo ese índice, sin fetch. Nunca hace pull, y mantiene su salida dentro del límite de 10.000 caracteres que Claude Code les pone a los hooks.
- **`.claude/hooks/guard-git.sh`**: bloquea `git commit` en `main`, salvo para terminar un merge con conflictos. En cualquier rama, bloquea saltearse los hooks de git del proyecto: `--no-verify` (y `-n` en commit) y cambiar `core.hooksPath`. Corre solo con comandos de git y falla cerrado: si el script falta o se cuelga, los comandos de git se bloquean en vez de pasar (requiere Claude Code 2.1.295 o posterior).
- **`.claude/settings.json`**: deniega `git push --force`, `git branch -D` y leer los `.env` (también `.env.example`) y `~/.ssh`; hace que Claude Code le pida confirmación a la persona antes de `git reset --hard`, `git clean`, `git checkout -- <ruta>` y `git restore`, que descartan trabajo sin commitear; registra los hooks y activa el plugin `superpowers`.
- **`.claude/agent-workflow/check-docs.sh`**: un comando que `CLAUDE.md` lista entre los chequeos que se corren antes de dar un trabajo por terminado. Falla cuando el índice de `docs/README.md` ya no coincide con los archivos de `docs/`, las secciones de la especificación o las carpetas de primer nivel del código, y cuando una fila de `estado.md` o de `decisiones.md` no tiene su código o su fecha. Cada mensaje dice dónde está el problema y qué escribir.
- **`.claude/agent-workflow/CLAUDE.md.base`** y **`version`**: una copia sin tocar de la plantilla de `CLAUDE.md` tal como se instaló, y su versión. Sirven para que una versión nueva de la plantilla se pueda combinar sin perder lo que escribió el equipo. La actualización en sí todavía no está hecha.
- **`.gitattributes`**: normaliza los finales de línea. Los `.sh` siempre van con LF para que bash los corra en Windows.

La skill hace la parte mecánica con dos scripts: `copiar.sh` lista lo que le falta al repo y lo copia sin pisar nada, y `verificar.sh` comprueba el resultado (que no queden datos por completar, los hooks, la configuración, `docs/`, y que no se haya perdido ninguna línea que ya estaba commiteada).

## Estructura del repo

```text
.claude-plugin/
  plugin.json         manifiesto del plugin
  marketplace.json    permite instalarlo desde este repo
skills/
  setup-repo/
    SKILL.md            los pasos
    datos.md            qué averiguar en el repo y cómo escribirlo
    existentes.md       qué hacer cuando el repo ya tiene archivos
    recomendaciones.md  plugins y hooks opcionales que sugiere
    copiar.sh           lista lo que falta y copia sin pisar
    verificar.sh        comprueba una instalación
    template/           archivos que se copian al repo destino
tests/                  pruebas de comportamiento de los hooks y los scripts
```

Las pruebas son scripts de bash: `bash tests/<nombre>.test.sh` (en Windows, desde Git Bash).

## Agregar una skill

1. Crear `skills/<nombre>/SKILL.md`. El nombre va en minúsculas con guiones y empieza con un verbo cuando se puede (como `setup-repo`).
2. En el frontmatter, la `description` de una skill que Claude puede disparar por su cuenta dice solo cuándo usarla ("Use when..."), no qué pasos sigue. La de una skill que solo corre el usuario (`disable-model-invocation: true`) dice qué hace.
3. Sumarla a la tabla de skills de este README y subir la versión en `plugin.json`, `marketplace.json` y `skills/setup-repo/template/.claude/agent-workflow/version` (`bash tests/plantilla.test.sh` falla si no coinciden).

## Licencia

[MIT](LICENSE)
