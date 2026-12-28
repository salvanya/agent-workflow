---
name: merge-branch
description: Use when a finished branch has to go into the main branch, when the user asks to merge, integrate or land a branch into main or to open the pull request for it, or when a branch was just approved in review and integrating is the next step. Not for merging a pull request that is already open, merging one work branch into another, or finishing a merge that is already in progress.
---

# Integrar una rama

## Qué hace y qué no

Lleva la rama actual hacia la rama base (`main`). Primero la prepara:

1. comprueba con `merge.sh` que el cambio tenga una revisión aprobada, que la rama tenga adentro todo lo de la base y que no haya nada sin commitear;
2. trae la base si avanzó, actualiza `docs/estado.md` y corre los chequeos sobre ese resultado.

Después sigue el camino que dice la línea `camino` de `merge.sh estado`:

- **pull request**, con el remoto en GitHub: publica la rama y abre el pull request con lo que la persona necesita para decidir. El merge lo hace ella en GitHub.
- **directo**, sin remoto o con uno que no es GitHub: hace una sola pregunta de sí o no con el resumen y, con el sí, publica, avanza la base y borra la rama local.

Si "Git" de `CLAUDE.md` dice que las ramas entran por pull request y `camino` dice `directo` (otro host, por ejemplo GitLab), manda `CLAUDE.md`: se prepara la rama igual, se publica con `git push -u` y se abre el pull request con el comando que ahí figure, con el cuerpo del paso 5. Si no figura ninguno, se le pregunta a la persona.

Lo que llega a la base es exactamente lo que se chequeó en la rama. No revisa el código, no arregla hallazgos, no fuerza un push, no mergea un pull request y no borra ramas remotas ni worktrees.

## Cuándo no aplica

Según el código con el que termina `merge.sh estado`:

- 1: no es un repo git. Decirlo y terminar.
- 2: no hay nada que integrar (se está en la rama base, o la rama no tiene commits propios). Decirlo y terminar.
- 3: no se pudo saber la rama base. Preguntarle al usuario cuál es y repetir con `--base <rama>`, que después va también en `publicar` o `integrar`.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash. `merge.sh` se corre solo, sin encadenarle ni filtrarle nada (`;`, `&&`, `|`): el código con el que termina lo muestra la herramienta, y su salida se usa entera.

### 1. Estado

`bash "${CLAUDE_SKILL_DIR}/merge.sh" estado`. Si "Git" de `CLAUDE.md` dice que las ramas se integran sin pull request, con `--directo`, que después va también en `integrar`. La última línea, `listo`, dice qué falta. Según el código:

- 0: está lista. Ir al paso 3.
- 4: hay cambios sin commitear en archivos que git sigue. Si los hizo esta sesión, se commitean en la rama según "Git" de `CLAUDE.md`; si no, se le pregunta al usuario qué hacer con ellos. Repetir este paso.
- 7: la revisión rechazó este cambio. No se integra: decirlo y terminar. Traer la base o cambiar `docs/estado.md` no borra un rechazo.
- 9: a la rama le faltan commits de la base. Ir al paso 2.
- 6: este cambio no tiene una revisión aprobada, o cambió después de la revisión. Llamá al Skill tool con `agent-workflow:review-branch`. Si aprueba, repetir este paso. Si rechaza, no se integra: se sigue lo que dice esa skill.
- 10: no se pudo consultar el remoto, así que no se sabe si la base avanzó. Mostrar la línea `remoto` y terminar. No se integra "solo en este clon" para salir del paso.

Terminado cuando `estado` termina con 0.

### 2. Traer la base

Solo con código 9. En la rama de trabajo: `git merge <ref>`, con la `<ref>` de la línea `falta de la base` (por ejemplo `origin/main`).

- Sin conflictos: volver al paso 1.
- Conflicto en una tabla de `docs/estado.md`: cada fila queda una sola vez. La del paso o el atajo de esta rama, como está en la rama; las demás, como vienen de la base.
- Conflicto en otro archivo: se resuelve solo si del código y de los commits de los dos lados sale qué quiso cada uno. Si no, `git merge --abort` y se le pregunta al usuario.
- Después de resolver: `git add` de los archivos resueltos, `git commit --no-edit` y volver al paso 1.

Resolver un conflicto de código cambia lo que aporta la rama: `estado` va a terminar con 6 y el cambio se revisa de nuevo. Es lo esperado.

Terminado cuando `estado` dice `falta de la base: 0`.

### 3. Estado del proyecto

Si la salida dice `estado.md: no existe`, este paso no corre.

Actualizar `docs/estado.md` en la rama, como va a quedar cuando esté integrada: la fila de la línea `paso` pasa a "hecho", con la fecha de hoy; en "Rama o commit" va el nombre de la base, porque la rama se borra; en "Pendiente" queda solo lo que siga faltando después de integrar. Los atajos, experimentos y descartes de este trabajo van a sus tablas, si no están. Si `paso` dice que ninguna fila nombra la rama y el trabajo era un paso de la tabla, se actualiza esa fila; si no era un paso, la tabla "Pasos" no se toca. Commitear solo ese archivo, con el formato de "Git" de `CLAUDE.md` (por ejemplo `docs: Actualiza el estado del paso 2`) y sin cuerpo: los chequeos corren después, así que el mensaje no dice que se verificó.

Un commit que solo toca `docs/estado.md` no invalida la revisión. Cualquier otro archivo que se cambie acá, sí.

Terminado cuando `estado.md: cambió en esta rama` o se dijo por qué no había nada que actualizar.

### 4. Chequeos

Correr en la rama, como quedó, los chequeos de "Herramientas y comandos" de `CLAUDE.md`: tests, lint, formato en modo de revisión y chequeo de tipos, más `bash .claude/agent-workflow/check-docs.sh` si existe. Instalar dependencias y levantar el entorno no son chequeos. Si no hay `CLAUDE.md` con comandos, los que el proyecto define (`package.json`, `Makefile`, `pyproject.toml`). Se corren aunque la revisión ya los haya corrido: el árbol pudo cambiar al traer la base.

Si alguno da FAIL, no se integra: se informa la falla y se arregla en la rama. Ese arreglo cambia el código, así que el cambio se revisa de nuevo.

Después, `bash "${CLAUDE_SKILL_DIR}/merge.sh" estado` otra vez. Tiene que terminar con 0; si no, volver al paso 1. Anotar `hasta`: es el commit que se va a publicar.

Terminado cuando cada chequeo dio PASS o NO CORRIDO con su motivo, y `estado` terminó con 0 después de correrlos.

### 5. Con pull request: publicar y abrirlo

Solo si `camino` dice `pull request`. No hace falta otra pregunta: la decisión de la persona es el merge, y se toma mirando el pull request.

1. `bash "${CLAUDE_SKILL_DIR}/merge.sh" publicar <hasta>`.
   - 0: seguir.
   - 4, 6, 7, 8, 9 o 10: algo cambió. Volver al paso 1.
   - 13: el remoto rechazó el push. Si la rama remota tiene commits que no están acá, traerlos con `git merge` y volver al paso 1. Si lo rechazó un permiso o una regla, mostrar la salida y terminar. Nunca `--force`.
2. Escribir el cuerpo en un archivo temporal, fuera del repo, con estas partes. Quien lo lee no vio esta conversación:

   ```markdown
   ## Qué cambia y por qué
   <en dos o tres oraciones, con sus criterios CA-xx>

   ## Cómo se probó
   <cada chequeo: comando y PASS | NO CORRIDO (motivo), con las últimas líneas de su salida>
   <lo que se probó corriendo el proyecto, con su salida o captura>
   Revisión: <la línea "revisión">

   ## Decisiones
   <las que se tomaron sin preguntar, con su motivo> | Ninguna

   ## Riesgo
   <qué se rompe si esto está mal y a quién le toca; las marcas de "inferido"; lo que no se verificó>

   ## Cómo deshacerlo
   <revertir el merge, y lo que un revert no deshace: una migración, un dato, algo ya publicado>
   ```

3. `gh pr create --base <base> --head <rama> --title "<el título>" --body-file <archivo>`. El título sigue el formato de los commits. Si ya hay un pull request abierto de esa rama, el push lo actualizó: `gh pr edit --body-file <archivo>`. Si `gh` no está o no tiene sesión, mostrar el cuerpo y la dirección que imprimió `publicar`: lo abre la persona.
4. `gh pr checks` una vez, para decir si la integración continua arrancó. Si después falla un chequeo o alguien comenta, se arregla en la rama, y ese cambio vuelve al paso 1.

```text
Pull request de <rama> a <base>: <dirección>
Chequeos: <locales>; integración continua: <estado, o el proyecto no tiene>
Para decidir el merge: <el riesgo, en una línea>
Después del merge: git switch <base> && git pull --ff-only && git branch -d <rama>
```

Con "Squash and merge", git no reconoce la rama como mergeada y `git branch -d` se niega: la borra la persona. No se corre `gh pr merge` ni se pide el merge automático, aunque todo esté en verde.

Terminado cuando el pull request está abierto y el informe se mostró, o se dijo qué falta para abrirlo.

### 6. Directo: preguntar

Solo si `camino` dice `directo`. Una sola pregunta de sí o no (con AskUserQuestion, si está). Antes, este resumen, armado con la última salida de `estado`:

```text
Integrar <rama> en <base>: <n> commits, <n> archivos, hasta <hasta corto>
Revisión: <la línea "revisión">
Chequeos: <comando>: PASS | NO CORRIDO (<motivo>), uno por línea
Qué va a pasar: push a <remoto> | no hay remoto: queda solo en este clon; <base> avanza a <hasta corto>; se borra la rama local
Un solo commit (squash): "<mensaje>"   (solo si "Git" de CLAUDE.md pide squash)
Sin verificar: <las marcas de "inferido", una por línea> | nada
Queda afuera: <archivos sin seguir de "sin commitear"> | nada
```

- Que el usuario haya pedido integrar no es el sí: recién con el resumen ve qué se publica. Un sí anterior, a otra cosa o a otro commit, tampoco.
- Sí: ir al paso 7. Cualquier otra respuesta: no se integra, la rama queda preparada y se dice cómo retomarlo.
- El sí vale para `hasta`. Si después la rama cambia, se pregunta de nuevo.
- Si nadie puede contestar (una corrida sin persona), terminar con el resumen y decir que falta el sí.

Terminado cuando el usuario contestó.

### 7. Directo: integrar

`bash "${CLAUDE_SKILL_DIR}/merge.sh" integrar <hasta>`. Si "Git" de `CLAUDE.md` dice que el merge a la base se hace con squash: `integrar --squash "<mensaje>" <hasta>`, con el mensaje que se mostró en la pregunta.

- 0: mostrar el informe de abajo.
- 8, 4, 6, 7, 9 o 10: algo cambió después de la pregunta. Volver al paso 1.
- 13: el remoto rechazó el push y no se cambió nada. Si alguien publicó en la base mientras tanto, volver al paso 1. Si lo rechazó un permiso o una regla del remoto, mostrar la salida de git y terminar. Nunca `--force`.
- 12: un hook de git del proyecto rechazó el commit del squash. Se arregla la causa (por ejemplo, el mensaje) y se repite. Nunca `--no-verify`.
- 11: la base local tiene commits que el remoto no tiene. Decírselo al usuario y terminar.
- 14: se publicó, pero la base local no avanzó. Mostrar la salida y decir que se arregla con `git pull --ff-only` en la base. No repetir `integrar`.

```text
<rama> integrada en <base> (<commit corto>)
<las líneas "publicada", "rama local" y "rama remota" de merge.sh>
Queda por hacer: <borrar la rama remota, borrar el worktree, o nada>
```

Un worktree no se borra acá: "Git" de `CLAUDE.md` dice qué revisar antes.

Terminado cuando `integrar` terminó con 0 y el informe se mostró, o se dijo por qué no se integró.

## Modos de falla

| Falla | Cómo se evita |
|---|---|
| Se integra algo distinto de lo que se revisó | `merge.sh` compara lo que aporta la rama con lo que se aprobó; `integrar` solo acepta el commit de la pregunta |
| Dos ramas que andaban por separado rompen la base al juntarse | La base se trae a la rama y los chequeos corren sobre ese resultado; la base solo avanza a ese mismo commit |
| La base cambia sin que una persona lo decida | Con pull request, el merge es de ella; directo, una pregunta con el resumen, y antes no hay push ni cambio en la base |
| La persona aprueba un pull request que no puede juzgar | El cuerpo dice cómo se probó, qué se decidió, el riesgo y cómo deshacerlo |
| El push falla y la base local queda adelantada | Primero se publica; la base local avanza después |
| Se saltea una protección para destrabar | Nunca `--force`, `-D` ni `--no-verify`: si algo se niega, se informa y se frena |
| Un conflicto se resuelve a ciegas | Si no está claro, `git merge --abort` y se pregunta; lo que se resuelve se revisa de nuevo |
| Dos ramas se pisan en `docs/estado.md` | Se actualiza al final, con la base ya adentro; en un conflicto, cada rama conserva su fila y recibe las de las demás |
