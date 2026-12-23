# Modelo del negocio

Qué pasa en el negocio, qué significa cada palabra para quien la usa y qué reglas valen siempre. No describe carpetas, tablas ni servicios: eso se decide después, con este documento a la vista.

## Para quien lo usa

- Antes de escribir un criterio de aceptación o código que toque una regla de "Reglas", leela entera, con los datos que abarca: todo camino que cambie esos datos tiene que cumplirla.
- Una regla con `(inferido)` en "Confirmó" todavía no la confirmó nadie del negocio. No construyas sobre ella: preguntá a quien dice "Origen" y anotá su nombre y la fecha.
- Usá cada palabra con el significado que tiene en su contexto. Si la misma palabra está en dos contextos, son dos cosas distintas aunque se llamen igual: no las juntes en un solo dato.
- Un contexto no es una carpeta ni un servicio. Dice dónde una palabra significa una sola cosa y quién cuida cada regla.
- Si el negocio cambia una regla o una palabra, cambiá la fila y sumá una línea en "Historial". Una regla que deja de valer se saca y el historial dice por qué; su código no se reutiliza.
- Lo que nadie supo contestar va a "Preguntas abiertas", con el nombre de quien lo puede contestar. No se adivina.
- En las tablas, una celda no puede llevar el carácter `|`.

## Hechos

Lo que pasa en el negocio, en pasado y en el orden en que ocurre ("Pedido despachado", no "Despachar pedido" ni "Pedido actualizado"). "Origen" dice de dónde salió: quién lo dijo, o el `archivo:línea` del documento o del código. Un hecho que tiene que existir y nadie nombró lleva `(inferido)` en "Origen".

| Hecho | Qué pasó | Contexto | Origen |
|---|---|---|---|

## Términos

Las palabras que no significan lo mismo para todos los que las usan, una fila por significado. "No confundir con" nombra el otro significado o la palabra parecida.

| Término | Contexto | Qué significa ahí | No confundir con | Origen |
|---|---|---|---|---|

## Contextos

Las partes del negocio donde cada palabra significa una sola cosa. "Reglas propias" empieza con `sí` o con `no`; con `no`, esa parte es alta, baja y modificación de datos y se construye sin más modelo que este renglón.

| Contexto | De qué se ocupa | Reglas propias | Qué recibe de otros |
|---|---|---|---|

## Reglas

Lo que vale siempre, escrito con "nunca" o con "siempre". "Datos que abarca" dice qué datos tienen que mirarse y cambiarse juntos para que la regla no se rompa. "Confirmó" lleva el nombre de quien la confirmó y la fecha (`aaaa-mm-dd`), o `(inferido)`.

| Código | Regla | Datos que abarca | Contexto | Origen | Confirmó |
|---|---|---|---|---|---|

## Preguntas abiertas

Lo que solo puede contestar alguien del negocio y todavía no contestó.

| Pregunta | A quién | Qué frena |
|---|---|---|

## Historial

| Fecha | Cambio | Quién |
|---|---|---|
