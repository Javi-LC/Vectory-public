# Calidad adaptativa del atlas de texto bajo zoom

- Fecha y responsable: 2026-09-20, equipo Vectory
- Pregunta: ¿cómo conservar texto nítido al ampliar el lienzo sin reconstruir el
  atlas durante el gesto ni pagar siempre el coste de la máxima resolución?
- Estado: prototipo funcional, validación visual en Windows y campaña completa
  en Realme 5 Pro; falta validar el fallback híbrido en POCO X6 Pro.

## Hipótesis

Una caché raster puede mantener la interacción fluida si conserva su resolución
durante el gesto y cambia de nivel únicamente después de que el zoom se haya
estabilizado. Una pequeña histéresis debería impedir reconstrucciones repetidas
al oscilar cerca de un umbral.

## Propuesta implementada

La variante `cached_text_atlas_adaptive_no_effects` usa tres niveles discretos:
1,5x, 3x y 6x. La demanda se calcula como:

```text
píxeles de pantalla por unidad lógica = devicePixelRatio * viewScale
```

- Se sube de nivel cuando la demanda supera el 90 % de la resolución actual.
- Se baja cuando cae por debajo del 70 % del nivel inferior.
- Durante la interacción se conserva el atlas existente.
- Tras 150 ms sin interacción se construye el nivel recomendado y se sustituye
  de forma atómica.
- Una revisión nueva cancela lógicamente cualquier resultado obsoleto.
- Si la demanda supera el 90 % de 6x, la métrica declara
  `atlas_quality_resolution_limited=true` en vez de ocultar la limitación.

Ejemplos esperados con la escala 0,64 del fixture:

| Entorno | Demanda | Nivel inicial |
|---|---:|---:|
| Windows, DPR 1,25 | 0,80 | 1,5x |
| Realme 5 Pro, DPR 3 | 1,92 | 3x |
| Realme 5 Pro, zoom 1,0 | 3,00 | 6x tras el reposo |

En un dispositivo DPR 3, la resolución máxima empezaría a declararse limitada
por encima de una escala aproximada de 1,8. Esa señal exige otra estrategia
antes de prometer nitidez ilimitada.

## Método y muestra inicial

Se ejecutó un proceso release por variante en Windows, con superficie física de
1280 x 720, pantalla de 60 Hz, DPR 1,25 y una GTX 1650. Se comparó el atlas
adaptativo, que eligió 1,5x, con la referencia fija de 3x. Ambos usaron 200
objetos y el mismo ejecutable.

| Métrica | Adaptativo 1,5x | Fijo 3x |
|---|---:|---:|
| Páginas | 1 | 3 |
| Textura RGBA estimada | 2,440 MiB | 8,434 MiB |
| Build frío | 14,789 ms | 60,379 ms |
| Pipeline p95 | 6,650 ms | 6,647 ms |
| Pipeline p99 | 11,073 ms | 10,631 ms |
| Frames internos >16,67 ms | 0 | 0 |
| Intervalo visible máximo | 19,517 ms | 19,251 ms |

Los informes locales son:

- `flutter-v8-cached_text_atlas_adaptive_no_effects-20260920-161806-run-01.txt`
- `flutter-v8-cached_text_atlas_no_effects-20260920-161851-run-01.txt`

## Hallazgos

- **Hallazgo:** en este smoke, 1,5x redujo un 71,1 % la memoria de textura
  estimada y un 75,5 % el tiempo de construcción fría frente a 3x.
- **Hallazgo:** el pipeline p95 fue prácticamente idéntico; el beneficio medido
  está en coste de caché, no en throughput de la escena ya caliente.
- **Hallazgo:** la política, la histéresis y el bloqueo durante interacción están
  cubiertos por pruebas unitarias.
- **Hipótesis:** 1,5x conserva suficiente nitidez en esta pantalla y escala. Las
  métricas temporales no pueden validar esa calidad visual.

## Inspección visual en Windows

El script `capture_atlas_quality.ps1` generó nueve PNG combinando atlas 1,5x,
3x y 6x con zoom 0,75x, 1,25x y 2x. La matriz definitiva se capturó desde el
commit `abaeb27`, con `working_tree_dirty=false`, y quedó localmente en
`portfolio-local/atlas-quality-20260920-163205`.

- **Hallazgo:** a zoom 0,75x, 1,5x conserva una apariencia comparable a 3x y 6x
  en el fixture y pantalla observados.
- **Hallazgo:** a zoom 1,25x y 2x, 1,5x muestra texto visiblemente más blando.
- **Hallazgo:** 3x y 6x no presentan una diferencia perceptible clara incluso a
  zoom 2x en esta pantalla.
- **Interpretación:** los dos cambios relevantes coinciden con la política. Con
  DPR 1,25, zoom 0,75 produce una demanda de 0,938 y permanece en 1,5x; zoom
  1,25 produce 1,563 y promueve a 3x. A zoom 2 la demanda es 2,5 y 3x sigue
  dentro del margen del 90 %.

## Limitaciones

- La comparación temporal inicial de Windows tiene una sola ejecución por
  variante y no constituye una campaña estadística.
- La inspección perceptual corresponde a una sola pantalla Windows y a una
  captura del escritorio; no sustituye comprobar el dispositivo a distancia de
  uso ni una métrica objetiva de nitidez.
- El valor de reconstrucción de página de 50,149 ms en el proceso adaptativo
  ocurrió antes del warm-up y es demasiado ruidoso para comparar niveles.
- La prueba no cubre zoom táctil real, fuentes complejas ni cambios rápidos y
  repetidos entre niveles.
- Un atlas completo a 6x puede aproximarse a cuatro veces la memoria de 3x. No
  conviene generalizarlo a toda la escena sin visibilidad, paginado y expulsión.

## Transición de calidad en Realme 5 Pro

El Realme se midió a 1080 x 2340, DPR 3, 60 Hz, alimentación USB, sin ahorro de
energía y con Impeller OpenGLES. El escenario termina un zoom a escala 1,0 a los
cinco segundos, espera 150 ms y observa una ventana alineada alrededor del
cambio recomendado de 3x a 6x.

Un smoke estable sin transición eligió correctamente 3x para demanda 1,92 y
obtuvo pipeline p95 de 10,557 ms y p99 de 11,404 ms, sin frames internos sobre
16,67 ms. Después se compararon tres estrategias:

| Estrategia | Muestra | Caché adicional | Trabajo de transición | Intervalo máximo |
|---|---:|---:|---:|---:|
| Atlas 6x completo | 10 procesos | 27,826 MiB, 10 páginas | 149,476 ms mediana | 41,663 ms mediana; 16,744–50,000 ms |
| Overlay visible 6x/1024 | 1 smoke | 7,513 MiB, 3 páginas/54 etiquetas | 49,876 ms | 49,952 ms |
| Overlay visible 6x/512 pausado | 1 smoke | 7,513 MiB, 11 páginas/54 etiquetas | 343,018 ms | 33,335 ms |
| Texto vivo visible sobre atlas 3x | 10 procesos | 0 MiB; conserva 7,327 MiB | cambio de ruta, sin build | 16,761 ms global mediano |

La campaña del atlas completo está en
`portfolio-local/benchmark-runs/android-suite-20260920-164319`. Sus percentiles
globales parecían sanos —pipeline p95 10,561 ms y p99 11,431 ms—, pero la
ventana alineada reveló un máximo de pipeline mediano de 31,976 ms y saltos de
33–50 ms en siete de diez procesos. La sustitución atómica evitó contenido
incompleto, no el coste de rasterización y subida.

Limitar el atlas a las 54 etiquetas visibles redujo memoria y trabajo total,
pero no eliminó el peor frame. Dividirlo en 11 páginas de 512 px y ceder 17 ms
entre ellas bajó el salto de unos 50 a 33 ms a cambio de 343 ms de espera. Son
smokes diagnósticos, no campañas, y ambos enfoques se descartan por ahora.

La alternativa híbrida mantiene el atlas 3x y, cuando la demanda pide más
resolución, pinta directamente los 54 `TextPainter` ya maquetados y visibles.
La campaña 10/10 está en
`portfolio-local/benchmark-runs/android-suite-20260920-225759`:

- pipeline p95 mediano de 10,912 ms y p99 de 11,668 ms;
- máximo de pipeline alineado mediano de 13,181 ms, rango 12,009–14,206 ms;
- intervalo alineado mediano de 16,676 ms, rango 16,668–16,713 ms;
- máximo global mediano de 16,761 ms, rango 16,715–16,827 ms;
- un único frame interno sobre 16,67 ms entre los diez procesos;
- RSS mediana de 153,7 MB y solo los 7,327 MiB del atlas 3x estable.

**Hallazgo:** en el hardware suelo, regenerar una caché raster 6x después del
zoom introduce jank aunque se limite al viewport y se fragmente. Pintar texto
visible ya maquetado conserva nitidez y cadencia en este fixture.

## Fallback híbrido en POCO X6 Pro a 120 Hz

La misma variante se repitió en el POCO a 1220 x 2712, DPR 3 y 120 Hz, con
Impeller Vulkan. Los diez procesos confirmaron la frecuencia nativa, ahorro de
energía desactivado, estado térmico 0 y temperatura estable de 36,0–36,1 °C.
Una desconexión ADB transitoria detuvo la quinta ejecución; la suite se reanudó
sin sobrescribir los cuatro informes válidos y completó únicamente los seis
restantes. El conjunto final está en
`portfolio-local/benchmark-runs/android-suite-20260920-230755`.

- pipeline p95 mediano de 5,122 ms y p99 de 5,781 ms;
- máximo de pipeline alineado mediano de 5,434 ms, rango 3,958–10,177 ms;
- intervalo alineado mediano de 8,383 ms, rango 8,342–8,487 ms;
- máximo global mediano de 16,608 ms, rango 8,474–24,917 ms;
- 23 frames internos sobre 8,33 ms y uno sobre 16,67 ms entre 24.076 frames;
- tres intervalos visibles sobre 16,67 ms entre 24.066 muestras;
- RSS mediana de 247,6 MB y atlas 3x de 9,022 MiB.

**Hallazgo:** el cambio a texto vivo no coincide con los saltos visibles: su
ventana permanece alrededor de un periodo de 120 Hz en los diez procesos. Los
dos máximos globales cercanos a 24,9 ms aparecen fuera de la transición y son
coherentes con la cola aislada ya observada en el baseline del POCO.

**Hallazgo:** el fallback conserva margen p95 a 120 Hz y evita construir 6x en
los dos Android medidos. No demuestra 120 FPS bloqueados por los eventos
globales aislados, pero elimina la transición de calidad como causa de jank.

## Recomendación y próximo experimento

Mantener 1,5x y 3x como niveles raster del prototipo. Cuando la demanda supere
el margen de 3x, usar temporalmente texto vivo visible en vez de construir un
atlas 6x completo. Las campañas Realme y POCO respaldan esta ruta para 54
etiquetas visibles. Falta validarla con una secuencia táctil real y texto más
complejo antes de integrarla como política definitiva.

Si una escena real hace inviable el texto vivo, una caché de alta resolución
necesitará trabajo raster fuera del camino crítico, prioridad por viewport y un
límite de memoria/LRU; dividir páginas en el mismo raster thread no ha bastado.
No hay todavía una decisión tecnológica ni un ADR nuevo.
