# Piezas para sesiones largas

Sirven para dejarle a Claude un trabajo de horas, en la nube y sin mirar, y poder confiar en el pull request que vuelve. Son opcionales: se ofrecen en el paso 2 y se escriben solo las que el usuario elige, después del commit de la instalación. Una instalación chica que el equipo entiende vale más que una completa.

## 1. Qué falta (paso 1, sin escribir)

| Pieza | Qué hace | Ya está si | Necesita |
|---|---|---|---|
| `scripts/check.sh` | Corre todos los chequeos y termina con error si uno falla | Existe, o el proyecto ya tiene un comando único que hace eso | Al menos un test |
| Hook de cierre, `.claude/hooks/on-stop.sh` | En una sesión en la nube, Claude no puede terminar mientras `check.sh` falle. Le dice en qué intento va, corta el chequeo a los nueve minutos, y a los tres intentos se rinde y avisa | Hay una entrada `Stop` | `check.sh` |
| Integración continua, `.github/workflows/checks.yml` | Corre lo mismo en cada pull request, lo haya hecho quien lo haya hecho | Un workflow corre los chequeos en cada pull request | `check.sh`, remoto en GitHub |
| `.github/CODEOWNERS` | Un cambio en lo que decide si un trabajo pasa necesita la aprobación de una persona | Existe | Remoto en GitHub y dos personas o más |
| Skill `verify` del proyecto, `.claude/skills/verify/SKILL.md` | Dice cómo levantar el proyecto y probar un cambio como lo usaría una persona | Existe | Algo que se pueda levantar o correr |
| `REVIEW.md` | Le dice a quien revisa qué es grave en este repo y qué saltear | Existe | Que el equipo diga qué es una falla grave |
| Protección de los chequeos | Reglas `deny` para que Claude no edite los hooks, la configuración ni `check.sh` | Las reglas están | `check.sh` o el hook |

En el paso 2 va una sola pregunta: la lista de las que faltan y se pueden sumar, con qué hace cada una, y cuáles se quieren. Las que faltan y no se pueden sumar se nombran en una línea, con lo que les falta. Recomendada: todas las de la lista, si el equipo piensa dejar sesiones trabajando solas; si no, `check.sh` y la integración continua. Se avisa que las reglas de protección también frenan a Claude cuando el pedido sea cambiar esos archivos: los cambia una persona. Con las que se elijan van, en la misma ronda, los datos que no salen del repo:

- `REVIEW.md`: qué es lo peor que puede causar un error acá, y qué parte se rompió la última vez que cambió (abiertas).
- `CODEOWNERS`: quiénes son los dueños y qué rutas son riesgosas (abiertas).
- La integración continua: si los tests necesitan un servicio o un secreto (se muestra lo que se encontró).

## 2. Escribirlas (paso 5, después del commit)

En la misma rama, con los moldes de `${CLAUDE_SKILL_DIR}/piezas/`. Un commit por pieza, con el sí del usuario para la lista; lo que una pieza cambia en `CLAUDE.md` o en `.claude/settings.json` va en su mismo commit. No queda ningún texto entre `< >`: una línea que no aplica se borra.

1. **`check.sh`.** `cp` de `check.sh` a `scripts/check.sh` y completar con los comandos de "Herramientas y comandos", y los chequeos que ya corran en la integración continua o que nombre `README.md`. Corre en Ubuntu desde un clon limpio: instala y levanta servicios solo si hace falta, y los datos de conexión de los tests son valores de prueba. Lo que tarda más de dos minutos queda afuera y va al workflow. En `CLAUDE.md`, sumar `bash scripts/check.sh` al bloque de comandos, y en "Verificación" decir que un trabajo está terminado cuando ese comando pasa.
2. **Hook de cierre.** `cp` de `on-stop.sh` a `.claude/hooks/on-stop.sh`, sin cambiarle nada. La entrada en `hooks` de `.claude/settings.json`:

   ```json
   "Stop": [
     {
       "hooks": [
         {
           "type": "command",
           "command": "bash \"$CLAUDE_PROJECT_DIR/.claude/hooks/on-stop.sh\"",
           "timeout": 600,
           "statusMessage": "Corriendo scripts/check.sh..."
         }
       ]
     }
   ]
   ```

3. **Integración continua.** `cp` de `ci.yml` a `.github/workflows/checks.yml` y completar. La versión del lenguaje sale de donde el proyecto la diga; si no la dice, es la de esta máquina, y se avisa. La versión de cada acción que se suma se mira en su repo, no se recuerda. El trabajo no lleva condición: uno salteado cuenta como aprobado. No recibe secretos de despliegue.
4. **`CODEOWNERS`** y **`REVIEW.md`**, con lo que contestó el usuario. `REVIEW.md` va en la raíz y queda corto.
5. **Skill `verify`.** `cp` de `verify.md` a `.claude/skills/verify/SKILL.md` y completar con los comandos exactos. Lo que queda corriendo se levanta guardando su número de proceso y se apaga con él: `npm start &` deja vivo al proceso hijo en Windows, así que ahí va el comando que `npm start` corre. Después del commit se sigue entera una vez en un clon limpio (`git clone` a una carpeta temporal), también la parte de apagar; lo que no anda se corrige en otro commit. Si algo no se pudo seguir, se dice.
6. **Probar** antes de proteger: `bash "${CLAUDE_SKILL_DIR}/probar-piezas.sh" --romper '<comando que rompe un test>'`. Copia el repo a una carpeta temporal sin lo que git ignora, y tiene que dar tres `PASS`. El comando de `--romper` cambia una línea del código que un test mira (por ejemplo `sed -i 's/>= 18/> 18/' src/edad.js`), nunca publica ni sale a la red. Si el primero falla, `check.sh` depende de algo que en la nube no va a estar. Si esta máquina no es Ubuntu, se dice que falta verlo en una sesión en la nube. Sin el hook, alcanza con correr `bash scripts/check.sh` en un clon limpio, una vez como está y otra con el test roto.
7. **Protección**, al final y en una sola edición, porque vale al instante y frena las siguientes: `Edit(/.claude/hooks/**)`, `Edit(/.claude/settings*.json)` y `Edit(/scripts/check.sh)` en `permissions.deny`. Su línea en "Git" de `CLAUDE.md`, antes de aplicar la regla: "Los hooks, la configuración de `.claude/` y `scripts/check.sh` los cambia una persona, porque deciden si un trabajo pasa: si uno parece mal, se dice cuál y por qué."

Terminado cuando cada pieza elegida está commiteada, `probar-piezas.sh` dio tres `PASS` con su salida a la vista, y no queda ningún `< >` en los archivos nuevos.
