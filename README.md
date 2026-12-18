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

| Skill | When to use it |
|---|---|
| `/agent-workflow:setup-repo` | Set up a new or existing repository with the methodology |

## What `setup-repo` installs

The template lives in [skills/setup-repo/template/](skills/setup-repo/template/). Its content is written in Spanish.

- **`CLAUDE.md`** (stored as `CLAUDE.md.template`): the project rules. It covers the source of truth, project status, decisions, session start, how to work (announcing the size of the task, questions, when to stop, simplicity, surgical changes, root causes, delegation), git, working alongside `superpowers` and verification with evidence (PASS, FAIL or NOT RUN).
- **`docs/`**: the documentation map (`README.md`); a specification skeleton (`especificacion.md`) with a domain glossary and acceptance criteria `CA-xx`; the project status (`estado.md`, with what was discarded and shortcuts `A-xx`); and the technical decisions (`decisiones.md`, `DEC-xx`), only for those that are hard to reverse, surprising without context and the result of a real trade-off.
- **`.claude/hooks/session-start.sh`**: when a session starts, resumes or is cleared (not after compaction), it runs `git fetch origin` and puts the branch, how far behind `origin/main` it is, uncommitted changes, worktrees and signs of another session into the context. It never pulls.
- **`.claude/hooks/guard-git.sh`**: blocks `git commit` on `main`, except to finish a merge with conflicts. On any branch, it blocks skipping the project's git hooks: `--no-verify` (and `-n` on commit) and setting `core.hooksPath`.
- **`.claude/settings.json`**: denies `git push --force`, `git branch -D` and reading `.env` files (including `.env.example`) and `~/.ssh`, registers the hooks and enables the `superpowers` plugin.
- **`.gitattributes`**: normalizes line endings. `.sh` files always use LF so bash can run them on Windows.

## Repository layout

```text
.claude-plugin/
  plugin.json         plugin manifest
  marketplace.json    lets you install it from this repository
skills/
  setup-repo/
    SKILL.md
    template/         files copied into the target repository
```

## Adding a skill

1. Create `skills/<name>/SKILL.md`. The name is lowercase with hyphens and starts with a verb when possible (like `setup-repo`).
2. In the frontmatter, the `description` says only when to use the skill ("Use when..."), not the steps it follows.
3. Add it to the skills table in this README and bump the version in `plugin.json` and `marketplace.json`.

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

| Skill | Cuándo se usa |
|---|---|
| `/agent-workflow:setup-repo` | Preparar un repo nuevo o existente con la metodología |

## Qué instala `setup-repo`

La plantilla está en [skills/setup-repo/template/](skills/setup-repo/template/):

- **`CLAUDE.md`** (guardado como `CLAUDE.md.template`): las reglas del proyecto. Cubre la fuente de verdad, el estado, las decisiones, el inicio de sesión, cómo trabajar (anunciar el tamaño del trabajo, preguntar, cuándo frenar, simplicidad, cambios quirúrgicos, causa raíz, delegación), git, la convivencia con `superpowers` y la verificación con evidencia (PASS, FAIL o NO CORRIDO).
- **`docs/`**: el mapa de la documentación (`README.md`); un esqueleto de especificación (`especificacion.md`) con glosario del dominio y criterios de aceptación `CA-xx`; el estado del proyecto (`estado.md`, con lo descartado y los atajos `A-xx`); y las decisiones técnicas (`decisiones.md`, `DEC-xx`), solo las difíciles de revertir, sorprendentes sin contexto y con alternativas reales.
- **`.claude/hooks/session-start.sh`**: al abrir, retomar o limpiar la sesión (no después de una compactación) hace `git fetch origin` y deja en el contexto la rama, el atraso respecto de `origin/main`, los cambios sin commitear, los worktrees y las señales de otra sesión. Nunca hace pull.
- **`.claude/hooks/guard-git.sh`**: bloquea `git commit` en `main`, salvo para terminar un merge con conflictos. En cualquier rama, bloquea saltearse los hooks de git del proyecto: `--no-verify` (y `-n` en commit) y cambiar `core.hooksPath`.
- **`.claude/settings.json`**: deniega `git push --force`, `git branch -D` y leer los `.env` (también `.env.example`) y `~/.ssh`, registra los hooks y activa el plugin `superpowers`.
- **`.gitattributes`**: normaliza los finales de línea. Los `.sh` siempre van con LF para que bash los corra en Windows.

## Estructura del repo

```text
.claude-plugin/
  plugin.json         manifiesto del plugin
  marketplace.json    permite instalarlo desde este repo
skills/
  setup-repo/
    SKILL.md
    template/         archivos que se copian al repo destino
```

## Agregar una skill

1. Crear `skills/<nombre>/SKILL.md`. El nombre va en minúsculas con guiones y empieza con un verbo cuando se puede (como `setup-repo`).
2. En el frontmatter, la `description` dice solo cuándo usarla ("Use when..."), no qué pasos sigue.
3. Sumarla a la tabla de skills de este README y subir la versión en `plugin.json` y `marketplace.json`.

## Licencia

[MIT](LICENSE)
