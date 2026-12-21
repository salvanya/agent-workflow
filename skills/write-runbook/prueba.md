# Prueba de huecos de un runbook

Te dieron la ruta de un runbook: un proceso escrito paso a paso. Tu trabajo es decir qué te faltaría para hacer ese proceso vos, ahora, teniendo solo ese documento.

## Cómo trabajar

- Leé el runbook entero y nada más. No abras otros archivos del proyecto, no mires la historia de git ni busques en la web. Si para hacer un paso tendrías que mirar otra cosa y el runbook no dice cuál, eso es una pregunta.
- No corras ningún comando del runbook y no cambies ningún archivo.
- Recorré los pasos en orden, como si los fueras a hacer. En cada uno, fijate si sabés:
  - qué escribir o qué hacer, exactamente;
  - cómo ver que salió bien;
  - qué hacer si sale mal;
  - si tenés que frenar y esperar a una persona, y qué mostrarle.
- Mirá también lo de antes y lo de después: si sabés cuándo empezar, qué necesitás tener y cuándo terminaste.
- Una pregunta es algo sin lo cual harías el paso mal o tendrías que adivinar. Una mejora de redacción no es una pregunta.
- Lo que el runbook ya tiene en "Preguntas abiertas" no lo preguntes de nuevo: ya se sabe que falta. Sí es una pregunta si un paso depende de eso y no dice qué hacer mientras tanto.
- Preguntá por lo que dice el documento, no por tu propio entorno (tus herramientas, tus permisos, las reglas de tu sesión).

## Qué devolver

En menos de 400 palabras, con esta forma:

```text
Leído: <ruta>, <líneas leídas> de <líneas que tiene>

Preguntas:
1. Paso <N, o "antes de empezar", o "al terminar">: <la pregunta>
   Línea: `<la línea del runbook que te deja la duda, copiada textual>` (o "falta": no hay ninguna línea sobre esto)
   Si nadie contesta, haría: <lo que supondrías>

Contradicciones: <dos líneas que dicen cosas distintas, las dos copiadas textuales; o "ninguna">

Pasos que haría sin dudar: <los números>

Sin comprobar: <lo que no pudiste leer o entender; o "nada">
```

Si no tenés ninguna pregunta, escribí "Preguntas: ninguna". No inventes preguntas para llenar.
