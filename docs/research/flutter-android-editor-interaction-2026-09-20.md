# Interacción de editor por fases en Android

- Fecha: 2026-09-20
- Estado: campañas Realme y POCO completas.
- Pregunta: ¿mantiene la ruta híbrida una cadencia estable al encadenar
  navegación, transformación y edición en lugar de repetir un movimiento
  sinusoidal uniforme?

## Método

Metric v9 ejecuta un guion determinista de 20 s sobre el fixture de 200 objetos
con atlas adaptativo, fallback a texto vivo y efectos activos:

1. 4 s de paneo a escala 0,64;
2. 4 s de zoom progresivo de 0,64 a 1,0;
3. 4 s de selección y arrastre del objeto 84;
4. 4 s de edición incremental de su etiqueta;
5. 4 s de reposo en el estado final.

Cada informe separa frames, build/raster/pipeline p95, pipeline p99/máximo e
intervalo visible máximo por fase. El guion reproduce el trabajo visual de las
interacciones, pero no inyecta eventos táctiles del sistema y por tanto no mide
latencia de entrada.

La campaña `android-suite-20260920-235021` contiene diez procesos release en
un Realme 5 Pro a 60 Hz con Impeller OpenGLES. La campaña
`android-suite-20260920-235921` repite el procedimiento en un POCO X6 Pro a 120
Hz con Impeller Vulkan. Ambas confirmaron ahorro desactivado y estado térmico
0, y no produjeron errores. El POCO pasó de 36,5 a 37,5 °C y permaneció ahí.

## Resultados Realme 5 Pro

| Fase | Frames medianos | Build p95 | Raster/pipeline p95 | Pipeline p99 | Pipeline máximo | Intervalo máximo |
|---|---:|---:|---:|---:|---:|---:|
| Paneo | 240 | 7,492 ms | 14,495 ms | 15,325 ms | 17,287 ms | 16,725 ms |
| Zoom | 240 | 6,644 ms | 13,370 ms | 13,983 ms | 15,623 ms | 16,731 ms |
| Selección/arrastre | 240 | 8,830 ms | 12,988 ms | 14,783 ms | 19,109 ms | 16,727 ms |
| Edición de texto | 240 | 9,120 ms | 12,692 ms | 14,198 ms | 15,750 ms | 16,728 ms |
| Reposo | 240 | 8,845 ms | 12,389 ms | 13,817 ms | 14,665 ms | 16,734 ms |

El pipeline global obtuvo p95 de 13,463 ms y p99 de 14,964 ms. Hubo 29 frames
internos sobre 16,67 ms entre 12.003, pero el intervalo visible máximo de cada
proceso quedó entre 16,734 y 16,951 ms: no apareció ningún salto de dos
refrescos cercano a 33,33 ms.

Al terminar el zoom, el cambio a texto vivo registró un pipeline máximo
alineado mediano de 18,733 ms y un intervalo visible de 16,694 ms. La cadencia
se mantuvo en un periodo aunque el trabajo interno cruzase puntualmente el
presupuesto.

## Resultados POCO X6 Pro

| Fase | Frames medianos | Build p95 | Raster/pipeline p95 | Pipeline p99 | Pipeline máximo | Intervalo máximo |
|---|---:|---:|---:|---:|---:|---:|
| Paneo | 481 | 1,822 ms | 6,021 ms | 6,650 ms | 9,486 ms | 16,581 ms |
| Zoom | 482 | 1,893 ms | 6,154 ms | 6,804 ms | 10,632 ms | 8,400 ms |
| Selección/arrastre | 481,5 | 2,879 ms | 5,895 ms | 6,721 ms | 8,835 ms | 8,450 ms |
| Edición de texto | 482 | 3,051 ms | 5,380 ms | 5,974 ms | 8,884 ms | 8,424 ms |
| Reposo | 481 | 2,945 ms | 5,366 ms | 5,964 ms | 8,099 ms | 16,584 ms |

El pipeline global obtuvo p95 de 5,856 ms y p99 de 6,714 ms. El p95 conserva
2,474 ms frente al periodo nominal de 8,33 ms. El cambio a texto vivo registró
un máximo interno alineado de 7,264 ms y un intervalo visible de 8,366 ms.

La cadencia no quedó fijada sin excepciones a 120 FPS: nueve de diez procesos
incluyeron al menos un intervalo aislado cercano a 16,6 ms. En los procesos 1
y 10, la fase de reposo alcanzó 24,866 y 24,891 ms respectivamente. En total
hubo tres intervalos sobre 16,67 ms entre 24.075 muestras; los otros intervalos
dobles quedaron ligeramente por debajo de ese umbral literal.

## Hallazgos

- **Hallazgo:** el paneo es la fase sostenida más costosa en este dispositivo;
  su pipeline p95 de 14,495 ms conserva 2,175 ms frente a 16,67 ms.
- **Hallazgo:** selección/arrastre genera la cola interna más alta, con máximo
  mediano de 19,109 ms, pero no produjo un intervalo visible de dos periodos.
- **Hallazgo:** la edición incremental incrementa build p95 a 9,120 ms, mientras
  raster continúa dominando el pipeline con 12,692 ms.
- **Hallazgo:** el reposo reduce pipeline p95 a 12,389 ms; parte importante del
  coste restante pertenece a rasterizar la escena con efectos y texto vivo.
- **Hallazgo:** en el POCO, zoom es la fase sostenida más costosa con pipeline
  p95 de 6,154 ms; aun así conserva 2,176 ms frente al periodo de 8,33 ms.
- **Hallazgo:** la fase de edición registra build p95 de 3,051 ms frente a
  1,893 ms durante zoom, pero menor coste raster y pipeline p95 de 5,380 ms.
- **Hallazgo:** los percentiles sostienen 120 FPS, pero los intervalos aislados
  de dos y tres periodos impiden afirmar una cadencia perfectamente bloqueada.

## Limitaciones

- Las fases son automatización interna determinista, no gestos ADB ni dedos
  reales; aún falta medir latencia entrada-píxel.
- El texto cambia en memoria, pero no incluye IME, teclado en pantalla, cursor,
  selección de caracteres ni composición tipográfica compleja.
- Cada fase dura 4 s y utiliza un único recorrido y un único objeto.
- Estas campañas se capturaron con metric v9 y sus contadores globales conservan
  umbrales fijos. Metric v10 ya añade presupuesto, máximos y saltos relativos al
  Hz registrado, pero no se retroaplica a muestras crudas no almacenadas.
- No hay todavía medición energética.

## Validación de entrada Android

Metric v11 añadió `touch_input_effects`, que mantiene la escena bajo control de
eventos reales durante la medida y asocia cada callback recibido con el primer
`rasterFinishWallTime` posterior. El runner Android inyecta mediante `adb input`
una selección, un arrastre de objeto y un paneo de fondo.

La muestra limpia `android-suite-20260921-002152` se ejecutó en el POCO a 120
Hz con Impeller Vulkan y estado térmico 0. La muestra anterior
`android-suite-20260921-001903` se descartó porque una transición automática se
solapó por error con los gestos.

| Métrica | Resultado |
|---|---:|
| Gestos start/update/end | 3 / 242 / 3 |
| Eventos emparejados | 248 / 248 |
| Callback → raster p50 | 3,685 ms |
| Callback → raster p95 | 6,843 ms |
| Callback → raster p99 | 8,654 ms |
| Callback → raster máximo | 9,304 ms |
| Pipeline p95 / p99 | 6,022 / 6,841 ms |
| Frames internos sobre presupuesto | 5 |
| Intervalo visible máximo | 33,203 ms / 3,984 periodos |

El estado final confirmó que los eventos no fueron meramente recibidos: quedó
seleccionado el objeto 84 con desplazamiento (65,000; 72,333), y el paneo terminó
en (-346,667; -90,000). Hubo 24 intervalos de al menos dos periodos y dos que
superaron 2,5 periodos. La latencia de los callbacks registrados no superó
9,304 ms, pero el informe global no permite atribuir el hitch de 33,203 ms a un
instante concreto del guion.

Esta es una validación funcional de una sola ejecución, no una distribución
estadística ni una medida física dedo→fotón. No cubre multitouch, pinch, stylus,
teclado o IME.

## Siguiente paso

El proxy energético A–B–A posterior resultó inconcluso porque el POCO publicó
el contador de carga en saltos tardíos. No se prolongará el benchmark con más
repeticiones del mismo método. El siguiente paso es cerrar el ADR tecnológico;
energía con instrumental externo, latencia física dedo→fotón y la cola de
hitches quedan como controles posteriores del producto.
