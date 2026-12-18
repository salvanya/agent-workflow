# Recomendaciones según lo que tiene el repo

Se lee en el paso 5. Se muestran solo las filas cuya condición se cumple, cada una con su porqué y su costo. Una fila cuya recomendación el repo ya tiene, aunque sea de otra manera (el plugin activado, un hook que ya corre el formateador), no se muestra. No se instala nada: el usuario decide. Como mucho dos por categoría.

Los plugins de `claude-plugins-official` se instalan con `/plugin install <nombre>@claude-plugins-official`.

| Categoría | Condición | Recomendación | Por qué | Costo |
|---|---|---|---|---|
| Lenguaje | Hay `pyproject.toml`, `requirements.txt` o archivos `.py` | `pyright-lsp` | Claude ve los errores de tipos y navega a las definiciones mientras edita, sin esperar a correr el chequeo | Hay que instalar aparte el servidor de lenguaje (`pyright`) |
| Lenguaje | Hay `tsconfig.json`, o `package.json` con archivos `.ts` o `.js` | `typescript-lsp` | Lo mismo, para TypeScript y JavaScript | Hay que instalar aparte `typescript-language-server` |
| Seguridad | El código o la especificación hablan de autenticación, datos de personas, dinero o entradas de afuera (un servidor, formularios, archivos subidos) | `security-guidance` | Avisa al editar si aparece un patrón riesgoso conocido, revisa el diff de cada turno y busca claves en lo que se commitea | Las revisiones usan un modelo: suman consumo en cada turno |
| Formato | El proyecto tiene un formateador o un linter configurado (`prettier`, `ruff`, `eslint`) | Un hook `PostToolUse` en `.claude/settings.json` que lo corra sobre el archivo recién editado | El formato deja de depender de que el agente se acuerde | Lo escribe el equipo; un hook lento demora cada edición |
| Aprendizaje | El usuario dijo que está aprendiendo el lenguaje o el código | `explanatory-output-style` (explica las decisiones) o `learning-output-style` (además le pide a la persona que escriba partes) | Convierte cada sesión en una explicación | Suma texto al contexto de todas las sesiones |

Si ninguna condición se cumple, se dice en una línea que no hay recomendaciones para este repo.
