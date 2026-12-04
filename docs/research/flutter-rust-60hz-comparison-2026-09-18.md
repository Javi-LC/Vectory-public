# Comparación Flutter y Rust/Vello a 60 Hz

Fecha: 2026-09-18

Estado: **hallazgo limitado; no selecciona tecnología**

> Esta campaña usa la GTX 1650. La repetición posterior está en la
> [comparación sobre Intel UHD](flutter-rust-integrated-gpu-60hz-2026-09-18.md).

## Pregunta

¿Existe una diferencia estructural entre el canvas Flutter y la referencia
Rust/Vello que impida sostener el suelo de experiencia de 60 FPS en el equipo
Windows disponible?

## Condiciones

- Acer Aspire A715-75G, Intel Core i5-10300H y 15,8 GiB de RAM.
- Pantalla integrada LGD065A, 1920 x 1080 y 60 Hz.
- Alimentación de red y plan de energía Equilibrado durante toda la campaña.
- NVIDIA GeForce GTX 1650 confirmada por ambos ejecutables.
- Área cliente física fija de 1280 x 720 px.
- Procesos release independientes, 2 s de calentamiento y 20 s medidos.
- Diez procesos por motor y variante.
- Flutter 3.47.4/Dart 3.13.3; Vello 0.10.0/wgpu sobre D3D12.

Se compararon `geometry_only` y `cached_text_no_effects`. La segunda añade 200
etiquetas precalculadas y 40 imágenes recortadas sin blur ni capas temporales.

## Corrección del instrumento Flutter

La primera serie Flutter v3 a 60 Hz registró aproximadamente 21,3 s de samples
dentro de una ventana nominal de 20 s. `FrameTiming` entrega lotes retrasados y
el límite basado en el timestamp de vsync del scheduler no compartía una base
segura para filtrar los lotes ya recibidos.

La métrica v4 selecciona frames mediante `rasterFinishWallTime`, registra la
ventana real y espera el último lote. Las veinte ejecuciones v4 midieron ventanas
entre 19.989,7 y 20.012,9 ms. La serie v3 se conserva localmente como evidencia
del fallo, pero se excluye por completo de los resultados siguientes.

## Cadencia observada

Cada celda muestra la mediana de la métrica entre diez procesos.

| Métrica | Flutter geometría | Vello geometría | Flutter texto/raster | Vello texto/raster |
|---|---:|---:|---:|---:|
| Frames totales | 12.024 | 11.995 | 12.107 | 11.992 |
| Intervalo p50 | 16,675 ms | 16,678 ms | 16,675 ms | 16,675 ms |
| Intervalo p95 | 16,676 ms | 17,357 ms | 16,675 ms | 17,262 ms |
| Intervalo p99 | 17,087 ms | 18,407 ms | 17,958 ms | 18,139 ms |
| Mediana del máximo por proceso | 17,120 ms | 20,230 ms | 17,992 ms | 20,178 ms |

El máximo de cualquier proceso fue 18,682 ms en Flutter y 21,348 ms en Vello.
Ninguno se acercó a dos periodos completos de la pantalla (~33,3 ms), por lo
que no se observó un frame perdido completo en estas series.

Los contadores estrictos `>16.67 ms` no se usan para clasificar frames perdidos:
la cadencia nominal observada de la pantalla es 16,675 ms y supera ese literal
por redondeo. Los percentiles y máximos conservan la información útil.

## Coste interno

Las métricas de las dos implementaciones describen tramos diferentes y no deben
restarse entre sí. Son útiles para localizar el coste dentro de cada candidato.

### Flutter

| Métrica mediana | Geometría | Texto/raster |
|---|---:|---:|
| Build p95 | 1,156 ms | 2,276 ms |
| Raster p95 | 6,646 ms | 9,491 ms |
| Pipeline p95 (`max(build,raster)`) | 6,646 ms | 9,571 ms |
| Pipeline p99 | 9,094 ms | 14,089 ms |
| Frames de pipeline sobre 16,67 ms | 0 / 12.024 | 11 / 12.107 |
| RSS mediana | 125,75 MB | 130,35 MB |

Añadir texto e imágenes elevó pipeline p95 aproximadamente un 44,0 %. Aun así,
pipeline p99 quedó por debajo de 16,67 ms y el 99,91 % de los frames de la
variante con contenido mantuvo build/raster dentro de ese presupuesto.

### Rust/Vello

| Métrica mediana | Geometría | Texto/raster |
|---|---:|---:|
| Construcción de escena p95 | 0,362 ms | 0,526 ms |
| `render_to_texture` CPU p95 | 4,115 ms | 4,640 ms |
| CPU activa p95 | 7,639 ms | 7,982 ms |
| GPU Vello p95 | 1,814 ms | 2,397 ms |
| GPU Vello p99 | 1,861 ms | 2,479 ms |
| RSS mediana con profiler GPU | 271,30 MB | 275,30 MB |

El contenido elevó CPU activa p95 aproximadamente un 4,5 % y GPU p95 un 32,1 %.
La GPU conserva margen amplio para 60 Hz. El RSS incluye buffers del profiler;
no es comparable directamente con Flutter ni con las ejecuciones Vello sin
instrumentación.

## Hallazgos

- **Hallazgo:** ambos prototipos sostuvieron la cadencia de la pantalla de 60 Hz
  en estas dos variantes y en este equipo.
- **Hallazgo:** la geometría base no justifica sustituir Flutter por un motor
  Rust/Vello especializado.
- **Hallazgo:** texto e imágenes cacheados penalizan más el pipeline Flutter que
  la CPU activa de Vello, pero Flutter conserva margen suficiente a 60 Hz.
- **Hallazgo:** Vello ofrece visibilidad GPU directa y tiempos GPU bajos, a cambio
  de mayor complejidad de integración, texto y ciclo de aplicación.
- **Hallazgo:** la instrumentación del propio benchmark necesitó una corrección;
  validar duración y número de frames fue tan importante como medir percentiles.

## Limitaciones

- Pantalla de 60 Hz: no permite validar el objetivo de 120 FPS.
- Un solo portátil y GPU dedicada; la iGPU se estudia en una campaña separada.
- El orden no se aleatorizó, por lo que puede existir sesgo térmico.
- No se repitió aquí la escena completa con blur y capas.
- Los motores de texto no son equivalentes ni cubren shaping complejo, fallback,
  IME o edición real.
- El profiler GPU Vello eleva RSS; la memoria requiere una campaña homogénea sin
  instrumentación para comparación directa.
- Android continúa sin medir.

## Conclusión y siguiente puerta

No hay evidencia para migrar el motor a Rust/Vello. Flutter continúa como
candidato principal y Vello como referencia/posible vía de escape especializada.
Antes de decidir tecnología se debe medir Flutter en Android de gama media,
completar la escena con efectos y recuperar una campaña a 120/144 Hz cuando
exista una pantalla adecuada.
