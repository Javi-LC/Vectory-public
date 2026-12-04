# Rust + Vello con texto cacheado en Windows

Fecha: 2026-09-18
Estado: **Hallazgo limitado; investigación en curso**

## Pregunta

¿Cómo cambia la referencia Rust + Vello al añadir los textos e imágenes de la
variante Flutter `cached_text_no_effects`, y cuánto tiempo emplea realmente la
GPU dentro del renderizador?

## Método

- Rust 1.98.1 estable, Vello 0.10.0, wgpu 29.0.4 y wgpu-profiler 0.27.0.
- Release nativo de Windows, D3D12, NVIDIA GeForce GTX 1650.
- Windows 10.0.26200.9457 y ventana física de 1280 x 720 px.
- Fixture determinista de 200 objetos con geometría, 200 etiquetas cacheadas y
  40 imágenes checkerboard recortadas; sin blur ni capas de efectos.
- Segoe UI Semibold del sistema, tamaño 13, con mapeo latino y avances
  precalculados. No es todavía layout tipográfico de producción.
- Dos segundos de calentamiento y veinte medidos en diez procesos.
- Timestamps GPU para los pases internos de `render_to_texture`; no incluyen
  blit, composición ni presentación.

## Resultados por ejecución

| Run | Frames | Intervalo p95 | Intervalo p99 | Máximo | Escena p95 | CPU activa p95 | GPU p95 | GPU p99 | >8,33 ms | >16,67 ms | RSS MB |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 2.878 | 7,668 | 9,210 | 12,059 | 0,356 | 4,193 | 1,378 | 1,484 | 66 | 0 | 270,1 |
| 2 | 2.879 | 7,652 | 9,149 | 11,245 | 0,351 | 4,409 | 1,298 | 1,444 | 52 | 0 | 256,6 |
| 3 | 2.878 | 7,650 | 9,334 | 14,037 | 0,349 | 4,143 | 1,372 | 1,477 | 69 | 0 | 269,6 |
| 4 | 2.878 | 7,663 | 9,157 | 13,473 | 0,333 | 4,028 | 1,378 | 1,498 | 61 | 0 | 269,1 |
| 5 | 2.838 | 7,734 | 9,669 | 150,906 | 0,368 | 4,447 | 1,346 | 1,491 | 90 | 8 | 269,0 |
| 6 | 2.878 | 7,605 | 8,790 | 12,494 | 0,347 | 4,325 | 1,378 | 1,444 | 45 | 0 | 269,8 |
| 7 | 2.878 | 7,581 | 8,652 | 12,195 | 0,305 | 3,948 | 1,386 | 1,491 | 40 | 0 | 270,2 |
| 8 | 2.878 | 7,671 | 9,202 | 12,068 | 0,366 | 4,380 | 1,348 | 1,431 | 74 | 0 | 270,0 |
| 9 | 2.878 | 7,623 | 9,022 | 11,849 | 0,315 | 3,844 | 1,362 | 1,470 | 56 | 0 | 270,1 |
| 10 | 2.878 | 7,592 | 8,875 | 12,357 | 0,298 | 3,564 | 1,360 | 1,408 | 45 | 0 | 269,4 |

Todas las duraciones están en milisegundos. El RSS de esta tabla incluye el
profiler GPU.

## Consolidado

| Métrica | Resultado |
|---|---:|
| Frames medidos | 28.741 |
| Intervalo p50, mediana entre ejecuciones | 6,947 ms |
| Intervalo p95, mediana | 7,651 ms |
| Intervalo p99, mediana | 9,153 ms |
| Construcción de escena p95, mediana | 0,348 ms |
| CPU activa p95, mediana | 4,168 ms |
| GPU p50, mediana | 0,842 ms |
| GPU p95, mediana | 1,367 ms |
| GPU p99, mediana | 1,474 ms |
| Intervalos dentro de 16,67 ms | 99,97 % |
| Intervalos dentro de 8,33 ms | 97,92 % |
| RSS con profiler, mediana | 269,7 MB |

Una ejecución adicional sin profiler midió 203,4 MB. En el mismo binario,
`geometry_only` midió 198,2 MB: el contenido cacheado añadió aproximadamente
5,2 MB, mientras los buffers del profiler explican cerca de 66 MB adicionales.

## Comparación prudente con Flutter

La ejecución Flutter `cached_text_no_effects` obtuvo build p95 de 1,008 ms,
raster p95 de 4,192 ms, pipeline p95 de 4,193 ms, el 99,62 % del pipeline bajo
8,33 ms y 121,1 MB RSS.

Rust/Vello obtuvo 0,348 ms de construcción de escena, 4,168 ms de CPU activa y
1,367 ms GPU p95. La similitud entre CPU activa de Vello y pipeline Flutter es
llamativa, pero no constituye equivalencia: las fronteras instrumentadas son
distintas. Del mismo modo, el timestamp GPU de Vello no se puede comparar
directamente con `rasterDuration` de Flutter.

## Hallazgos

- **Hallazgo:** texto e imágenes cacheados solo añadieron unos 0,352 ms al GPU
  p95 frente al smoke geométrico instrumentado.
- **Hallazgo:** el coste GPU permaneció estable incluso cuando una pausa externa
  produjo un intervalo de 150,906 ms; el máximo GPU de ese run fue 2,138 ms.
- **Hallazgo:** Vello deja mucho margen GPU en esta escena, pero la cadencia
  visible continúa limitada principalmente por presentación y scheduling.
- **Hallazgo:** Flutter ya logra un pipeline p95 prácticamente igual al trabajo
  CPU activo de esta referencia, con menor RSS observado.
- **Hipótesis:** Rust/Vello podría aportar valor en escenas densas o efectos,
  pero no existe todavía evidencia que compense su mayor coste de integración.

## Limitaciones

- El layout simple solo cubre estas etiquetas latinas; no sustituye shaping,
  fallback, bidi, IME ni edición mediante Parley u otro motor.
- Solo existe una medición Flutter de esta variante y no comparte ventana,
  GPU/backend ni timestamps equivalentes.
- El profiler de Vello es API interna fijada a 0.10.0 y aumenta el RSS.
- La GTX 1650 no representa hardware suelo ni Android de gama media.
- No se han comparado blur, sombras, documentos densos, entrada ni energía.

## Recomendación

No migrar el motor por esta evidencia. Mantener Rust/Vello como referencia y
posible escape hatch, alinear primero el benchmark Flutter a 1280 x 720 con GPU
registrada y probar hardware integrado. Después, solo si aparece un límite real,
comparar efectos o S3 con una implementación especializada.

No se propone un ADR de selección tecnológica con esta campaña.
