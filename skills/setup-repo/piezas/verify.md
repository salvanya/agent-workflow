---
name: verify
description: Use once, when a change to what this project does is finished, or when asked to check that it really works. Not before every commit. Starts <el proyecto> and goes through the part that changed the way a person would.
---

# Probar un cambio de verdad

Funciona desde un clon limpio, sin pantalla y con datos de prueba. No usa secretos reales.

## Preparar

```bash
<instalar>
<cargar datos de prueba>
<levantar, sin bloquear la terminal>
<comprobar que respondió>
```

## Con el cambio terminado

1. Recorrer la parte que cambió como la usaría una persona: <cómo se llega a cada parte: la ruta, el comando, la pantalla>.
   Controles que no se ven en la pantalla: <lo que se arrastra, el doble clic, el botón derecho, las teclas; sin controles así, borrar esta línea>.
2. Probar algo que tiene que fallar y ver que falla: <un ejemplo de este proyecto>.
3. Mostrar la salida, o una captura si es algo que se ve.

## Apagar

```bash
<bajar lo que se levantó y borrar los datos de prueba>
```
