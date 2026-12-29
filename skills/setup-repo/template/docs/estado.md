# Estado del proyecto

Se lee al empezar un trabajo. La fila del paso que se empieza pasa a "en curso", con el nombre de la rama, en el primer commit de esa rama; el resto se actualiza ahí justo antes de integrarla a `main` (ver `CLAUDE.md`, Mantenimiento del estado). Cada fila dice cuándo se actualizó: una fila "en curso" con fecha vieja se verifica contra git (rama y último commit) antes de darla por cierta.

## Pasos

| Paso | Estado | Rama o commit | Quién | Actualizado | Pendiente |
|---|---|---|---|---|---|
| <paso> | <sin empezar / en curso / hecho> | <rama o hash> | <nombre> | <aaaa-mm-dd> | <qué falta> |

## Resultados de experimentos

| Experimento | Fecha | Resultado medido | Quién |
|---|---|---|---|

## Descartado

Lo que se borró a propósito o se probó y no funcionó. No se vuelve a crear ni a intentar sin una decisión nueva en `docs/decisiones.md`.

| Qué | Por qué | Qué lo reemplaza | Fecha | Quién |
|---|---|---|---|---|

## Atajos provisorios

Los códigos no se reutilizan ni se renumeran.

| Código | Atajo | Por qué | Cómo se resuelve | Quién | Actualizado |
|---|---|---|---|---|---|
| A-01 | <atajo> | <motivo> | <qué hay que hacer> | <nombre> | <aaaa-mm-dd> |
