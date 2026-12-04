# Flutter en Realme 5 Pro a 60 Hz

Fecha: 2026-09-19

Estado: **hallazgo de hardware suelo; no selecciona tecnología**

> **Revisión del 2026-09-20:** esta campaña metric v4 se conserva como
> evidencia histórica, pero no debe usarse como baseline actual. El panel
> visible recalculaba percentiles cada 500 ms en el hilo UI durante `autorun` y
> contaminaba especialmente la cola. Además, el campo de renderer asumía
> Vulkan; el log del engine confirma que este dispositivo termina usando
> Impeller OpenGLES tras intentar Vulkan. La repetición corregida y la
> optimización de texto están en el
> [seguimiento metric v5](flutter-android-realme-text-atlas-2026-09-20.md).

## Pregunta

¿Mantiene el prototipo Flutter el suelo de 60 FPS en un Android de gama media
de 2019, y cuánto margen queda al añadir texto e imágenes cacheados?

## Condiciones

- Realme 5 Pro europeo (`RMX1971`, `RMX1971L1`).
- Qualcomm Snapdragon 712 (`SDM712`) y GPU Adreno 616.
- Android 11, API 30, compilación `RMX1971_11_F.03`.
- Superficie Flutter 1080 x 2340 px y pantalla integrada a 60 Hz.
- Flutter release ARM64 con el mismo instrumento metric v4 usado en el POCO.
- 200 objetos, 2 s de calentamiento y 20 s medidos por proceso.
- Diez procesos independientes por variante y cinco segundos de enfriamiento.
- Teléfono conectado por USB, batería al 100 %, ahorro de energía desactivado
  y escalas de animación del sistema en 1,0.
- Temperatura de batería entre 32,4 y 33,4 °C; estado térmico Android 0 durante
  toda la campaña.

Se midieron `geometry_only` y `cached_text_no_effects`. La segunda incorpora
200 etiquetas precalculadas y 40 imágenes recortadas, sin blur ni capas
temporales. Un smoke previo validó instalación, salida, duración y cierre del
proceso; no forma parte de los agregados.

## Cadencia observada

Cada celda muestra la mediana de la métrica entre diez procesos, salvo los
totales y máximos indicados.

| Métrica | Geometría | Texto/raster cacheado |
|---|---:|---:|
| Frames totales | 11.647 | 11.639 |
| Frames por proceso | 1.166 | 1.160,5 |
| Frames registrados por segundo | 58,20 | 58,15 |
| Ventana medida | 20.008,315 ms | 20.012,463 ms |
| Intervalo p50 | 16,667 ms | 16,666 ms |
| Intervalo p95 | 16,673 ms | 16,688 ms |
| Intervalo p99 | 33,335 ms | 33,337 ms |
| Mediana del máximo por proceso | 50,005 ms | 50,006 ms |
| Máximo de la campaña | 50,034 ms | 50,062 ms |

La cadencia central sigue el periodo de 60 Hz, pero las diez ejecuciones de
geometría alcanzaron un p99 de aproximadamente dos periodos. Nueve de las diez
ejecuciones con texto/raster mostraron el mismo patrón; la restante obtuvo
16,798 ms. Los máximos repetidos cercanos a 50 ms confirman saltos aislados de
tres periodos.

El contador literal sobre 16,67 ms incluye jitter porque el periodo nominal
registrado es 16,667 ms; no se usa por sí solo para clasificar frames perdidos.
Los percentiles, los máximos y la tasa observada sí muestran que esta campaña
no mantiene un suelo estricto de 60 FPS.

## Coste interno

| Métrica mediana | Geometría | Texto/raster cacheado |
|---|---:|---:|
| Tiempo total p95 | 15,784 ms | 28,456 ms |
| Tiempo total p99 | 37,062 ms | 41,285 ms |
| Build p95 | 5,042 ms | 9,597 ms |
| Raster p95 | 9,018 ms | 17,272 ms |
| Pipeline p95 (`max(build,raster)`) | 9,768 ms | 19,634 ms |
| Pipeline p99 | 26,326 ms | 27,328 ms |
| Frames de pipeline sobre 16,67 ms | 261 / 11.647 | 867 / 11.639 |
| RSS | 167,75 MB | 157,25 MB |

Texto e imágenes duplicaron aproximadamente el pipeline p95 frente a
geometría y lo llevaron por encima del presupuesto de 16,67 ms. El 7,45 % de
sus frames internos superó ese presupuesto, frente al 2,24 % en geometría. La
cadencia visible cambia menos porque build y raster pueden solaparse y la
pantalla limita la presentación; las métricas internas no equivalen uno a uno
a frames visibles perdidos.

El RSS menor de texto/raster no se interpreta como ahorro causado por el
contenido. Las ejecuciones son procesos independientes y Android puede variar
la memoria residente y las cachés entre arranques.

## Contraste con POCO X6 Pro

El [POCO X6 Pro a 120 Hz](flutter-android-poco-x6-pro-120hz-2026-09-19.md)
obtuvo pipeline p95 de 5,094 ms en geometría y 6,295 ms con texto/raster. En el
Realme, las mismas variantes alcanzaron 9,768 y 19,634 ms pese a una superficie
de menos píxeles. El contenido cacheado es, por tanto, un riesgo mucho más
visible en este hardware antiguo que en el dispositivo de rendimiento.

Las frecuencias y superficies son distintas, así que este contraste sirve para
localizar el riesgo, no para calcular una ventaja lineal entre dispositivos.

## Hallazgos

- **Hallazgo:** la geometría conserva pipeline p95 bajo 16,67 ms, pero su cola
  de presentación ya contiene saltos regulares de dos periodos.
- **Hallazgo:** texto e imágenes cacheados elevan pipeline p95 a 19,634 ms y
  agotan el presupuesto interno de 60 Hz.
- **Hallazgo:** la campaña registra unos 58,2 frames por segundo en ambas
  variantes y no supera la puerta estricta de 60 FPS estables.
- **Hallazgo:** la degradación no coincide con calor ni throttling declarados
  por Android.
- **Recomendación:** no descartar Flutter todavía; primero optimizar o reducir
  el trabajo de texto/raster y repetir en este mismo dispositivo antes de
  evaluar la escena con efectos.

## Limitaciones

- Un solo ejemplar y una versión antigua de Android/Realme UI.
- No se midieron timestamps GPU, energía consumida ni batería descargándose.
- No se incluyeron blur, capas temporales, shaping complejo, IME, stylus ni
  interacción táctil real.
- El orden no se aleatorizó y una ejecución de texto/raster fue claramente más
  rápida que las demás; las medianas reducen, pero no eliminan, esa variación.
- El campo de SoC no existe en la API 30; Snapdragon 712 y Adreno 616 se
  verificaron mediante propiedades del sistema y SurfaceFlinger.

## Conclusión y siguiente puerta

El Realme 5 Pro expone el primer incumplimiento del objetivo de rendimiento:
la escena de texto/raster cacheado no conserva margen interno para 60 Hz y la
cadencia presenta saltos de dos y tres periodos. Es un resultado útil porque
convierte el dispositivo en una referencia de regresión reproducible.

La siguiente iteración debe perfilar y reducir el coste de texto/raster sobre
este teléfono, repetir la misma campaña y exigir una mejora medible antes de
añadir blur o capas. El ADR tecnológico continúa abierto: esta evidencia
identifica un riesgo, pero todavía no demuestra que otro motor lo resuelva con
menor complejidad total.
