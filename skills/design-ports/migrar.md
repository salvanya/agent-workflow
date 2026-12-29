# Llevar código que ya existe a puertos y adaptadores

Se lee antes de proponer, cuando el trabajo mueve código que ya anda. El comportamiento no cambia: lo que hoy responde el sistema, lo responde igual al terminar. La propuesta lo dice, y nombra los pasos de acá.

## 1. Fijar lo que hace hoy

Antes de mover una línea, la rebanada tiene tests que pasan por la entrada de más afuera (la ruta HTTP, el comando) y afirman lo que hoy devuelve y lo que hoy deja guardado o enviado. Se escriben con lo que hay: una carpeta temporal para el archivo, un servidor de prueba local para el servicio remoto.

Con `agent-workflow:test-first` son tests que pasan sin cambiar código: se registran con `fija`, y cada uno lleva su canario ahí, antes de mover nada. Los tests que la rebanada ya tiene sirven si entran por esa entrada; lo que no afirman (qué queda guardado, qué se envía) se suma.

Si la entrada no se puede levantar desde un test (arranca sola al importarla), lo único que se cambia antes es exportar la función que la arma. Se comprueba corriendo la suite que ya hay y va en su propio commit `refactor:`. Es antes de fijar nada, así que `ciclo.sh refactor` todavía no corre: pide un ciclo cerrado o un test fijado.

Un comportamiento que parece un bug va en la propuesta, con las fallas que ya estaban. No se arregla acá: sería cambiar comportamiento en medio de un cambio de forma. Si la persona pide arreglarlo, va en su propio ciclo y su propio commit `fix:`, después de mover.

## 2. Una rebanada

Una ruta o un comando, de la entrada al dato. Si el trabajo no dice cuál, la que más se cambia y menos cosas arrastra.

## 3. Mover en pasos que dejan la suite en verde

Mover código que ya anda no es un ciclo de rojo y verde: los tests del punto 1 ya lo cubren. Esos pasos (el 2 y el 3) se cierran con `refactor` de `test-first` (la suite entera, sin tocar tests) y su commit `refactor:`. Empiezan en rojo solo el test del caso de uso y la suite de contrato, que piden código nuevo.

Si el trabajo además agrega un comportamiento, primero se muda y después se agrega, cada cosa en sus ciclos.

1. **Sacar el caso de uso.** Su test se escribe primero y falla porque el caso de uso no existe. La entrada y la salida, en valores simples y tipos del dominio.
2. **El adaptador de producción es el código viejo, movido entero.** Las llamadas al archivo, a la base o a la red que ya andan se envuelven detrás del puerto sin reescribirlas. Reescribir y mover a la vez esconde errores.
3. **La composición crea los adaptadores y la entrada vieja delega.** La ruta deja de decidir: traduce el pedido, llama al caso de uso y traduce la respuesta. Los tests del punto 1 siguen pasando sin tocarlos.
4. **La suite de contrato**, para cada puerto con adaptador en memoria.

## 4. Reemplazar tests, no apilarlos

Cuando el caso de uso tiene sus tests, los tests que afirmaban las mismas reglas a través de la entrada de más afuera sobran, también los que se fijaron en el punto 1. Se borran. Quedan los de la traducción del adaptador de entrada y uno o dos que cruzan todo por la composición. Cada test borrado se nombra en el informe, con el test nuevo que cubre lo mismo.

## 5. Lo que queda

- Ningún comportamiento queda con dos caminos: si la ruta delega, el código viejo que hacía lo mismo se borra en el mismo trabajo.
- El resto del código sigue como estaba. `capas.sh` lo lista como "fuera de las capas", y el informe dice cuál sería la rebanada siguiente.
