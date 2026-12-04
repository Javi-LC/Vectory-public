# Efectos sobre la ruta híbrida de texto en Android

- Fecha: 2026-09-20
- Estado: campañas POCO y Realme completas.
- Pregunta: ¿mantiene margen la estrategia atlas 3x/texto vivo al reactivar
  sombras, blur y capas temporales?

## Método

Se compararon campañas independientes de diez procesos release, con y sin
efectos, en el POCO X6 Pro y el Realme 5 Pro. Todas usan el mismo fixture de 200
objetos, atlas 3x y fallback a los 54 `TextPainter` visibles después de un zoom
a escala 1,0. La única diferencia de cada pareja es que la variante con efectos
reactiva:

- sombra con blur en uno de cada once nodos;
- `saveLayer` con opacidad en uno de cada siete nodos.

Cada proceso contiene 2 s de warm-up y 20 s medidos. El POCO confirmó 120 Hz e
Impeller Vulkan; el Realme confirmó 60 Hz e Impeller OpenGLES. Ambos mantuvieron
el ahorro desactivado y estado térmico 0. La campaña POCO con efectos registró
36,2 °C en nueve procesos y 36,9 °C en uno. El Realme permaneció entre 30,5 y
31,4 °C, conectado a corriente y con batería al 100 %.

Datos locales:

- POCO sin efectos: `android-suite-20260920-230755`;
- POCO con efectos: `android-suite-20260920-231856`;
- Realme sin efectos: `android-suite-20260920-225759`;
- Realme con efectos: `android-suite-20260920-232936`.

## Resultados POCO X6 Pro

| Métrica mediana | Sin efectos | Con efectos | Cambio |
|---|---:|---:|---:|
| Pipeline p95 | 5,122 ms | 6,310 ms | +23,2 % |
| Pipeline p99 | 5,781 ms | 7,230 ms | +25,1 % |
| Raster p95 | 5,117 ms | 6,309 ms | +23,3 % |
| Build p95 | 2,976 ms | 2,214 ms | -25,6 % |
| Pipeline máximo alineado | 5,434 ms | 6,901 ms | +27,0 % |
| Intervalo máximo alineado | 8,383 ms | 8,368 ms | sin cambio material |
| Intervalo máximo global | 16,608 ms | 16,598 ms | sin cambio material |
| Frames internos >8,33 ms | 23 / 24.076 | 48 / 24.097 | +25 eventos |
| Frames internos >16,67 ms | 1 | 0 | — |
| Intervalos visibles >16,67 ms | 3 | 0 | — |
| RSS | 247,6 MB | 250,45 MB | +2,85 MB |

La campaña con efectos obtuvo un máximo global de 16,626 ms. En la ventana de
la transición, el pipeline máximo tuvo rango 6,449–8,654 ms y el intervalo
visible 8,322–8,438 ms.

## Resultados Realme 5 Pro

| Métrica mediana | Sin efectos | Con efectos | Cambio |
|---|---:|---:|---:|
| Pipeline p95 | 10,912 ms | 13,534 ms | +24,0 % |
| Pipeline p99 | 11,668 ms | 14,524 ms | +24,5 % |
| Raster p95 | 10,908 ms | 13,534 ms | +24,1 % |
| Build p95 | 8,342 ms | 8,653 ms | +3,7 % |
| Pipeline máximo alineado | 13,181 ms | 16,497 ms | +25,2 % |
| Intervalo máximo alineado | 16,676 ms | 16,699 ms | sin cambio material |
| Intervalo máximo global | 16,761 ms | 16,778 ms | sin cambio material |
| Frames internos >16,67 ms | 1 / 12.003 | 16 / 12.004 | +15 eventos |
| RSS | 153,70 MB | 172,95 MB | +19,25 MB |

El máximo visible de cada proceso quedó entre 16,728 y 16,968 ms: cruzar el
umbral literal de 16,67 ms es frecuente por la pequeña oscilación alrededor
del periodo nominal del panel, pero no apareció ningún intervalo de dos
refrescos cercano a 33,33 ms. En la ventana de transición, el pipeline máximo
tuvo rango 16,079–21,062 ms y el intervalo visible 16,669–16,734 ms.

## Hallazgos

- **Hallazgo:** estos efectos aumentan principalmente el coste raster; pipeline
  p95 y p99 crecen aproximadamente un 23–25 %.
- **Hallazgo:** el menor build p95 de la campaña con efectos no tiene una causa
  atribuible en este experimento y se trata como variación entre ejecuciones.
- **Hallazgo:** el p95 de 6,310 ms conserva 2,02 ms de margen frente al periodo
  nominal de 8,33 ms del POCO.
- **Hallazgo:** en el Realme, el p95 de 13,534 ms conserva 3,136 ms frente al
  periodo de 16,67 ms; el p99 de 14,524 ms también queda dentro del presupuesto.
- **Hallazgo:** el coste relativo del pipeline es muy parecido en ambos
  dispositivos, aproximadamente +24–25 %, y vuelve a concentrarse en raster.
- **Hallazgo:** el fallback de texto no introduce un salto visible con efectos;
  los veinte intervalos alineados permanecen cerca de un periodo en sus
  respectivas pantallas.
- **Hallazgo:** no hubo intervalos globales sobre 16,67 ms en la campaña POCO
  con efectos. No se interpreta como mejora causada por los efectos, sino como
  variación de la cola entre campañas independientes.
- **Hallazgo:** el incremento de RSS mediana fue de 2,85 MB en el POCO y 19,25
  MB en el Realme. La causa de la diferencia no queda aislada por este fixture.

## Limitaciones

- La comparación no alternó variantes ni aleatorizó el orden.
- El fixture contiene efectos representativos pero modestos; no equivale aún a
  una interfaz completa de glassmorphism con grandes superficies solapadas.
- No hay medición GPU separada ni energía consumida.
- No cubre todavía una secuencia táctil real.

## Recomendación

Mantener los efectos como contenido presupuestado, no como decoración global.
Ambos dispositivos cumplen en este fixture y la ruta híbrida puede avanzar,
pero el Realme dispone de menos holgura ante una escena adversa con superficies
de blur mayores. El siguiente control debe cubrir una secuencia táctil real y
consumo de energía antes de cerrar el ADR tecnológico.
