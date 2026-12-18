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

Un criterio describe algo observable y dice cómo se verifica: "rápido", "seguro" o "correctamente" no sirven si no dicen cómo se mide. La profundidad depende del riesgo: un cambio chico lleva uno o dos criterios; lo que toca seguridad, datos o dinero lleva también, en cada criterio, lo que no debe pasar.

Formato de cada paso:

```markdown
### Paso 1: nombre del paso

Qué se construye y por qué.

| Código | Dado | Cuando | Entonces | No debe | Cómo se verifica |
|---|---|---|---|---|---|
| CA-01 | la situación de partida | la acción | el resultado observable | el efecto prohibido, si hay riesgo | el test o el comando |
```

## Supuestos

Lo que se dio por cierto sin confirmarlo. Cuando el equipo lo confirma o lo corrige, se actualiza la sección afectada y el supuesto se quita de acá.

## Historial

| Versión | Fecha | Cambio | Quién |
|---|---|---|---|
