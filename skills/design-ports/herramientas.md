# La regla de dependencias en la herramienta del lenguaje

Se lee al comprobar, si el proyecto ya tiene una herramienta que mira dependencias. Para saberlo, abrir el archivo de dependencias del proyecto (`package.json`, `pyproject.toml`, `pom.xml`, `build.gradle`) y buscar `dependency-cruiser`, `import-linter`, `archunit` u otra que haga lo mismo.

Si no tiene ninguna, no se instala: `capas.sh` alcanza, y el informe puede proponerla.

## Qué se hace

La herramienta resuelve los imports de verdad: ve los alias y los caminos que `capas.sh` no ve. Las dos quedan: `capas.sh` además comprueba la tabla de puertos.

1. Una regla por cada celda "No importa" de la tabla de capas de `docs/arquitectura.md`. La tabla manda: si la herramienta y la tabla dicen cosas distintas, se corrige la herramienta.
2. En la sección "Capas" del documento, una línea con el archivo donde están esas reglas.
3. El comando de la herramienta, en la lista de comandos de `CLAUDE.md`, si no está.
4. Si las reglas de la herramienta cambiaron, la misma prueba que con `capas.sh`: verde, un import prohibido, rojo con esa regla, deshacer, verde.

## La forma de cada una

La sintaxis exacta sale de la documentación de la versión instalada; esto muestra qué pieza corresponde a cada celda.

**dependency-cruiser** (JavaScript y TypeScript), en la lista `forbidden` de su configuración:

```js
{
  name: "aplicacion-no-importa-adaptadores",
  severity: "error",
  from: { path: "^src/aplicacion" },
  to: { path: "^src/adaptadores" },
}
```

**import-linter** (Python), en `pyproject.toml`. Para un paquete de afuera (el de la base, el del framework), el contrato `forbidden` necesita que la configuración incluya los paquetes externos.

```toml
[tool.importlinter]
root_package = "turnos"

[[tool.importlinter.contracts]]
name = "La aplicación no importa adaptadores"
type = "forbidden"
source_modules = ["turnos.aplicacion"]
forbidden_modules = ["turnos.adaptadores"]
```

Su contrato `layers` dice lo mismo para todas las capas juntas, de la de más afuera a la de más adentro.

**ArchUnit** (Java y Kotlin), como un test más de la suite:

```java
onionArchitecture()
    .domainModels("com.miapp.dominio.modelo..")
    .domainServices("com.miapp.dominio.servicios..")
    .applicationServices("com.miapp.aplicacion..")
    .adapter("http", "com.miapp.adaptadores.http..")
    .adapter("correo", "com.miapp.adaptadores.correo..");
```

**Otra herramienta:** se busca en su documentación la regla que prohíbe un import según la carpeta de origen y la de destino.
