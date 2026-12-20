# Especificación

Fuente de verdad: qué se construye, para quién y en qué orden. Cuando un mensaje del equipo responde una pregunta, cambia una decisión o contradice este documento, se actualiza en el mismo trabajo: se edita la sección afectada, se quita o ajusta el supuesto que corresponda y se suma una fila al historial subiendo la versión menor.

## Objetivo

Qué problema resuelve el proyecto, para quién, y cómo se sabe que lo resuelve.

## Reglas que no se negocian

Lo que ningún cambio puede romper sin preguntar antes: seguridad, datos, compatibilidad, normativa.

## Alcance

Qué queda afuera del proyecto, para que nadie lo agregue sin decidirlo.

## Glosario

Los términos del dominio, uno por concepto. De acá salen los nombres de módulos, puertos y tests. Solo términos del dominio, sin detalles de implementación; dentro de una definición, los otros términos del glosario van en negrita. Si un concepto tiene varios nombres, se elige uno y los demás van en _Evitar_.

Formato: `**Término**: qué es, en una o dos frases. _Evitar_: sinónimos que no se usan.`

## Pasos

En el orden en que se construyen; `docs/estado.md` sigue el avance de cada uno. Cada paso dice qué se construye y sus criterios de aceptación, con códigos `CA-xx` que no se reutilizan ni se renumeran. Los tests nombran el criterio que prueban.

Cada paso es una rebanada fina que cruza todas las capas, de la entrada al dato, y se puede mostrar andando sola. "El modelo de datos" o "la API" no son pasos: no muestran nada hasta que están las demás capas. El primer paso es el camino más corto de punta a punta; los siguientes lo ensanchan.

Un criterio describe algo observable y dice cómo se verifica: "rápido", "seguro" o "correctamente" no sirven si no dicen cómo se mide. "Cómo se verifica" lleva el test o el comando y qué se vería si el criterio no se cumple. La profundidad depende del riesgo: un cambio chico lleva uno o dos criterios; lo que toca seguridad, datos o dinero lleva también, en cada criterio, lo que no debe pasar.

Formato de cada paso:

```markdown
### Paso 1: nombre del paso

Qué se construye y por qué.

| Código | Dado | Cuando | Entonces | No debe | Cómo se verifica |
|---|---|---|---|---|---|
| CA-01 | la situación de partida | la acción | el resultado observable | el efecto prohibido, si hay riesgo | el test o el comando; falla si pasa tal cosa |
```

## Supuestos

Lo que se dio por cierto sin confirmarlo, uno por renglón de lista, con lo que cambia si resulta falso. Cuando el equipo lo confirma o lo corrige, se actualiza la sección afectada y el supuesto se quita de acá.

## Preguntas abiertas

Lo que nadie respondió todavía y no se quiso suponer, una por renglón de lista: la pregunta, qué paso o criterio no se puede escribir sin la respuesta y quién la puede dar. Cuando se responde, se actualiza la sección afectada y la pregunta se quita de acá.

## Historial

| Versión | Fecha | Cambio | Quién |
|---|---|---|---|
