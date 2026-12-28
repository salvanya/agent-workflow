# La frontera ya funciona y no tiene contrato

Se lee antes de proponer, cuando el proveedor ya manda datos que alguien consume y ningún archivo dice cuál es su forma.

## El primer contrato dice lo que pasa hoy

- Se escribe desde lo que el proveedor manda de verdad: el código que arma la respuesta, y una respuesta real pedida en un test. Un documento o un mock no son la fuente: pueden estar viejos. Un valor que el código nombra y ninguna operación manda no entra.
- De lo que recibe, va lo que hoy rechaza cuando falta o está mal. Si no valida nada, el contrato no lo vuelve obligatorio, y la propuesta lo dice.
- Una caída, o una respuesta que la especificación contradice, no va al contrato de hoy: es una falla que ya estaba, y la propuesta la nombra como tal.
- Cubre solo las operaciones que este trabajo toca: aquellas en las que cambia lo que se manda o se recibe, aunque el pedido no las nombre. Las demás quedan sin contrato y el informe las nombra.
- De esas operaciones entra lo que algún consumidor lee, y lo que el proveedor ya manda aunque nadie lo lea: afuera puede haber alguien que dependa de eso ("un campo que ningún consumidor necesita no entra" vale para lo nuevo). Lo que se manda y ningún consumidor conocido lee se dice en la propuesta, como candidato a marcar `deprecated`.

## Cuando los lugares no coinciden

El documento dice una cosa, el mock otra y el proveedor manda una tercera. En el contrato va lo que manda el proveedor: los consumidores de afuera ya dependen de eso. Cada diferencia va en "La frontera" de la propuesta, con `archivo:línea` de cada lado.

Un consumidor de este repo que se construyó contra la forma equivocada tiene una falla que ya estaba. Entra en este trabajo, y la propuesta lo dice, porque su verificación no puede pasar sin arreglarla.

## El orden, después del sí

1. **El contrato de hoy**, sin el cambio del trabajo. Se commitea solo, con todo lo de "Escribir el contrato, antes del código".
2. **La verificación del proveedor, fijada.** Pasa sin tocar código, porque el contrato dice lo que el proveedor ya hace: se registra con `fija` de `test-first` (sin código de criterio, si ninguno habla de esa respuesta: `fija -- <comando>`) y lleva su canario ahí. Si no pasa, lo que está mal es el contrato: se corrige el contrato y no el código.
3. **La verificación del consumidor.** Valida los datos de prueba que ya hay. Se corre una vez a mano con los datos como están y se copia la falla, con todos los errores del validador y no solo el primero: es la diferencia que estaba escondida. Después va un ciclo de `test-first`. En su rojo van juntos el test de la verificación, el dato corregido para que cumpla el contrato y lo que los tests del consumidor esperan con ese dato; la falla esperada es la del test del consumidor. El verde arregla su código. Si con el dato corregido no falla nada, la verificación se registra con `fija`.
4. **El cambio del trabajo.** El contrato cambia en otro commit, sin código (documentos sí; crear el documento, instalar y la fila `DEC-xx` no se repiten), y cada lado se construye como dice `SKILL.md`.

`contrato.sh rama` cuenta los pasos 2 y 3 como tests: no los toma por código anterior al contrato.

## En la propuesta

"El contrato" muestra dos cosas separadas: el de hoy y el cambio. La alternativa con menos es siempre esta: no escribir contrato y seguir como hasta ahora, y cuándo sería mejor (un solo consumidor, en el mismo repo, que cambia junto con el proveedor).
