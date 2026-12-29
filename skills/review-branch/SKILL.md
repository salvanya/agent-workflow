---
name: review-branch
description: Use when the work on a branch is finished and before merging it, when the user asks to review a branch or the changes made, or asks whether a branch is ready to merge. Not for a GitHub pull request by number, a single file or a whole-repo security audit.
---

# Revisar una rama

## Qué hace y qué no

Revisa, una vez terminado el trabajo, los commits de la rama actual que no están en la rama base. Lo hace un subagente que no ve esta conversación, porque quien escribió el cambio lee lo que quiso hacer y no lo que hizo: compara la rama con los criterios del pedido, busca errores y problemas de seguridad, y mira las reglas de `CLAUDE.md` (`revisor.md`). Si algo de lo que encontró rechazaría la rama, otro subagente intenta refutarlo antes (`validador.md`), porque un hallazgo falso frena un trabajo que estaba bien.

La primera vez se revisa la rama entera; después de un rechazo, solo lo que cambió desde entonces y si los hallazgos que rechazaron quedaron resueltos.

El veredicto, aprobada o rechazada, queda registrado para el commit revisado con `revision.sh`, dentro de `.git`. Si la rama cambia después, el veredicto ya no vale y hay que revisar de nuevo.

No arregla, no commitea, no mergea y no escribe en el árbol de trabajo. Los arreglos los hace quien trabaja en la rama, y después se revisa de nuevo.

## Cuándo no aplica

- `revision.sh alcance` termina con 2: no hay nada que revisar (se está en la rama base, o la rama no tiene commits propios). Decirlo y terminar.
- Termina con 3: no se pudo saber la rama base. Preguntarle al usuario cuál es y repetir con `--base <rama>`.
- Termina con 1: no es un repo git. Decirlo y terminar.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash.

### 1. Alcance

1. `bash "${CLAUDE_SKILL_DIR}/revision.sh" estado`.
   - Código 0: este commit ya está aprobado. Decirlo y terminar.
   - Código 6: no tiene veredicto. Seguir.
   - Código 7: este commit ya fue rechazado una vez. No se revisa de nuevo sin un arreglo: ir al paso 6.
   - Código 9: la rama lleva dos rechazos seguidos o más, aunque haya commits nuevos. Ir a "Dos rechazos seguidos", salvo que la persona haya pedido otra revisión después de ver ese informe: entonces, seguir.
2. `bash "${CLAUDE_SKILL_DIR}/revision.sh" alcance`. Anotar `rama`, `base`, `desde`, `hasta`, la lista de archivos, la línea `paso` y las líneas `revisión anterior` y `cambió desde entonces`.
   - `revisión anterior: ninguna`, o que no sirve: se revisa la rama entera.
   - `revisión anterior: <veredicto> <commit>`: es una **segunda revisión**. Se revisa lo que cambió desde ese commit, en los archivos que lista `cambió desde entonces`.
3. Si `sin commitear` lista archivos que git sigue (todo lo que no empieza con `??`):
   - si los cambió esta sesión, se commitean primero en la rama, según "Git" de `CLAUDE.md`, y se vuelve al punto 2;
   - si no, se le pregunta al usuario qué hacer con ellos. Hasta que no estén commiteados, no hay commit que revisar.
   
   Los archivos `??` (sin seguir) no entran en la revisión: se nombran en el informe.
4. El pedido contra el que se revisa:
   - Si `paso` muestra una fila, buscar ese paso en `docs/especificacion.md` y copiar su sección entera, con la tabla de criterios.
   - Si no, copiar textual el mensaje del usuario que pidió este trabajo. Si no está en esta conversación, preguntarle qué se pidió. No se resume ni se reescribe.

Terminado cuando se tienen la rama, la base, `desde` y `hasta` completos, y el pedido copiado. Desde acá hasta registrar el veredicto, la rama no se toca: el árbol de trabajo queda en `hasta`.

### 2. Chequeos

Primero, mirar qué ya corrió en esta conversación. Si la suite, el lint o el chequeo de tipos pasaron con su salida a la vista y después solo cambió documentación (`docs/estado.md`, por ejemplo) o se commiteó, no se vuelven a correr: darían lo mismo. Vale esa salida, y el informe dice "ya corrido". Alcanza con `bash .claude/agent-workflow/check-docs.sh`, si existe y se tocó `docs/` después de su última corrida. Si después cambió código, un test o configuración, o la rama se construyó en otra conversación, van todos.

Los que haga falta correr van en el árbol de trabajo, que está en `hasta`. Son los chequeos de "Herramientas y comandos" de `CLAUDE.md`: tests, lint, formato en modo de revisión (sin reescribir archivos) y chequeo de tipos, más `bash .claude/agent-workflow/check-docs.sh` si existe. Instalar dependencias y levantar el entorno no son chequeos. Si no hay `CLAUDE.md` con comandos, los que el proyecto define (`package.json`, `Makefile`, `pyproject.toml`).

Cada uno queda como PASS, FAIL o NO CORRIDO con el motivo, y con las últimas líneas de su salida. Un chequeo de esa lista que el proyecto no tiene queda como NO CORRIDO (el proyecto no lo tiene).

Si alguno da FAIL, la revisión no sigue: se informa la falla y se arregla primero. No se registra un veredicto, porque nadie revisó.

Terminado cuando cada chequeo tiene su resultado y su salida.

### 3. Revisar

Lanzar un subagente `general-purpose` con `model: "sonnet"`, sin pasarle esta conversación: revisando encontró las mismas fallas que Opus por la mitad. Va sin `model`, con el de esta conversación, si el cambio migra datos o hay que partirlo. Si el cambio es tan grande que uno no lo puede leer entero, se parte por zonas del código, cada una con el pedido completo. El paquete:

- La ruta del repo (`git rev-parse --show-toplevel`), la rama, `desde` y `hasta`, y el comando para ver el cambio: `git diff <desde> <hasta>`. El árbol de trabajo está en `hasta`: los archivos se pueden leer directo.
- La salida de los chequeos del paso 2.
- Si es una segunda revisión: el commit de la anterior, los archivos de `cambió desde entonces`, el comando `git diff <commit anterior> <hasta> -- <esos archivos>` y, si la anterior rechazó, los hallazgos que rechazaron, copiados textuales. Y la instrucción: "Es una segunda revisión. Decí de cada hallazgo si quedó resuelto, con su evidencia, y buscá problemas solo en ese diff y en lo que ese diff rompe. Lo demás ya se revisó." Si los hallazgos anteriores no están en esta conversación ni la persona los tiene, se revisa la rama entera.
- Si la rama base tiene un `REVIEW.md` en la raíz, su texto, sacado de ahí (`git show <base>:REVIEW.md`) y no de la rama, para que un cambio no pueda aflojar las reglas con que se lo revisa.
- Los mensajes de los commits (`git log --format='%h %s%n%b' <desde>..<hasta>`) como afirmaciones del autor, a contrastar con el código.
- Si en esta sesión `security-guidance` avisó hallazgos sobre commits de esta rama, esos avisos, también como afirmaciones a contrastar. Si no avisó nada, no va nada.
- El pedido del paso 1.
- La instrucción: "Leé `${CLAUDE_SKILL_DIR}/revisor.md` y seguilo. No modifiques nada."

En el paquete no van tu explicación del cambio, tus dudas ni lo que ya creés que está bien: el revisor lo juzga desde el código.

De su lista "Leído", comparar cada archivo del cambio con `wc -l`: el que falta, o el que leyó en parte, no está revisado. Va al informe en "Sin comprobar", salvo que esté borrado o sea generado.

Terminado cuando devolvió su lista de hallazgos, aunque esté vacía, y el resultado de cada criterio, y se sabe qué archivos del cambio no leyó enteros.

### 4. Validar lo que rechazaría

De cada hallazgo que cita una línea, confirmar con `grep -nF '<línea citada>' <archivo>` que está en su archivo. Si no aparece, el hallazgo no cuenta. Uno sobre algo que falta (un test, una validación) no tiene cita: no se busca.

Si ningún hallazgo es crítico o bloqueante, el paso termina acá: los importantes y menores no deciden el veredicto y van al informe como los dejó el revisor.

Si hay alguno, lanzar un subagente `general-purpose` nuevo, sin `model` porque de él depende el veredicto, con la ruta del repo, `desde`, `hasta` y esos hallazgos copiados enteros, sin las otras partes de la respuesta del revisor. Y la instrucción: "Leé `${CLAUDE_SKILL_DIR}/validador.md` y seguilo. No modifiques nada." Que la cita exista no prueba que el hallazgo sea cierto: eso lo dice el validador.

Terminado cuando cada hallazgo crítico o bloqueante tiene "se sostiene", "no se sostiene" o "no se pudo comprobar".

### 5. Veredicto

La revisión queda **rechazada** si un hallazgo de gravedad crítico o bloqueante se sostiene. Si no, queda **aprobada**. Cuando el validador corrige una gravedad, vale la suya.

El revisor y el validador también se equivocan. Si en esta conversación hay evidencia contra un hallazgo que se sostiene (la salida de un comando, un `archivo:línea`, un criterio o una decisión que lo contradice), no se lo obedece ni se lo borra: va al informe en "En disputa", con la evidencia de los dos lados, y lo decide la persona. "No me parece" no es evidencia, y mientras tanto el veredicto no cambia, porque quien escribió el código no aprueba su propio trabajo.

Un hallazgo crítico o bloqueante que no se pudo comprobar no rechaza, pero va al informe en "Sin comprobar" y se le avisa al usuario. Lo mismo con la parte de un hallazgo que no se pudo comprobar, y con lo que un subagente no pudo hacer porque no pudo correr un comando. Los importantes y menores no rechazan: quien trabaja en la rama decide si los arregla ahí o los anota como atajo `A-xx` en `docs/estado.md`.

Registrar: `bash "${CLAUDE_SKILL_DIR}/revision.sh" registrar <aprobada|rechazada> <hasta>`. Si termina con 8, la rama se movió durante la revisión: el veredicto no se registra y se vuelve al paso 1.

Mostrarle al usuario el informe, en este orden:

```text
Revisión de <rama> contra <base> (<desde corto>..<hasta corto>, <n> commits, <n> archivos): APROBADA | RECHAZADA

Chequeos: <comando>: PASS | FAIL | NO CORRIDO (<motivo>), uno por línea
Criterios: <código>: cumplido | no cumplido | sin test | no se puede saber, uno por línea
Hallazgos, de mayor a menor gravedad (los críticos y bloqueantes, solo los que se sostienen):
  [<gravedad>] <archivo>:<línea>
    Esperado: ...
    Obtenido: ...
    Evidencia: ...
    Arreglo: ...
En disputa: <el hallazgo, la evidencia en contra y qué cambia si se arregla igual> (si hay)
Sin comprobar: <lo que el paso 5 manda acá, cada cosa con lo que faltó para comprobarla>
Descartados por la validación: <cuántos>
Fuera de la revisión: <archivos sin seguir>
```

Terminado cuando el veredicto está registrado y el informe se mostró.

### 6. Después de un rechazo

Lo que está en disputa espera a la persona. Si ella le da la razón a la sesión y no queda otro hallazgo que rechace, se registra `aprobada` para el mismo commit, y el informe dice quién lo decidió.

Quien trabaja en la rama arregla los demás hallazgos que rechazaron, y solo eso: nada nuevo, ni lo que "ya que estoy" se podría mejorar. Commitea los arreglos y vuelve al paso 1 con un subagente nuevo, no el mismo: es una segunda revisión, que mira los arreglos y no la rama entera. Revisar el arreglo uno mismo no cuenta como revisión.

Terminado cuando la nueva revisión tiene veredicto.

### Dos rechazos seguidos

Si `revision.sh` avisa "Dos rechazos seguidos", al registrar o en `estado`, no se arregla más ni se mergea. Se le pasa al usuario un informe con:

- los intentos, cada uno con su commit, lo que se rechazó y lo que se cambió;
- la causa que se cree común a los rechazos, con su evidencia;
- las opciones: partir el trabajo en pasos más chicos, cambiar el enfoque, aceptarlo con sus limitaciones registradas como atajos `A-xx`, o dejarlo para después.

El usuario elige. La skill no vuelve a revisar la rama hasta que el usuario lo pida.
