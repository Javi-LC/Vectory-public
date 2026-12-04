# Proxy energético Android en POCO X6 Pro

- Fecha: 2026-09-21
- Estado: intento completo, resultado energético inconcluso.
- Pregunta: ¿permite el contador de carga de Android comparar una sesión del
  editor con el consumo en reposo sin instrumental externo?

## Método

`measure_android_energy.ps1` ejecutó una secuencia A–B–A con el POCO X6 Pro
desconectado de USB y accesible temporalmente mediante ADB por Wi-Fi:

1. 120 s en la pantalla de inicio;
2. 120 s con `editor_interaction_effects` en release;
3. 120 s de nuevo en la pantalla de inicio.

Se tomaron muestras cada 5 s mediante `dumpsys battery`. La pantalla mantuvo
brillo manual y el mismo valor durante toda la secuencia. El estado confirmó
alimentación AC/USB desactivada, descarga activa y una temperatura inicial de
37,8 °C. La campaña local fue `android-energy-20260921-002922`.

## Resultado

| Fase | Muestras | Contador inicial | Contador final | Actualizaciones |
|---|---:|---:|---:|---:|
| Reposo anterior | 24 | 2.753.000 µAh | 2.753.000 µAh | 0 |
| Editor | 23 | 2.753.000 µAh | 2.753.000 µAh | 0 |
| Reposo posterior | 24 | 2.753.000 µAh | 2.707.000 µAh | 2 |

Las únicas actualizaciones aparecieron en el último tramo: 2.753.000→2.714.000
µAh y 2.714.000→2.707.000 µAh. El teléfono sí consumió energía, pero Android
publicó el descenso de forma diferida. Atribuir los 46.000 µAh al reposo final
genera un baseline de 2.769 mW y una potencia incremental negativa para el
editor; ambas cifras son artefactos y se descartan.

## Conclusión

- **Hallazgo:** `Charge counter` no tiene resolución temporal suficiente en
  este dispositivo para comparar fases de dos minutos.
- **Hallazgo:** la campaña y la restauración finalizaron; no hubo carga externa
  y la temperatura terminó en 37,4 °C.
- **Decisión:** no prolongar la exploración con más repeticiones del mismo
  contador. La medición de potencia queda como control posterior con
  instrumental externo o una API de hardware de mayor resolución.
- **Cambio preventivo:** el script exige al menos una actualización del
  contador en cada fase. Si no ocurre, marca el resultado como inconcluso y no
  informa potencia incremental.

Este resultado cierra la pregunta metodológica, no demuestra que Flutter
consuma poco o mucho. La decisión tecnológica debe apoyarse en las campañas de
cadencia, memoria, interacción y complejidad ya reproducidas, declarando la
energía como evidencia pendiente.
