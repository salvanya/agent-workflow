# Mutantes

Se lee en el paso 4 de `SKILL.md` solo si el proyecto ya tiene instalada una herramienta de mutación. Una herramienta de mutación hace sola lo que el canario hace a mano: cambia el código de a un detalle por vez (un "mutante") y corre los tests. Si los tests siguen pasando, el mutante sobrevivió: esa línea no la prueba nadie.

## Saber si está instalada

| Herramienta | Lenguaje | Señal en el proyecto |
|---|---|---|
| Stryker | JavaScript, TypeScript, C# | `stryker.conf.*` o `stryker.config.*`; `@stryker-mutator/core` en `package.json` |
| `mutmut` | Python | `mutmut` en las dependencias; `[tool.mutmut]` en `pyproject.toml` o `[mutmut]` en `setup.cfg` |
| PIT | Java, Kotlin | `pitest-maven` en `pom.xml`; `info.solidsoft.pitest` en `build.gradle` |
| `cargo-mutants` | Rust | `.cargo/mutants.toml`; `cargo mutants --version` responde |
| Infection | PHP | `infection.json*` |

Si no hay ninguna, alcanza con lo que pide el paso 4. No se instala una sin que la persona lo pida.

## Correrla

- El comando sale del proyecto: un script de `package.json`, una tarea del `Makefile`, la integración continua. Si el proyecto no tiene uno, las opciones se leen de la ayuda de la herramienta (`--help`): cambian entre versiones y no se escriben de memoria.
- Se acota a los archivos de código que cambiaron en la rama (`git diff --name-only <base>...HEAD`). Sobre todo el proyecto puede tardar horas.
- Formas habituales, a confirmar con la ayuda: `npx stryker run --mutate <archivos>`, `cargo mutants --file <archivo>`, `mvn org.pitest:pitest-maven:mutationCoverage -DtargetClasses=<clases>`, `mutmut run` con los archivos puestos en su configuración.
- Si pasados diez minutos no terminó, se corta, se dice hasta dónde llegó y se sigue con el canario.

## Qué se hace con cada sobreviviente

| El mutante | Qué se hace |
|---|---|
| Cambia un comportamiento que importa | Un ciclo nuevo (paso 3 de `SKILL.md`): un test que lo mate |
| Toca una línea que no hace falta | La línea se borra, con un refactor |
| Es equivalente: el programa hace lo mismo con el cambio | Se anota en el informe con el motivo. No se escribe un test para forzarlo |

En el informe van el comando corrido, cuántos mutantes hubo, cuántos murieron y qué se hizo con cada sobreviviente.
