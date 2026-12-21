# Mapa de la documentación

Lista dónde está cada cosa; no la resume. Se actualiza en el mismo trabajo al agregar, renombrar o borrar un archivo de `docs/`, una sección de la especificación o una carpeta del código.

## Archivos de `docs/`

| Archivo | Qué tiene |
|---|---|
| `especificacion.md` | Fuente de verdad: qué construir y en qué orden |
| `estado.md` | Dónde quedó cada paso, experimentos, lo descartado y atajos (`A-xx`) |
| `decisiones.md` | Decisiones técnicas (`DEC-xx`) |
| `runbooks/` | Procesos que se repiten (sacar una versión, desplegar), escritos paso a paso; se crea al escribir el primero. Antes de hacer uno, se sigue su runbook |
| `superpowers/specs/`, `superpowers/plans/` | Diseños y planes que escribe superpowers; se crean al usarlo. El diseño aprobado actualiza la especificación; si se contradicen, manda la especificación |

## Secciones de la especificación

| Sección | Qué tiene |
|---|---|
| Objetivo | Qué problema resuelve el proyecto y para quién |
| Reglas que no se negocian | Lo que ningún cambio puede romper sin preguntar |
| Alcance | Qué queda afuera |
| Glosario | Términos del dominio |
| Pasos | Qué se construye, en orden, con sus criterios de aceptación (`CA-xx`) |
| Supuestos | Lo que se dio por cierto sin confirmar |
| Preguntas abiertas | Lo que falta responder para poder escribir un paso o un criterio |
| Historial | Versiones de la especificación |

## Carpetas del código

| Carpeta | Qué tiene |
|---|---|

## Dónde se define cada código

| Código | Dónde |
|---|---|
| `A-xx` | `estado.md`, Atajos provisorios |
| `CA-xx` | `especificacion.md`, Pasos |
| `DEC-xx` | `decisiones.md` |
