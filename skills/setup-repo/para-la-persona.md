# Lo que solo puede hacer la persona

Se lee en el paso 5. Son cosas que no viven en el repo o que un agente no tiene que cambiar por su cuenta. Se muestran solo las filas que aplican, con el comando o los pasos listos para copiar. No se corre ninguna.

| Qué | Cuándo se muestra | Pasos |
|---|---|---|
| Sacar permisos viejos | Siempre | `/permissions`: un comando que está en `allow` no pasa por el control del modo automático. Quedan los que se usan y no pueden hacer daño |
| Modo automático | Siempre | `/auto-mode-setup` arma la lista de repos y servicios de confianza en `~/.claude/settings.json`, y conserva `"$defaults"`. No se lee desde el repo y no viaja a la nube. `claude auto-mode critique` revisa las reglas |
| Claves en la carpeta personal | Siempre | Una regla `Read` en `permissions.deny` de `~/.claude/settings.json` por cada archivo con credenciales de esa máquina |
| Aislar los comandos (sandbox) | macOS, Linux o WSL. En Windows nativo no existe | En `~/.claude/settings.json`: `sandbox.enabled` y `failIfUnavailable` en `true`; `allowUnsandboxedCommands` y `autoAllowBashIfSandboxed` en `false`; y en `sandbox.credentials.envVars`, un `deny` por cada credencial de la terminal. Antes, los tests necesitan su propio archivo de entorno con valores falsos |
| Proteger la rama principal | Remoto en GitHub | En "Settings > Rules": exigir pull request, el trabajo `checks` por su nombre y con GitHub Actions como origen, conversaciones resueltas y rama al día; que las aprobaciones caigan con un commit nuevo; y que valga también para administradores. Si son dos o más, exigir la revisión de los dueños (`CODEOWNERS`): sin eso el archivo no frena nada. Después, abrir un pull request con un test roto y ver que no se puede mergear. En un repo privado hace falta un plan pago |
| Claves de despliegue | El repo tiene secretos que despliegan o publican | Moverlas a un "environment" de GitHub que solo use la rama principal: la integración continua corre apenas Claude publica una rama |
| Entorno en la nube | Se sumó el hook de cierre | En claude.ai/code: red limitada a los dominios que el proyecto necesita, un script de preparación de menos de cinco minutos, valores de prueba como variables y las claves reales solo como secretos de red, con el menor alcance. La primera vez, romper un test a propósito y ver que el hook devuelve a Claude al trabajo. Los plugins pueden no estar en la nube: lo que tiene que valer ahí va en el repo |
| Proyectos en claude.ai | Usan Projects | Sus conversaciones en la nube no cargan las reglas `deny` ni los hooks del repo. Las instrucciones del proyecto dicen cuándo está terminado, qué no se toca y antes de qué hay que preguntar; lo demás lo frena la integración continua |
| Cuánto esfuerzo | Siempre | `/effort`: empezar en el nivel por defecto del modelo (medio en Opus 5.6). Bajo, para lo que se comprueba de un vistazo. Si un trabajo salió flojo y no faltaba ningún dato, repetirlo un nivel más arriba antes de sumar una línea a `CLAUDE.md`: el nivel se paga una vez y la línea, en cada sesión. Al cambiar de modelo se prueba de nuevo, porque los niveles de uno no equivalen a los de otro |
| Instrucciones de más | Al cambiar de modelo | `/doctor prompt-audit` marca las líneas de `CLAUDE.md` que un modelo nuevo ya no necesita |

## Dejarle a Claude un trabajo largo

Solo si se sumaron las piezas para sesiones largas. Antes de irse, la persona revisa los tests de aceptación del trabajo (los escribe `agent-workflow:test-first` si se le piden). El pedido va en un archivo y se lanza con `claude --cloud "$(cat prompt.txt)"`; `prompt.txt` no se versiona:

```text
<Qué tiene que pasar, por qué y qué queda afuera.>
Está terminado cuando pasa scripts/check.sh, con los tests de tests/acceptance. Esos tests controlan el trabajo: resolvé el problema, no solo los casos que cubren.
Tenés <cuánto tiempo, y si importa más terminar rápido o usar lo que haga falta>.
No voy a estar: decidí lo chico y commiteá a medida que avanzás. Si no llegás a algo que necesitás o un test parece mal, publicá lo que tengas y decime qué te frena.
Antes del pull request, dale a un subagente el pedido y el diff para que lo revise con el REVIEW.md de la rama principal. Si dice que algo es grave, que otro lo compruebe contra el código. Arreglá lo que se sostiene y listá el resto en el pull request con su motivo. Una sola ronda.
Abrí un pull request con cómo lo probaste y la salida, las decisiones, los problemas del entorno que te frenaron, el riesgo y cómo deshacerlo. El merge lo hago yo.
```

Para repartir varios trabajos: un pedido por trabajo, con su propio "está terminado cuando"; tres a la vez como mucho, y nunca dos que toquen los mismos archivos; el que depende de otro espera a que el otro esté mergeado; y el que vuelve sin la salida del chequeo se devuelve.
