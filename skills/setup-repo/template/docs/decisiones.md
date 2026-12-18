# Decisiones técnicas

Una fila por decisión que cumpla las tres condiciones: es difícil de revertir, sorprendería a quien lea el código sin contexto y salió de elegir entre alternativas reales. Si falta una, no va acá: se explica en el cuerpo del commit. Los rechazos también cuentan ("No usamos X porque..."): así ninguna sesión lo vuelve a proponer.

Una decisión que cambia no se edita ni se borra: se agrega una fila nueva que dice a cuál reemplaza y por qué, y la vieja pasa a "superada por DEC-yy". Los códigos no se reutilizan ni se renumeran.

Si la tabla crece tanto que cuesta encontrar algo, se le suma una columna "Tipo" al final: decisión, trampa (algo que falló de una forma que no se esperaba) o trade-off (lo que se resignó a cambio de otra cosa).

| Código | Fecha | Decisión | Motivo y alternativas descartadas | Estado | Registró |
|---|---|---|---|---|---|
| DEC-01 | <aaaa-mm-dd> | <decisión> | <motivo> | <vigente / superada por DEC-yy> | <nombre> |
