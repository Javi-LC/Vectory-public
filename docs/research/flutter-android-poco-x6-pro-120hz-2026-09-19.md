# Flutter en POCO X6 Pro a 120 Hz

Fecha: 2026-09-19

Estado: **hallazgo limitado; no selecciona tecnología**

## Pregunta

¿Mantiene el prototipo Flutter una experiencia fluida en Android real a
120 Hz, y cuánto margen interno conserva al añadir texto e imágenes cacheados?

## Condiciones

- POCO X6 Pro 5G (`2311DRK48G`, `duchamp`).
- MediaTek MT6897 / Dimensity 8300 y GPU Mali-G615 MC6.
- Android 16, API 36, HyperOS `OS3.0.302.0.WNLEUXM`.
- Superficie física 1220 x 2712 px, densidad 480 dpi y pantalla a 120 Hz.
- Flutter release para ARM64 con Impeller/Vulkan confirmado en el log del
  engine.
- 200 objetos, 2 s de calentamiento y 20 s medidos por proceso.
- Diez procesos independientes por variante y cinco segundos de enfriamiento.
- Teléfono conectado por USB, ahorro de energía desactivado y estado térmico
  Android 0 durante toda la campaña.
- Batería al 40 %; temperatura registrada entre 34,8 y 35,5 °C.

Se midieron `geometry_only` y `cached_text_no_effects`. La segunda incorpora
200 etiquetas precalculadas y 40 imágenes recortadas, sin blur ni capas
temporales. El código medido parte de `23ae5ee` e incluye el soporte Android y
la métrica v4 publicados junto con este informe.

## Validación del instrumento

Android no entrega argumentos de línea de comandos a la aplicación, por lo que
el autorun se configura mediante `dart-define` y el informe se devuelve al
lanzador por un canal nativo y `logcat`. Cada proceso registra dispositivo,
superficie, frecuencia, batería, temperatura, estado térmico y escalas de
animación.

Los primeros smokes no se incluyen en los resultados. Permitieron detectar y
corregir tres problemas del instrumento: ausencia de salida en `logcat`, una
ventana acelerada por las escalas de animación del sistema y la suspensión al
apagarse la pantalla. La campaña final usa `AnimationBehavior.preserve`, mide
el warm-up con un temporizador monótono, mantiene la pantalla encendida y
rechaza ventanas fuera de 19,5-20,5 s.

## Cadencia observada

Cada celda muestra la mediana de la métrica entre diez procesos, salvo los
totales y máximos indicados.

| Métrica | Geometría | Texto/raster cacheado |
|---|---:|---:|
| Frames totales | 23.565 | 23.586 |
| Frames por proceso | 2.356 | 2.358 |
| Ventana medida | 20.014,742 ms | 20.014,723 ms |
| Intervalo p50 | 8,300 ms | 8,300 ms |
| Intervalo p95 | 8,354 ms | 8,352 ms |
| Intervalo p99 | 16,611 ms | 16,602 ms |
| Mediana del máximo por proceso | 33,212 ms | 24,982 ms |
| Máximo de la campaña | 33,299 ms | 33,240 ms |
| Intervalos sobre 16,67 ms | 220 / 23.555 | 183 / 23.576 |

La cadencia central sigue el periodo de 120 Hz: p50 y p95 permanecen alrededor
de 8,3 ms. El p99 cercano a 16,6 ms muestra que aproximadamente el uno por
ciento de la cola tarda dos periodos de pantalla. Además, el 0,93 % de los
intervalos geométricos y el 0,78 % de los de texto superaron literalmente
16,67 ms, con picos de hasta unos 33,3 ms.

El umbral `8.33 ms` es ligeramente menor que el periodo nominal real y no debe
usarse por sí solo como contador de frames perdidos. El umbral de 16,67 ms
separa la cola que excede dos periodos nominales, aunque su redondeo también es
sensible al jitter; los máximos de 25-33 ms sí confirman saltos aislados de tres
o cuatro periodos. Por ello esta campaña no demuestra 120 FPS bloqueados ni un
suelo perfecto de 60 FPS, aunque la experiencia predominante sí se presenta a
120 Hz.

## Coste interno

| Métrica mediana | Geometría | Texto/raster cacheado |
|---|---:|---:|
| Tiempo total p95 | 9,312 ms | 10,473 ms |
| Build p95 | 2,093 ms | 3,051 ms |
| Raster p95 | 4,979 ms | 6,079 ms |
| Pipeline p95 (`max(build,raster)`) | 5,094 ms | 6,295 ms |
| Pipeline p99 | 8,682 ms | 10,902 ms |
| Frames de pipeline sobre 8,33 ms | 256 / 23.565 | 346 / 23.586 |
| Frames de pipeline sobre 16,67 ms | 194 / 23.565 | 132 / 23.586 |
| RSS | 235,4 MB | 235,3 MB |

Texto e imágenes elevaron el pipeline p95 un 23,6 % y el tiempo total p95 un
12,5 %, sin un cambio material en RSS. El pipeline p95 conserva margen frente
al presupuesto de 8,33 ms en ambas variantes; su p99 ya lo supera, especialmente
con contenido cacheado. Los contadores internos no se corresponden uno a uno
con la cadencia presentada y no deben sumarse ni interpretarse como frames
visibles perdidos.

## Hallazgos

- **Hallazgo:** Flutter presenta la mayor parte de esta escena a la cadencia de
  120 Hz nativa del POCO X6 Pro.
- **Hallazgo:** geometría, texto precalculado e imágenes recortadas no saturan
  de forma sostenida el pipeline; el p95 queda en 5,094 y 6,295 ms.
- **Hallazgo:** existen saltos aislados de 25-33 ms, por lo que no procede
  afirmar 120 FPS bloqueados ni 60 FPS perfectos.
- **Hallazgo:** la adición de texto/raster se refleja en build y raster, pero no
  eleva el RSS mediano en esta muestra.
- **Hallazgo:** no apareció throttling térmico según Android durante los veinte
  procesos.
- **Recomendación:** mantener Flutter como candidato principal y centrar la
  siguiente prueba en un dispositivo de menor potencia y en la escena con
  efectos, en lugar de migrar el motor por la geometría base.

## Seguimiento: calidad de texto bajo zoom

El 2026-09-20 se repitió una campaña 10/10 con el atlas de texto 3x estable y
un fallback a `TextPainter` cacheado para las 54 etiquetas visibles cuando un
zoom a escala 1,0 exige más resolución. Las condiciones efectivas fueron 120
Hz, Impeller Vulkan, temperatura 36,0–36,1 °C, estado térmico 0 y ahorro de
energía desactivado.

| Métrica | Fallback híbrido |
|---|---:|
| Pipeline p95 mediano | 5,122 ms |
| Pipeline p99 mediano | 5,781 ms |
| Pipeline máximo en transición | 5,434 ms mediano |
| Intervalo máximo en transición | 8,383 ms mediano |
| Intervalo máximo global | 16,608 ms mediano; 24,917 ms máximo |
| Frames internos >8,33 / >16,67 ms | 23 / 1 de 24.076 |
| Intervalos >16,67 ms | 3 de 24.066 |
| RSS mediana | 247,6 MB |

La transición no produjo saltos de dos periodos en ninguna ejecución. Persisten
dos máximos globales cercanos a 24,9 ms fuera de su ventana, por lo que mejora
el riesgo específico de calidad bajo zoom sin cambiar la conclusión general:
120 Hz son viables, pero no están bloqueados sin excepciones.

La suite se detuvo tras cuatro informes por una desconexión ADB transitoria y
se reanudó sobre el mismo directorio. El runner conservó esos cuatro resultados
y generó solo los seis restantes; el resumen final exigió diez informes. Los
datos están en `android-suite-20260920-230755` y el análisis transversal en
[calidad adaptativa del atlas](atlas-quality-policy-2026-09-20.md).

## Limitaciones

- Un solo teléfono. El POCO X6 Pro es una referencia de gama media-alta
  orientada a rendimiento, no el hardware suelo del producto.
- La superficie de 1220 x 2712 px no es directamente comparable con las
  campañas Windows de 1280 x 720 px.
- No se midió tiempo GPU separado, energía consumida ni batería descargándose.
- No se midieron blur, capas temporales, shaping complejo, IME, stylus ni
  interacción táctil real.
- El orden no se aleatorizó y las dos variantes no comenzaron a la misma
  temperatura.
- La temperatura procede del broadcast de batería y no ofrece una curva fina
  de CPU/GPU.

## Conclusión y siguiente puerta

Flutter supera esta primera puerta Android: la escena base y el contenido
cacheado mantienen una cadencia mayoritariamente de 120 Hz y margen p95 dentro
del presupuesto de 8,33 ms. La cola demuestra, sin embargo, que aún no existe
una garantía estricta de 120 o 60 FPS.

La evidencia del Android de menor potencia y la calidad bajo zoom ya están
cubiertas. El siguiente paso es medir la escena completa con efectos, energía
y una secuencia de entrada táctil real antes de resolver el ADR tecnológico.
