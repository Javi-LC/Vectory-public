# Benchmark Rust + Vello en Windows - referencia geométrica

Fecha: 2026-09-18
Estado: **Hallazgo limitado; investigación en curso**

## Pregunta

¿Una ruta Rust + Vello/wgpu ofrece una ventaja clara frente a Flutter para el
coste base de la geometría vectorial del fixture de 200 objetos?

## Método

- Rust 1.98.1 estable, Vello 0.10.0 y wgpu 29.0.4.
- Build release nativo de Windows, backend D3D12 explícito.
- NVIDIA GeForce GTX 1650; Windows 10.0.26200.9457.
- Ventana física fija de 1280 x 720 px.
- Los mismos 200 bounds, formas, rotaciones, culling, cámara automática,
  selección y tiradores que la variante Flutter `geometry_only`.
- Dos segundos de calentamiento y veinte segundos medidos por proceso.
- Diez procesos consecutivos.

La cadencia usa el intervalo entre solicitudes de frame con VSync. El trabajo
CPU activo suma construcción de escena, `render_to_texture` y blit/present, pero
excluye la espera de adquisición de superficie. `device.poll(Poll)` no espera a
que la GPU termine, por lo que no existe todavía una duración GPU válida.

## Resultados por ejecución

| Run | Frames | Intervalo p95 | Intervalo p99 | Máximo | Escena p95 | Render p95 | CPU activa p95 | >8,33 ms | >16,67 ms | RSS MB |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 2.878 | 7,566 | 7,916 | 9,384 | 0,294 | 2,514 | 4,452 | 7 | 0 | 186,3 |
| 2 | 2.871 | 7,679 | 8,176 | 57,853 | 0,236 | 2,421 | 4,272 | 21 | 1 | 186,2 |
| 3 | 2.878 | 7,547 | 8,520 | 10,230 | 0,319 | 2,945 | 5,402 | 36 | 0 | 188,1 |
| 4 | 2.879 | 7,567 | 8,597 | 11,356 | 0,385 | 3,152 | 5,617 | 47 | 0 | 198,6 |
| 5 | 2.878 | 7,754 | 8,724 | 11,182 | 0,377 | 3,338 | 5,930 | 56 | 0 | 198,8 |
| 6 | 2.878 | 7,439 | 8,046 | 10,982 | 0,245 | 2,069 | 3,807 | 26 | 0 | 199,4 |
| 7 | 2.878 | 7,500 | 8,292 | 10,761 | 0,303 | 2,975 | 5,441 | 26 | 0 | 198,8 |
| 8 | 2.878 | 8,100 | 9,413 | 11,075 | 0,394 | 3,291 | 5,847 | 127 | 0 | 199,0 |
| 9 | 2.878 | 7,502 | 8,922 | 11,547 | 0,249 | 2,613 | 4,418 | 57 | 0 | 197,9 |
| 10 | 2.583 | 10,250 | 26,604 | 231,819 | 0,302 | 5,300 | 7,931 | 247 | 62 | 188,6 |

Todas las duraciones están en milisegundos.

## Consolidado

| Métrica | Resultado |
|---|---:|
| Frames medidos | 28.479 |
| Intervalo p50, mediana entre ejecuciones | 6,942 ms |
| Intervalo p95, mediana | 7,567 ms |
| Intervalo p99, mediana | 8,559 ms |
| Construcción de escena p95, mediana | 0,303 ms |
| `render_to_texture` p95, mediana | 2,960 ms |
| CPU activa p95, mediana | 5,422 ms |
| Intervalos dentro de 16,67 ms | 99,78 % |
| Intervalos dentro de 8,33 ms | 97,72 % |
| RSS, mediana | 198,25 MB |

## Comparación prudente con Flutter

La única ejecución Flutter `geometry_only` obtuvo build p95 de 0,880 ms,
raster p95 de 3,164 ms, pipeline p95 de 3,485 ms y RSS de 131,4 MB. En Vello,
las medianas aproximadas más cercanas fueron 0,303 ms para construir escena,
2,960 ms para `render_to_texture` y 5,422 ms de CPU activa.

No son etapas equivalentes: Flutter entrega tiempos internos de su pipeline;
Vello mide paredes alrededor de llamadas CPU y la cadencia presentada. Tampoco
se registraron resolución, GPU efectiva ni backend en aquella pasada Flutter.
Los números solo permiten afirmar que ambas rutas manejan con holgura la
geometría base en este equipo; no permiten declarar un ganador.

## Hallazgos

- **Hallazgo:** nueve de diez ejecuciones no tuvieron ningún intervalo superior
  a 16,67 ms; una anomalía concentró 62 de los 63 intervalos tardíos.
- **Hallazgo:** la geometría y construcción de escena no son el riesgo dominante
  observado en ninguno de los dos prototipos.
- **Hallazgo:** Rust/Vello no muestra en este experimento una ventaja que por sí
  sola justifique asumir el coste de un motor y shell propios.
- **Hipótesis:** una ruta especializada podría aportar valor en invalidación,
  efectos o documentos densos, pero debe probarse con S2 completo y S3.

## Limitaciones

- La campaña v2 no tenía timestamps GPU ni trazas de la anomalía de 231,819 ms.
- La campaña se ejecutó en GPU dedicada, no en hardware suelo de gama media.
- Flutter `geometry_only` solo tiene una repetición y no fijó la misma ventana,
  GPU ni backend.
- Vello todavía no implementa aquí texto, raster, clipping, blur ni capas.
- No se midieron entrada, energía, tamaño de distribución ni productividad.

## Próximo experimento

1. Añadir timestamps GPU y conservar datos crudos automáticamente.
2. Repetir Flutter `geometry_only` a 1280 x 720 con GPU/backend registrados.
3. Implementar una variante equivalente a `cached_text_no_effects`.
4. Solo después estudiar efectos y una posible arquitectura híbrida.

No se propone un ADR de selección tecnológica con esta campaña.

## Addendum: instrumentación GPU v3

Una revisión posterior activó el profiler interno fijado a Vello 0.10.0. Un
smoke test `geometry_only` obtuvo GPU p95 de 1,015 ms para los pases de
`render_to_texture`. La misma escena consumió 265,2 MB con profiler y 198,2 MB
sin profiler, por lo que las campañas de memoria deben desactivarlo.

Este dato confirma que la geometría base deja margen GPU, pero una ejecución no
sustituye la campaña. Los resultados con texto cacheado están en
[su informe específico](rust-vello-cached-text-windows-2026-09-18.md).
