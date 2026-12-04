# Comparación Flutter y Rust/Vello en gráfica integrada a 60 Hz

Fecha: 2026-09-18

Estado: **hallazgo limitado; no selecciona tecnología**

## Pregunta

¿Mantienen Flutter y la referencia Rust/Vello el suelo de 60 FPS al mover el
mismo fixture desde la GTX 1650 a la Intel UHD integrada del portátil?

## Condiciones

- Acer Aspire A715-75G, Intel Core i5-10300H y 15,8 GiB de RAM.
- Intel UHD Graphics confirmada en la salida de cada ejecutable.
- Pantalla integrada LGD065A, 1920 x 1080 y 60 Hz.
- Alimentación de red y plan de energía Equilibrado.
- Área cliente física fija de 1280 x 720 px.
- Procesos release independientes, 2 s de calentamiento y 20 s medidos.
- Diez procesos por motor y variante.
- Flutter 3.47.4/Dart 3.13.3; Vello 0.10.0/wgpu sobre D3D12.

Se compararon `geometry_only` y `cached_text_no_effects`. La segunda añade 200
etiquetas precalculadas y 40 imágenes recortadas, sin blur ni capas temporales.
Los datos GTX de contraste proceden de la
[campaña alineada a 60 Hz](flutter-rust-60hz-comparison-2026-09-18.md).

## Cadencia observada

Cada celda muestra la mediana de la métrica entre diez procesos.

| Métrica | Flutter geometría | Vello geometría | Flutter texto/raster | Vello texto/raster |
|---|---:|---:|---:|---:|
| Frames totales | 12.771 | 11.991 | 12.869 | 11.992 |
| Intervalo p50 | 16,675 ms | 16,704 ms | 16,675 ms | 16,680 ms |
| Intervalo p95 | 16,675 ms | 17,430 ms | 16,675 ms | 17,325 ms |
| Intervalo p99 | 16,676 ms | 17,960 ms | 16,676 ms | 17,776 ms |
| Mediana del máximo por proceso | 16,676 ms | 29,874 ms | 16,676 ms | 19,910 ms |
| Máximo de la campaña | 27,666 ms | 62,127 ms | 25,781 ms | 42,905 ms |

Flutter no alcanzó un intervalo de dos periodos de pantalla (~33,3 ms). Vello
sí lo hizo en cuatro de diez procesos de geometría y en dos de diez con
texto/raster. Son picos esporádicos: sus p99 agregados continúan cerca de un
periodo y no describen una degradación sostenida.

Los contadores literales `>16.67 ms` no clasifican frames perdidos, porque el
periodo nominal medido ronda 16,675 ms. Para detectar saltos completos se usan
los percentiles, máximos y el umbral aproximado de 33,3 ms.

## Coste interno

Las métricas Flutter y Vello cubren tramos distintos. Permiten diagnosticar cada
implementación, pero no declarar que un número de una columna equivale al de la
otra.

### Flutter

| Métrica mediana | Geometría | Texto/raster |
|---|---:|---:|
| Build p95 | 0,974 ms | 2,146 ms |
| Raster p95 | 4,841 ms | 8,541 ms |
| Pipeline p95 (`max(build,raster)`) | 4,847 ms | 8,541 ms |
| Pipeline p99 | 9,849 ms | 17,474 ms |
| Frames de pipeline sobre 16,67 ms | 0 / 12.771 | 220 / 12.869 |
| RSS mediana | 137,40 MB | 141,35 MB |

La cadencia presentada permaneció estable, pero el contenido elevó pipeline
p95 un 76,2 % y dejó un 1,71 % de frames internos por encima de 16,67 ms. El
p99 de texto/raster ya no conserva margen para una carga mayor, aunque esos
solapamientos no se transformaron en saltos completos de presentación en esta
escena.

### Rust/Vello

| Métrica mediana | Geometría | Texto/raster |
|---|---:|---:|
| Construcción de escena p95 | 0,467 ms | 0,758 ms |
| `render_to_texture` CPU p95 | 5,447 ms | 6,092 ms |
| CPU activa p95 | 7,402 ms | 8,075 ms |
| GPU Vello p95 | 9,734 ms | 11,475 ms |
| GPU Vello p99 | 10,303 ms | 12,012 ms |
| RSS mediana con profiler GPU | 760,75 MB | 774,55 MB |

Frente a la GTX, la GPU p95 aumentó aproximadamente 5,37 veces en geometría y
4,79 veces con texto/raster. La CPU activa p95 se mantuvo prácticamente igual,
por lo que el cambio observado está concentrado en la ruta GPU/presentación.

Se realizaron además dos smokes sin profiler únicamente para interpretar el
RSS: 674,6 MB en geometría y 678,2 MB con texto/raster. La instrumentación
explica alrededor de 86–96 MB, no la mayor parte del salto frente a la GPU
dedicada. En una iGPU, el proceso y el driver pueden mapear memoria compartida;
por ello RSS no equivale aquí a memoria física exclusiva ni es comparable de
forma directa con Flutter. Resolverlo requiere telemetría específica de
presupuesto y uso de memoria del adaptador.

## Hallazgos

- **Hallazgo:** Flutter sostuvo una cadencia de presentación estable a 60 Hz en
  ambas variantes sobre la Intel UHD.
- **Hallazgo:** Flutter con texto/raster agotó el margen interno en la cola
  p99; efectos, entrada real y una escena más densa siguen siendo riesgos.
- **Hallazgo:** Vello conservó p95/p99 próximos a 60 Hz, pero mostró seis
  procesos con al menos un intervalo de dos o más periodos de pantalla.
- **Hallazgo:** el tiempo GPU de Vello es mucho más sensible al cambio de GTX a
  Intel UHD que su CPU activa.
- **Hallazgo:** el RSS de Vello sobre iGPU está dominado por reservas o mapeos
  que esta métrica de proceso no puede atribuir con precisión.
- **Recomendación:** estos datos refuerzan mantener Flutter como candidato
  principal; no aportan una ventaja que justifique migrar a Rust/Vello.

## Limitaciones

- Un solo portátil y una sola iGPU; no representa toda la gama media.
- La pantalla de 60 Hz no permite validar el objetivo de 120 FPS.
- El orden de las ejecuciones no se aleatorizó y puede existir sesgo térmico.
- No se midieron blur, capas, shaping complejo, IME ni interacción real.
- Los motores de texto y las métricas internas no son equivalentes.
- El RSS de una iGPU no se puede interpretar como asignación física exclusiva.
- Android continúa sin medir.

## Conclusión y siguiente puerta

La geometría base y el contenido cacheado no justifican sustituir Flutter por
un motor Rust/Vello. Flutter supera esta puerta de 60 Hz en la Intel UHD, aunque
la cola de raster con contenido ya exige degradación visual y medición de la
escena completa. El siguiente experimento prioritario es Android real de gama
media; después quedan la ruta con efectos y una campaña a 120/144 Hz cuando
vuelva a estar disponible una pantalla adecuada.
