# agent-workflow

Plugin de Claude Code con nuestra forma de desarrollar software con agentes: cómo se prepara un repo, cómo se trabaja en él y, más adelante, patrones de arquitectura y prácticas de testing.

## Instalación

```text
/plugin marketplace add <usuario>/agent-workflow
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

- **`CLAUDE.md`** (guardado como `CLAUDE.md.template`): las reglas del proyecto. Cubre la fuente de verdad, el estado, las decisiones, el inicio de sesión, git y la verificación.
- **`docs/`**: el mapa de la documentación (`README.md`), el estado del proyecto (`estado.md`, atajos `A-xx`) y las decisiones técnicas (`decisiones.md`, `DEC-xx`).
- **`.claude/hooks/session-start.sh`**: al abrir la sesión hace `git fetch origin` y deja en el contexto la rama, el atraso respecto de `origin/main`, los cambios sin commitear, los worktrees y las señales de otra sesión. Nunca hace pull.
- **`.claude/hooks/guard-git.sh`**: bloquea `git commit` en `main`, salvo para terminar un merge con conflictos.
- **`.claude/settings.json`**: deniega `git push --force` y `git branch -D`, registra los hooks y activa el plugin `superpowers`.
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

1. Crear `skills/<nombre>/SKILL.md`. El nombre va en minúsculas con guiones y empieza con un verbo cuando se puede (`setup-repo`, `writing-tests`).
2. En el frontmatter, la `description` dice solo cuándo usarla ("Use when..."), no qué pasos sigue.
3. Sumarla a la tabla de skills de este README y subir la versión en `plugin.json` y `marketplace.json`.
