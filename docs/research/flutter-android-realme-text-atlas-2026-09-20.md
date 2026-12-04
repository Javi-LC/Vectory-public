# Optimización de texto Flutter en Realme 5 Pro

Fecha: 2026-09-20

Estado: **mitigación validada en benchmark; pendiente de arquitectura de caché**

## Pregunta

¿Puede una representación raster temporal del texto devolver margen estable al
pipeline de 60 Hz del Realme 5 Pro sin cambiar el modelo vectorial ni migrar el
motor?

La investigación de
[técnicas de rendimiento para editores visuales](visual-editor-performance-techniques-2026-09-19.md)
prioriza evitar trabajo repetido y usar representaciones derivadas durante la
interacción. Este experimento aplica esa hipótesis al riesgo encontrado en el
[baseline del Realme](flutter-android-realme-5-pro-60hz-2026-09-19.md).

## Diagnóstico previo

Dos ablaciones de una sola ejecución separaron el contenido de la variante
`cached_text_no_effects`:

| Variante diagnóstica | Pipeline p95 | Raster p95 |
|---|---:|---:|
| Solo texto cacheado | 18,978 ms | 16,588 ms |
| Solo imágenes raster | 10,356 ms | 9,675 ms |

Estas ejecuciones no son una campaña comparativa, pero localizan el coste
dominante en las 200 etiquetas. Las imágenes quedan cerca del orden de coste de
la geometría base.

También se rechazaron dos aproximaciones:

- 200 objetos `ui.Picture`, uno por nodo, no completaron el smoke de 40 s. El
  coste de reproducir numerosos dibujos anidados fue inaceptable.
- un único `ui.Picture` de toda la escena estática obtuvo pipeline p95 de
  20,169 ms, peor que el baseline histórico de la misma métrica. Además habría
  invalidado demasiada superficie ante cualquier edición.

Son resultados negativos útiles: cachear comandos no equivale a reducir el
coste de rasterizar glifos en este backend.

## Optimización ensayada

La variante `cached_text_atlas_no_effects` conserva los `TextPainter` y el
modelo vectorial como fuente de verdad, pero rasteriza las 200 etiquetas una
sola vez en una imagen atlas a 3x. Durante la animación, cada nodo dibuja su
rectángulo del atlas mediante `drawImageRect`.

La representación es temporal. Una implementación de producto deberá
invalidarla cuando cambien el texto, fuente, estilo, restricciones de layout o
escala de calidad. La edición activa puede volver a texto vectorial y reconstruir
la caché al terminar el gesto.

Una comparación visual a resolución nativa no mostró diferencias evidentes en
tamaño, peso, rotación o bordes para las etiquetas y escalas del fixture. Esto
no valida scripts complejos, fuentes variables ni zoom arbitrario.

## Corrección del instrumento

Durante el análisis apareció una interferencia en metric v4: el panel visible
solicitaba un snapshot cada 500 ms y ordenaba todas las muestras acumuladas para
calcular percentiles en el hilo UI que se estaba midiendo. Metric v5 desactiva
estas actualizaciones durante `autorun`; conserva las muestras y genera el
informe una vez finalizada la ventana.

Por ello, todos los valores comparativos siguientes se repitieron con metric
v5. No se comparan cifras v5 contra el baseline v4.

El lanzador Android también obtiene del log del engine el último backend
Impeller anunciado. El Realme intenta Vulkan y cae a OpenGLES; los informes
anteriores codificaban Vulkan sin verificarlo. El runner ahora espera la
confirmación de arranque de Android y rechaza una ejecución si no puede
verificar el backend.

## Método

- Realme 5 Pro (`RMX1971`), Android 11, pantalla nativa a 60 Hz.
- Flutter release ARM64 e Impeller OpenGLES efectivo.
- 200 objetos, 2 s de calentamiento y 20 s de medición.
- Diez procesos válidos de `cached_text_no_effects` y diez de
  `cached_text_atlas_no_effects`.
- Cinco segundos de enfriamiento entre procesos dentro de cada tanda.
- Ahorro de energía desactivado y estado térmico Android 0.
- Mediana entre procesos para percentiles y RSS; suma para contadores.

Dos lanzamientos del atlas no generaron informe y fueron excluidos antes de
leer resultados. El runner se detuvo en ambos casos. Tras sustituir el arranque
separado por `am start -S -W` con validación de `Status: ok`, cuatro lanzamientos
consecutivos completaron correctamente. Las diez muestras incluidas contienen
informe completo, ventana válida y backend verificado.

## Resultados metric v5

| Métrica | Texto cacheado | Atlas 3x | Cambio |
|---|---:|---:|---:|
| Total p95 | 26,457 ms | 19,407 ms | -26,6 % |
| Total p99 | 30,251 ms | 20,004 ms | -33,9 % |
| Build p95 | 9,163 ms | 6,924 ms | -24,4 % |
| Build p99 | 9,905 ms | 7,370 ms | -25,6 % |
| Raster p95 | 17,204 ms | 10,962 ms | -36,3 % |
| Raster p99 | 20,983 ms | 11,664 ms | -44,4 % |
| Pipeline p95 | 17,204 ms | 10,962 ms | -36,3 % |
| Pipeline p99 | 20,983 ms | 11,664 ms | -44,4 % |
| RSS | 158,250 MB | 155,950 MB | -1,5 % |

La dispersión también es acotada:

| Métrica | Texto cacheado, mínimo-máximo | Atlas, mínimo-máximo |
|---|---:|---:|
| Pipeline p95 | 16,634-17,651 ms | 10,845-11,164 ms |
| Pipeline p99 | 20,527-21,401 ms | 11,528-11,935 ms |
| RSS | 153,5-167,8 MB | 153,3-164,8 MB |

Los frames internos de pipeline sobre 16,67 ms bajaron de 661/12.011
(5,50 %) a 3/12.016 (0,025 %), una reducción del 99,5 % en el contador. El
intervalo visible p95 permaneció en un periodo de pantalla: 16,672 ms en el
baseline y 16,670 ms con atlas. El p99 fue 16,701 y 16,686 ms,
respectivamente.

El contador literal de intervalos sobre 16,67 ms sigue siendo sensible al
jitter alrededor del periodo nominal de 16,667 ms. Se informa, pero no se usa
como tasa de frames perdidos. Hubo un máximo aislado próximo a 33,3 ms en una
ejecución de cada variante.

## Repetición independiente

Una segunda suite 10+10 repitió la comparación el 2026-09-20. La campaña se
inició en el commit `f7a34d8` y se reanudó con el runner `e5d65bd`; entre ambos
commits solo cambió la automatización PowerShell, no el APK medido. Las diez
referencias terminaron en la primera tanda. El atlas conservó cuatro informes,
rechazó un quinto por no encontrar la línea informativa del renderer y añadió
solo las seis muestras restantes mediante `-Resume`.

| Métrica mediana | Texto cacheado | Atlas 3x | Cambio |
|---|---:|---:|---:|
| Total p95 | 26,719 ms | 19,183 ms | -28,2 % |
| Build p95 | 9,157 ms | 6,847 ms | -25,2 % |
| Pipeline p95 | 17,374 ms | 10,827 ms | -37,7 % |
| Pipeline p99 | 20,958 ms | 11,739 ms | -44,0 % |
| RSS | 155,450 MB | 152,450 MB | -1,9 % |

Los frames internos sobre 16,67 ms bajaron de 654/12.012 a 5/12.025, una
reducción del 99,2 % en el contador. El intervalo visible p95 fue 16,673 ms en
la referencia y 16,671 ms con atlas; el p99 fue 16,703 y 16,694 ms. Una
ejecución de cada variante conservó un máximo aislado próximo a 33,3 ms.

Todos los informes incluidos usaron Impeller OpenGLES. Las seis muestras
reanudadas registraron `renderer_verification=current_run_logcat`; las cuatro
anteriores proceden del runner previo, que también exigía encontrar esa línea
en el arranque actual antes de guardar el informe. Las ventanas estuvieron
entre 20.006 y 20.129 ms, el estado térmico fue 0 y la batería permaneció entre
30,0 y 31,8 °C.

La segunda campaña reproduce el efecto y reduce la probabilidad de que la
mejora original fuese una tanda favorable. No amplía, sin embargo, el alcance:
sigue siendo un solo dispositivo, fixture, backend y tipo de texto.

## Paginación e invalidación: smoke metric v6

La siguiente iteración sustituyó la imagen única por una caché con páginas de
como máximo 1024 x 1024 px. Cada nodo conserva una entrada con página,
rectángulo de origen y destino. La caché usa revisiones: una reconstrucción
mantiene la representación anterior hasta poder intercambiarla, descarta
resultados asíncronos obsoletos y permite invalidación explícita.

Metric v6 añade al informe el coste de creación, dimensiones, píxeles y memoria
RGBA estimada. Un smoke en el mismo Realme produjo:

| Dato | Resultado |
|---|---:|
| Páginas | 2 |
| Página máxima | 980 x 980 px |
| Píxeles totales | 1.920.800 |
| Memoria RGBA estimada | 7,327 MiB |
| Construcción inicial | 65,813 ms |
| Pipeline p95 durante interacción | 10,912 ms |
| Pipeline p99 durante interacción | 11,761 ms |

La memoria es una estimación de `píxeles x 4`; no incluye alineación del driver,
copias temporales ni mipmaps. El tiempo de construcción incluye pintura de las
etiquetas y conversión de las páginas a `ui.Image`, y ocurre antes del warm-up.
Sus 65,8 ms confirman que no debe reconstruirse sincrónicamente dentro de un
gesto: la aplicación deberá preparar y permutar páginas fuera de la ruta
crítica.

Una captura nativa mostró etiquetas de nodos anteriores y posteriores al corte
de página —incluidos los nodos 103 a 185— sin ausencias, costuras ni diferencias
evidentes de nitidez. Sigue siendo inspección visual, no una prueba perceptual.

El smoke valida funcionamiento y telemetría, no una nueva comparación de
rendimiento. El cambio de representación obliga a repetir baseline y candidato
bajo metric v6 antes de atribuir diferencias a la paginación.

## Campaña metric v6

La campaña posterior completó diez procesos por variante en el commit
`238942c`. Los veinte informes verificaron Impeller OpenGLES en el `logcat` de
su propio arranque. Las ventanas medidas estuvieron entre 20.002 y 20.048 ms,
la batería entre 31,7 y 32,3 °C y el estado térmico permaneció en 0.

| Métrica mediana | Texto cacheado | Atlas paginado | Cambio |
|---|---:|---:|---:|
| Total p95 | 26,744 ms | 19,414 ms | -27,4 % |
| Build p95 | 9,208 ms | 6,925 ms | -24,8 % |
| Pipeline p95 | 17,225 ms | 10,971 ms | -36,3 % |
| Pipeline p99 | 20,945 ms | 11,619 ms | -44,5 % |
| RSS | 156,600 MB | 152,900 MB | -2,4 % |

Los frames internos sobre 16,67 ms bajaron de 654/12.003 a 3/12.012, una
reducción del 99,5 % en el contador. El intervalo visible p95 fue 16,674 ms en
la referencia y 16,670 ms con páginas; el p99 fue 16,705 y 16,686 ms. La
referencia alcanzó un máximo de campaña de 33,336 ms. Los diez procesos del
atlas quedaron entre 16,712 y 16,954 ms de máximo, sin saltos de dos periodos.

La estructura del atlas fue idéntica en los diez procesos: dos páginas de
980 x 980 px, 1.920.800 píxeles y 7,327 MiB RGBA estimados. La construcción
inicial tuvo mediana de 60,559 ms, mínimo de 50,046 ms y máximo de 86,738 ms.
Esta distribución refuerza que la regeneración debe ser diferida, incremental
o mantener visible la revisión anterior hasta completar el reemplazo.

El pipeline p95 del atlas paginado, 10,971 ms, queda muy próximo a los 10,962 y
10,827 ms de las dos campañas v5 con imagen única. El p99 tampoco empeora:
11,619 ms frente a 11,664 y 11,739 ms. No aparece una penalización medible por
dividir el fixture en dos texturas en este dispositivo.

## Reconstrucción parcial: metric v7

Metric v7 simula la invalidación del nodo 84 después de construir el atlas. La
caché prepara de nuevo su página completa, mantiene visible la revisión anterior
y solo intercambia la imagen si la revisión sigue vigente. En un primer smoke:

| Dato | Resultado |
|---|---:|
| Etiquetas en la página | 100 |
| Construcción fría de dos páginas | 102,840 ms |
| Reconstrucción caliente de una página | 6,134 ms |
| Pipeline p95 posterior | 10,710 ms |
| Pipeline p99 posterior | 11,350 ms |

La diferencia entre construcción fría y reconstrucción caliente indica que el
primer uso incluye costes que no escalan de forma lineal con el número de
páginas, como inicialización y calentamiento del raster de texto.

Una campaña posterior repitió diez procesos con páginas de 1024 px en el commit
`284b1ff`. Todos usaron dos páginas de 100 etiquetas y verificaron Impeller
OpenGLES. La reconstrucción caliente tuvo mediana de 8,565 ms, mínimo de
3,804 ms, máximo de 36,983 ms y media de 10,936 ms. Cinco procesos quedaron por
encima de 8,33 ms y dos superaron 16,67 ms. La batería permaneció entre 31,6 y
31,9 °C, sin una relación visible entre temperatura y los picos.

El pipeline durante la animación conservó una mediana p95 de 11,007 ms y p99 de
11,612 ms. Una ejecución aislada alcanzó p95 de 17,348 ms; las otras nueve
quedaron entre 10,857 y 11,158 ms. La reconstrucción se ejecuta antes del
warm-up, de modo que esta campaña caracteriza su coste pero todavía no mide la
interferencia producida al editar durante una animación activa.

### Granularidad de 512 px

El commit `aa3fe51` añadió una variante con el mismo contenido, escala 3x y
límite de 512 px. Conserva exactamente 1.920.800 píxeles y 7,327 MiB RGBA, pero
distribuye las 200 etiquetas en diez páginas de 20 elementos. Diez procesos
verificaron Impeller OpenGLES mediante un preflight del mismo APK y consulta en
cada arranque.

| Métrica mediana | Páginas 1024 px | Páginas 512 px | Cambio 512 px |
|---|---:|---:|---:|
| Páginas | 2 | 10 | +8 |
| Etiquetas por página | 100 | 20 | -80,0 % |
| Reconstrucción de página | 8,565 ms | 3,541 ms | -58,7 % |
| Construcción fría completa | 52,886 ms | 195,958 ms | +270,5 % |
| Pipeline p95 | 11,007 ms | 11,774 ms | +7,0 % |
| Pipeline p99 | 11,612 ms | 12,735 ms | +9,7 % |
| RSS | 151,700 MB | 154,650 MB | +1,9 % |

La reconstrucción de 512 px quedó entre 1,740 y 18,049 ms, frente a
3,804-36,983 ms con 1024 px. La granularidad menor reduce tanto mediana como
peor caso observado, pero no garantiza terminar dentro de un frame de 60 Hz.

El contador agregado sobre 16,67 ms no sirve aquí para ordenar las variantes:
una sola ejecución concentra 392 de los 393 frames de 1024 px y otra concentra
121 de los 124 frames de 512 px. Las medianas p95/p99, en cambio, muestran una
penalización consistente al dibujar diez texturas. Además, cuatro procesos de
512 px tuvieron un intervalo visible aislado de unos 33,3 ms; ninguno de 1024
px superó 16,910 ms.

El límite de 512 px no sustituye por ahora al de 1024 px. Es una referencia
útil para el extremo de baja latencia de invalidación, pero paga demasiado en
construcción inicial y trabajo sostenido. Un tamaño intermedio o una política
adaptativa debe medirse antes de fijar la granularidad de producción.

### Punto intermedio de 768 px

El commit `d0c9ca7` ensayó cinco páginas de hasta 588 x 735 px y 45 etiquetas
por página. La suite se reanudó hasta reunir diez informes válidos; un proceso
que no entregó informe dentro del timeout fue rechazado y no forma parte del
agregado. Los diez informes verificaron Impeller OpenGLES y la batería estuvo
entre 30,0 y 30,8 °C.

| Métrica mediana | 1024 px | 768 px | 512 px |
|---|---:|---:|---:|
| Páginas | 2 | 5 | 10 |
| Etiquetas por página | 100 | 45 | 20 |
| Reconstrucción de página | 8,565 ms | 9,219 ms | 3,541 ms |
| Construcción fría completa | 52,886 ms | 137,410 ms | 195,958 ms |
| Pipeline p95 | 11,007 ms | 11,836 ms | 11,774 ms |
| Pipeline p99 | 11,612 ms | 12,885 ms | 12,735 ms |
| RSS | 151,700 MB | 151,600 MB | 154,650 MB |

768 px no forma un compromiso superior: frente a 1024 px empeora 7,6 % la
reconstrucción mediana, 7,5 % el pipeline p95 y 159,8 % el build frío. Incluso
queda ligeramente por detrás de 512 px en p95/p99, aunque use la mitad de
texturas. El número de etiquetas no predice por sí solo el coste; influyen el
empaquetado, las dimensiones de cada imagen y costes fijos de rasterización y
subida.

La referencia de 1024 px se mantiene para el siguiente experimento. No es una
decisión de producción: solo es el mejor punto medido para provocar una
invalidación durante interacción activa sin introducir otra variable.

## Reconstrucción durante interacción: metric v8

Metric v8 alinea la telemetría con el evento: la variante experimental inicia
una reconstrucción de 1024 px cinco segundos después de comenzar la ventana
medida y conserva visible la imagen anterior hasta el intercambio. Registra los
máximos entre 100 ms antes y 250 ms después. La referencia ejecuta la misma
reconstrucción antes del warm-up, de modo que ambas rutas comparten contenido,
tamaño de página y trabajo; cambia cuándo compite con la animación.

La suite del commit `1bee7f5` completó diez procesos por variante. Los veinte
informes usaron Impeller OpenGLES, sin errores del runner. La batería estuvo
entre 30,6 y 31,4 °C y el estado térmico permaneció en 0.

| Métrica mediana | Antes del warm-up | Durante interacción | Cambio |
|---|---:|---:|---:|
| Reconstrucción de página | 17,966 ms | 17,696 ms | -1,5 % |
| Pipeline p95 global | 11,773 ms | 11,800 ms | +0,2 % |
| Pipeline p99 global | 12,926 ms | 13,010 ms | +0,6 % |
| Total máximo | 25,656 ms | 43,227 ms | +68,5 % |
| Intervalo visible máximo | 16,797 ms | 33,338 ms | +98,5 % |
| RSS | 150,400 MB | 151,250 MB | +0,6 % |

Los percentiles globales apenas se mueven porque una reconstrucción ocupa una
fracción pequeña de unos 1.200 frames. La ventana alineada evita esa dilución:
su pipeline máximo tuvo mediana de 26,899 ms, el total máximo 43,227 ms y el
intervalo visible máximo 33,338 ms.

Los diez procesos con reconstrucción activa perdieron al menos un periodo de
pantalla en la ventana del evento: ocho alcanzaron unos 33,3 ms y dos unos
50,0 ms. En la referencia, ocho procesos tuvieron máximos de 16,740-17,007 ms
y dos outliers no alineados alcanzaron unos 33,3 ms. La repetición 10/10 en el
mismo punto temporal permite atribuir el microtirón a la reconstrucción activa,
aunque el p95 global lo oculte.

El intercambio atómico evita mostrar una página incompleta, pero no evita que
la grabación, rasterización y subida de la nueva imagen compitan por recursos.
La siguiente hipótesis es mantener el atlas estable durante el gesto, omitir de
él solo la etiqueta sucia y dibujar esa etiqueta en vivo. La página se
regeneraría después de terminar el gesto o tras un periodo de inactividad.

## Etiqueta viva sobre atlas estable

El commit `1b62635` implementó la primera mitad de esa estrategia. El nodo
seleccionado deja de usar su entrada de atlas y pinta su `TextPainter` en vivo
en cada frame; las otras 199 etiquetas permanecen cacheadas y no se reconstruye
ni sube ninguna textura durante la ventana medida.

La primera suite se detuvo al no recibir un informe y se reanudó sin repetir
los cinco procesos válidos. El agregado final contiene diez procesos por
variante, todos metric v8 e Impeller OpenGLES.

| Métrica mediana | Atlas estable | Una etiqueta viva | Cambio |
|---|---:|---:|---:|
| Total p95 | 22,047 ms | 23,093 ms | +4,7 % |
| Pipeline p95 | 11,714 ms | 13,692 ms | +16,9 % |
| Pipeline p99 | 12,718 ms | 14,746 ms | +15,9 % |
| Total máximo | 25,311 ms | 26,790 ms | +5,8 % |
| Intervalo visible máximo | 16,754 ms | 16,805 ms | +0,3 % |
| RSS | 150,950 MB | 152,400 MB | +1,0 % |

El texto vivo consume cerca de 2 ms adicionales de pipeline, pero el p99 queda
1,9 ms por debajo del presupuesto de 16,67 ms. Sus diez procesos tuvieron
máximos visibles entre 16,741 y 17,046 ms, sin ningún salto de dos periodos.
La referencia tuvo un outlier aislado de 33,342 ms; su mediana permaneció en
16,754 ms.

Esta ruta contrasta con la reconstrucción activa, que produjo al menos 33 ms en
10/10 procesos. La evidencia favorece pagar un coste sostenido y acotado por un
único elemento editable en lugar de introducir trabajo de caché impredecible
dentro del gesto.

### Retorno diferido al atlas

El commit `e5d4a63` completa el ciclo experimental. Al terminar el gesto espera
100 ms de inactividad, reconstruye la página manteniendo la etiqueta viva y
solo vuelve al atlas después del intercambio. Si comienza otro gesto, cancela el
temporizador e invalida por revisión cualquier imagen que siga en construcción.

Un smoke `autorun` reconstruyó la página en 16,102 ms después de cerrar la
ventana medida y terminó con una nueva revisión de caché. Durante la ventana del
gesto obtuvo pipeline p95 de 13,588 ms, p99 de 14,969 ms e intervalo visible
máximo de 16,949 ms. Esto valida la secuencia y que el trabajo diferido no se
filtra en la medición; todavía no sustituye una prueba táctil y visual de edición
real ni demuestra ausencia de latencia en otras acciones justo después del
gesto.

## Hallazgos

- **Hallazgo:** el layout precalculado no elimina el coste de rasterizar 200
  etiquetas cada frame en Impeller OpenGLES.
- **Hallazgo:** el atlas desplaza pipeline p95 de ligeramente fuera del
  presupuesto de 60 Hz a 10,962 ms, dejando unos 5,7 ms de margen interno.
- **Hallazgo:** la mejora aparece en las diez ejecuciones y reduce tanto p95
  como p99; no depende de un único smoke favorable.
- **Hallazgo:** no se observa penalización RSS en esta campaña. La medición de
  proceso no sustituye el presupuesto explícito de texturas de producción.
- **Hallazgo instrumental:** actualizar el HUD durante la captura alteraba la
  cola que pretendía medir. Metric v5 invalida la comparación directa con v4.
- **Hallazgo de caché:** 200 etiquetas a 3x caben en dos páginas acotadas y
  requieren unos 7,3 MiB estimados, pero su construcción inicial supera un
  frame de 60 Hz y debe quedar fuera de la interacción.
- **Hallazgo de paginación:** dos páginas conservan el beneficio de la imagen
  única en diez procesos y permiten limitar el tamaño de cada textura sin una
  regresión observable del pipeline.
- **Hallazgo de invalidación:** regenerar una página caliente de 100 etiquetas
  cuesta 8,565 ms de mediana, pero la dispersión hasta 36,983 ms impide tratarla
  como trabajo seguro dentro del frame. El intercambio atómico y asíncrono es
  necesario incluso si se reduce la granularidad.
- **Hallazgo de granularidad:** páginas de 512 px reducen 58,7 % la mediana de
  reconstrucción, pero empeoran 7,0 % el pipeline p95 y 270,5 % la construcción
  fría completa. No existe un tamaño óptimo universal con esta evidencia.
- **Hallazgo de tamaño intermedio:** 768 px queda dominado por 1024 px en las
  medianas de reconstrucción, construcción fría y pipeline; reducir el límite
  no produce una progresión monotónica.
- **Hallazgo de interacción:** reconstruir una página durante la animación
  provoca un intervalo visible de al menos dos periodos en 10/10 procesos,
  aunque el pipeline p95 global solo cambie 0,2 %. La invalidación debe
  diferirse fuera del gesto y medirse con ventanas alineadas al evento.
- **Hallazgo de edición híbrida:** pintar una etiqueta viva eleva el pipeline
  p95 de 11,714 a 13,692 ms, pero conserva intervalos máximos próximos a un
  periodo en 10/10 procesos y evita el microtirón determinista del rebuild.
- **Hallazgo de cierre diferido:** el prototipo puede mantener la etiqueta viva,
  reconstruir tras 100 ms de inactividad y volver atómicamente al atlas sin
  contaminar la ventana medida; falta validarlo con entrada y contenido reales.

## Limitaciones

- El texto es latino, corto, estático y usa un único estilo.
- El atlas contiene toda la escena; implementa páginas y regeneración parcial,
  pero todavía no LRU, culling de caché ni una política bajo presión de memoria.
- La validación visual es una inspección de capturas, no una métrica perceptual.
- No se midieron energía, timestamps GPU, edición de texto real, IME ni
  respuesta táctil.
- El fixture carece de blur y capas; el resultado no valida la escena completa.
- Un solo dispositivo y una única versión del engine no permiten generalizar a
  todo Android.

## Conclusión y siguiente puerta

Flutter deja de estar bloqueado por el caso de texto estático de este fixture:
una caché raster derivada recupera margen amplio en el hardware suelo sin
introducir todavía un motor Rust. La prueba respalda una arquitectura híbrida,
no un documento raster ni un atlas global permanente.

El riesgo principal de texto está mitigado en el prototipo. El siguiente paso
es definir escalas de calidad bajo zoom y después repetir una escena con efectos
y una secuencia táctil de edición real. El ADR tecnológico permanece abierto
hasta cubrir esos riesgos.
