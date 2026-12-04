# Benchmark Flutter en Windows - campaña inicial

Fecha: 2026-09-18
Estado: **histórico; instrumento supersedido por métrica v4**

> Los resultados v2 de este documento no seleccionan una ventana temporal
> exacta porque `FrameTiming` entrega muestras por lotes. Se conservan como
> historial de las ablaciones, pero la evidencia comparable vigente está en la
> [comparación Flutter/Rust a 60 Hz](flutter-rust-60hz-comparison-2026-09-18.md).

## Pregunta

¿Puede un canvas Flutter mantener un pipeline compatible con 60 FPS y acercarse
a 120 FPS en una escena S2 de 200 objetos sobre el equipo Windows disponible?

## Método

- Flutter 3.47.4 estable y Dart 3.13.3.
- Build release de Windows.
- Fixture determinista de 200 objetos con formas, paths, texto, raster, clipping,
  opacidad, sombras y blur.
- Secuencia automática idéntica: 2 segundos de calentamiento y 20 medidos.
- Diez repeticiones consecutivas.
- Métrica de pipeline: `max(buildDuration, rasterDuration)` por frame.
- Umbrales observados: 8,33 ms para 120 Hz y 16,67 ms para 60 Hz.

Equipo disponible: Intel Core i5-10300H, 15,8 GB de RAM, Intel UHD Graphics y
NVIDIA GeForce GTX 1650. La GPU efectiva, pantalla activa y modo de energía no se
registraron, por lo que la campaña no representa todavía hardware suelo.

## Resultado consolidado

| Métrica | Resultado |
|---|---:|
| Frames medidos | 23.307 |
| Pipeline p95, mediana entre ejecuciones | 10,246 ms |
| Pipeline p99, mediana entre ejecuciones | 12,925 ms |
| Build p95, mediana | 10,022 ms |
| Raster p95, mediana | 8,493 ms |
| Pipeline dentro de 16,67 ms | 99,79 % |
| Pipeline dentro de 8,33 ms | 85,25 % |
| RSS, mediana | 178,15 MB |

Todas las ejecuciones individuales mantuvieron más del 99 % de sus frames con
build y raster por debajo de 16,67 ms. Un pico de `totalSpan` alcanzó 81,785 ms;
requiere traza, pero no altera los percentiles de pipeline anteriores.

## Hallazgos

- **Hallazgo:** el fixture supera en este equipo la puerta provisional del 99 %
  para 60 Hz.
- **Hallazgo:** no supera la puerta equivalente para 120 Hz; el 14,75 % excede
  8,33 ms.
- **Hallazgo:** build domina raster en p95, por lo que CPU/UI es el primer área
  que debe perfilarse.
- **Hipótesis:** reducir creación de `TextPainter`, trabajo por frame y capas
  puede acercar el pipeline a 8,33 ms. Requiere experimentos de ablación.

## Limitaciones

- No se confirmó la GPU usada ni la configuración de energía/pantalla.
- `FrameTiming` no sustituye una traza detallada de CPU/GPU o presentación.
- Solo se probó Windows y un equipo.
- El fixture es sintético y todavía no incluye todos los riesgos de texto, IME,
  stylus, accesibilidad o persistencia.
- No existe aún una referencia nativa o especializada equivalente.

## Próximo experimento

1. Confirmar GPU, pantalla y energía antes de ejecutar.
2. Comparar escena completa contra variantes sin blur/saveLayer y sin texto.
3. Capturar trazas de las ejecuciones con picos.
4. Repetir en Windows integrado/hardware suelo y Android de gama media.

No se propone un ADR de selección tecnológica con esta campaña.

## Ablación inicial

Una ejecución sin blur/`saveLayer` redujo raster p95 de 8,493 ms (mediana de la
campaña completa) a 4,299 ms, mientras build p95 solo bajó de 10,022 a 9,395 ms.
Una ejecución de geometría sin texto ni raster obtuvo build p95 de 0,880 ms,
raster p95 de 3,164 ms y el 99,73 % del pipeline dentro de 8,33 ms.

- **Hallazgo:** los efectos explican aproximadamente la mitad del raster p95 en
  esta comparación inicial.
- **Hallazgo:** la geometría base no es el cuello de botella observado.
- **Hipótesis:** recrear y relayoutar `TextPainter` durante cada repaint domina
  buena parte de build. Se añadirá una variante con texto precalculado antes de
  atribuir el coste al framework o al subsistema de texto.

Estas ablaciones tienen una sola ejecución por variante y todavía no sustituyen
una campaña comparable.

### Texto precalculado

Una ejecución posterior mantuvo escena y efectos completos, pero precalculó los
200 layouts de texto. Build p95 bajó de 10,022 a 1,267 ms (-87,36 %) y pipeline
p95 de 10,246 a 7,874 ms (-23,15 %). El 97,38 % del pipeline quedó dentro de
8,33 ms y el 100 % dentro de 16,67 ms.

- **Hallazgo:** recrear y relayoutar texto durante cada repaint era el cuello de
  botella principal de build del prototipo.
- **Hallazgo:** tras cachear texto, raster pasa a dominar el pipeline.
- **Propuesta:** el diseño de producción debe invalidar y recalcular layout de
  texto solo cuando cambien contenido, estilo o restricciones relevantes.

El siguiente aislamiento combinará texto precalculado con efectos desactivados
para medir blur/`saveLayer` sin el sesgo del layout repetido.

### Texto precalculado sin efectos

La combinación obtuvo build p95 de 1,008 ms, raster p95 de 4,192 ms y pipeline
p95 de 4,193 ms. El 99,62 % del pipeline quedó dentro de 8,33 ms y el 100 %
dentro de 16,67 ms.

Comparada con la escena completa de texto precalculado, retirar blur/`saveLayer`
redujo raster p95 y pipeline p95 aproximadamente un 46,76 %. Esto separa dos
costes principales observados:

- El layout de texto repetido dominaba build.
- Blur y capas temporales dominan el raster restante.

- **Propuesta:** cachear texto por contenido/estilo/restricciones y usar calidad
  adaptativa para reducir efectos costosos durante gestos, restaurándolos en
  reposo y manteniendo fidelidad completa en exportación.

La propuesta coincide con las degradaciones permitidas por el presupuesto de
rendimiento, pero requiere validación visual, trazas y campañas en hardware suelo.

## Instrumentación v4 para comparación alineada

El runner posterior fija un área cliente física de 1280 x 720 px y consulta el
adaptador DXGI mediante `FlutterDesktopEngineGetGraphicsAdapter`. Los smokes
registraron 125 % de escala, pantalla a 144 Hz y NVIDIA GeForce GTX 1650 como
GPU efectiva devuelta por el engine.

La métrica v3 añadió intervalos entre timestamps de vsync, pero una campaña a
60 Hz reveló que su ventana incluía aproximadamente 21,3 s en lugar de los 20 s
declarados. La métrica v4 filtra por `rasterFinishWallTime`, registra la duración
real y descarta las campañas v2/v3 como evidencia comparativa.

Un smoke final ejecutado sin cargador detectó 60 Hz en lugar de los 144 Hz de
los smokes anteriores. Sus tiempos se consideran no comparables y no forman
parte de ninguna campaña; el caso valida la necesidad de registrar y fijar el
modo de energía y la frecuencia antes de medir. La campaña v4 posterior a 60 Hz
se documenta en el informe enlazado al comienzo.
