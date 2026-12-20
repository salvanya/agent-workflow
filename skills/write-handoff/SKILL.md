---
name: write-handoff
description: Use when the user wants to stop and resume later, start a fresh session, or pass unfinished work to another session or person; when a long session is degrading or keeps retrying the same failed fix; or when the user asks for a handoff. Not for the final report of finished work, a commit message or project documentation.
---

# Escribir un traspaso

## Qué hace y qué no

Escribe `HANDOFF.md` en la raíz del proyecto para que una sesión que no vio esta conversación retome un trabajo a medias sin repetir lo que ya falló. El archivo es de una persona y una rama: git lo ignora y no se commitea.

Antes de escribirlo, lo que es del proyecto y no de esta sesión (una decisión, un atajo, algo descartado) va a su lugar en `docs/`, y el traspaso solo lo nombra.

No commitea el código a medias, no hace stash, no cuenta la conversación en orden y no reemplaza a `docs/estado.md`.

## Cuándo no aplica

- El trabajo ya está integrado y no queda nada a medias: no hay qué retomar. Lo pendiente va a `docs/estado.md`. Decirlo y terminar.
- El usuario quiere un resumen para leer él: se contesta en el chat, sin archivo.

## Pasos

Los comandos son de bash; en Windows se corren en Git Bash.

### 1. Datos del momento

`bash "${CLAUDE_SKILL_DIR}/traspaso.sh"`, solo, sin encadenarle ni filtrarle nada. Anotar `archivo`, `anterior`, `sin commitear`, `stash` y `encabezado`.

- Termina con 2: git ya sigue `HANDOFF.md`, así que escribirlo lo dejaría para commitear. Decírselo al usuario y preguntarle si lo saca de git (`git rm --cached HANDOFF.md`). Hasta entonces no se escribe.
- `anterior` muestra un traspaso que ya existe: leerlo entero. Lo que siga siendo cierto y no esté resuelto pasa al nuevo, que lo reemplaza.

Terminado cuando se tiene la línea `encabezado` y se sabe qué hay sin commitear y en stash.

### 2. Comprobar el estado

El estado se comprueba ahora, no se recuerda. Correr el comando que muestra dónde está el trabajo (el test que falla, el comando que da el error) y guardar su salida textual. Si lo que sale no coincide con lo que se dijo en la conversación, vale lo que sale, y el traspaso nombra la diferencia.

Lo que no se puede correr ahora va al traspaso como "sin comprobar", con lo último que se vio.

Terminado cuando cada cosa que el traspaso va a dar por rota o por andando tiene su comando y su salida, o está marcada "sin comprobar".

### 3. Repartir lo que es del proyecto

Recorrer la conversación entera y sacar:

| Qué apareció | A dónde va |
|---|---|
| Una decisión que cumple la vara de `docs/decisiones.md` (difícil de revertir, sorprende sin contexto, salió de alternativas reales) | Una fila `DEC-xx` nueva en ese archivo |
| Un atajo que se aceptó por ahora y hay que resolver después | Una fila `A-xx` en "Atajos provisorios" de `docs/estado.md` |
| Un enfoque que se probó y se descartó, o algo que se borró a propósito | Una fila en "Descartado" de `docs/estado.md` |

Una hipótesis de depuración que no se confirmó es de esta sesión, no del proyecto: va solo al traspaso, en "Qué se intentó". Lo demás de la sesión (próximos pasos, errores, restricciones) tampoco va a `docs/`: la fila del paso en `docs/estado.md` no se toca, y la especificación tampoco.

Las filas se commitean solas, sin el código a medias (`git commit -- docs/decisiones.md docs/estado.md`), según "Git" de `CLAUDE.md`. Si las reglas del proyecto no dejan commitear ahora (se está en la rama principal, o se commitea solo cuando la persona lo pide), quedan sin commitear y el traspaso lo dice.

Si el proyecto no tiene esos archivos, no se crean: las decisiones y los atajos van enteros en el traspaso.

Terminado cuando cada decisión, atajo y descarte de la conversación tiene su fila, o se dijo que no hubo ninguno.

### 4. Escribir `HANDOFF.md`

Si el paso 3 commiteó algo, correr `traspaso.sh` otra vez, igual que en el paso 1, y usar su `encabezado`: el commit cambió.

Se escribe para el agente que llega, no para el usuario: el usuario sabe lo que pasó; el agente no vio nada. En la ruta de `archivo`, con esta forma:

```markdown
# Traspaso: <el objetivo, en una línea>

<la línea "encabezado" de traspaso.sh, tal cual>

Para quien retoma: esto era cierto cuando se escribió. Antes de cambiar nada:

1. Comprobá que siga siendo cierto: `git status --short`, `git log --oneline -5` y los comandos de "Estado actual". Si la rama, el commit o lo que está sin commitear no coinciden con este archivo, decilo.
2. Contale a la persona, en pocas líneas, qué entendiste y cuál es el próximo paso, y esperá su confirmación.
3. Cuando la persona confirme, y antes del primer cambio, borrá este archivo: desde ese cambio deja de ser cierto. Si el trabajo se corta otra vez, se escribe uno nuevo.

## Objetivo
## Estado actual
## Archivos en juego
## Qué se intentó y por qué falló
## Mejor teoría
## Próximos pasos
## Restricciones
## Decisiones y atajos
```

Qué lleva cada sección:

- **Objetivo.** Un párrafo: el estado final que se busca, no la subtarea de ahora. Si es un paso de la especificación, su nombre y sus `CA-xx`; el texto no se copia.
- **Estado actual.** Tres listas: "Anda" (con el comando que lo prueba), "Roto" (síntoma, comando y error textual) y "Sin comprobar". Después, lo que no está en git: cada archivo de `sin commitear` con lo que tiene a medias, y cada stash con lo que guarda y para qué sirve.
- **Archivos en juego.** Una tabla: archivo, con su línea si importa, y por qué importa.
- **Qué se intentó y por qué falló.** Es la sección más importante: es lo que ni git ni un resumen guardan. Por cada intento: qué se hizo, por qué falló (la causa, no "no anduvo") y dónde quedó (revertido, en un stash, en un commit).
- **Mejor teoría.** Lo que se cree que es el camino, con su evidencia. Si no hay ninguna, se dice.
- **Próximos pasos.** Numerados, cada uno con su ruta, su función y su comando. El primero se puede hacer sin leer el resto.
- **Restricciones.** Lo que la persona pidió que no se haga y lo que pidió que sí, cada cosa con su motivo si lo dio.
- **Decisiones y atajos.** Los códigos `DEC-xx` y `A-xx` del paso 3 con una línea cada uno, y si quedaron commiteados. Sin `docs/`, el texto entero.

Cómo se escribe:

- Concreto. "Arreglá el auth" no sirve. "En `src/auth/middleware.ts:47` la expiración se compara con `Date.now()` y tiene que usar `req.timestamp`" sí.
- Cada oración carga información que el que llega necesita. Sin relleno y sin cronología ("primero probamos...").
- Lo que ya está escrito en otro lado (especificación, plan, commits, `DEC-xx`) se apunta con su ruta o su código, no se copia.
- Ningún secreto: de un token, una clave o una contraseña que apareció en un log se dice dónde apareció, nunca el valor.
- Lo que no se verificó lleva `(inferido)` o va en "Sin comprobar".

Al terminar, `git status --short` no tiene que listar `HANDOFF.md`.

Terminado cuando el archivo tiene las ocho secciones, cada una con contenido o con "nada", y git no lo lista.

### 5. Avisar

Un mensaje corto al usuario:

- dónde quedó el archivo, y que git no lo sigue;
- las filas que se sumaron a `docs/` y si quedaron commiteadas;
- lo que sigue sin commitear y en stash, que no se tocó;
- lo que el traspaso corrige de lo que se venía diciendo (paso 2), si hubo algo;
- cómo retomar: una sesión nueva (o `/clear`) y "Leé HANDOFF.md y seguí desde ahí".

Terminado cuando el usuario sabe cómo retomar.

## Modos de falla

| Falla | Cómo se evita |
|---|---|
| La sesión nueva repite el arreglo que ya falló | Cada intento va con su causa y con dónde quedó |
| El traspaso afirma algo que ya no es cierto | El estado se comprueba antes de escribir, y quien retoma lo comprueba antes de actuar |
| Una decisión del proyecto queda enterrada en un archivo que nadie más ve | Decisiones, atajos y descartes van a `docs/`; el traspaso solo los nombra |
| El traspaso se commitea o se sube | `traspaso.sh` hace que git lo ignore, y avisa si git ya lo sigue |
| Un secreto de un log queda copiado en el archivo | Se nombra dónde apareció, nunca el valor |
| La sesión nueva arranca a cambiar cosas sobre un malentendido | El archivo le pide contar qué entendió y esperar la confirmación |
| Un traspaso viejo se lee como actual | Lleva fecha, rama y commit; el hook de inicio lo anuncia; quien retoma lo borra antes de su primer cambio |
