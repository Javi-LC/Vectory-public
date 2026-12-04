# Flutter canvas benchmark

Estado: **prototipo de medida**. No es el scaffold de produccion ni implica que
Flutter haya sido aceptado para Vectory.

## Objetivo

Medir el coste de una escena tipo S2 en Windows antes de tomar una decision de
tecnologia. El fixture es determinista y contiene 200 objetos con texto, paths,
formas, clipping, opacidad, sombras, blur y mosaicos raster generados localmente.

La prueba automatica mueve la camara y un objeto durante 22 segundos:

- 2 segundos de calentamiento que no se registran.
- 20 segundos de captura.
- p50/p95/p99 del tiempo total y percentiles separados de build/raster.
- frames cuyo tramo mas lento de build o raster supera 8,33 ms y 16,67 ms.
- p50/p95/p99 de la cadencia entre señales de vsync para compararla con otras
  implementaciones sin confundirla con el coste interno del pipeline.
- memoria residente aproximada del proceso (RSS).

La interfaz ofrece variantes comparables y ablaciones con el mismo fixture:

- `full`: escena completa.
- `cached_text`: escena completa con los 200 layouts de texto precalculados.
- `cached_text_no_effects`: texto precalculado sin blur ni `saveLayer`.
- `no_effects`: conserva texto/raster pero elimina blur y `saveLayer`.
- `geometry_only`: conserva solo formas y paths.

Cada resumen incluye `variant`. No se deben mezclar variantes dentro de una
misma campaña.

Los umbrales indican ventanas de 120 Hz y 60 Hz. Se aplican a
`max(buildDuration, rasterDuration)` porque ambos tramos pueden solaparse; aun
asi, no demuestran por si solos la frecuencia real de presentacion ni sustituyen
una traza de CPU/GPU.

En Windows, `metric_version=11` registra tambien el area cliente física, DPI,
frecuencia y el adaptador DXGI devuelto por el propio engine de Flutter. La
ventana no es redimensionable y su superficie se fija en 1280 x 720 píxeles.
La ventana de medida se filtra con `rasterFinishWallTime` para que los lotes
retrasados de `FrameTiming` no incorporen frames del calentamiento.

En Android registra dispositivo, SoC, superficie, densidad, frecuencia,
bateria, ahorro de energia y estado termico. El autorun usa
`AnimationBehavior.preserve`, por lo que las escalas de animacion del sistema no
aceleran ni acortan la ventana del benchmark.

Desde la métrica v5 se desactivan las actualizaciones del panel durante
`autorun`. Así el cálculo periódico de percentiles no contamina el hilo UI ni
los tiempos que intenta observar. En Android, el lanzador obtiene además del
log del engine el backend Impeller efectivo, incluida una posible caída de
Vulkan a OpenGLES.

## Ejecucion reproducible

Usar PowerShell de Windows:

```powershell
cd benchmarks\flutter_canvas
flutter pub get
flutter analyze
flutter test
flutter run -d windows --release
```

En la aplicacion:

1. Cerrar otras cargas intensivas y anotar pantalla, escala y frecuencia.
2. Pulsar `Ejecutar 20 s` y no interactuar hasta que cambie a `EN ESPERA`.
3. Pulsar `Copiar resumen` y guardar el texto junto al hardware, commit y
   configuracion de energia usados.
4. Repetir al menos diez veces antes de extraer conclusiones.

Para una campaña automática nativa que guarda un informe por proceso:

```powershell
.\run_windows_campaign.ps1 -Runs 10 -Variant geometry_only
.\run_windows_campaign.ps1 -Runs 10 -Variant cached_text_no_effects -SkipBuild
```

Por defecto los resultados se guardan en `portfolio-local/benchmark-runs`, una
carpeta local ignorada por Git. El ejecutable también acepta directamente
`--autorun`, `--variant=<variante>` y `--output=<ruta>`.

Para un dispositivo Android fisico autorizado por ADB:

```powershell
.\run_android_campaign.ps1 -Runs 10 -Variant geometry_only
.\run_android_campaign.ps1 -Runs 10 -Variant cached_text_no_effects
```

Para lanzar en segundo plano la comparación de referencia contra atlas y
recuperar el prompt inmediatamente:

```powershell
.\start_android_suite.ps1
```

El comando imprime `suite_directory`, `status_file`, logs y PID. Se puede cerrar
esa terminal sin cancelar el proceso; suspender o apagar el PC sí interrumpe la
campaña. Para consultar el estado sin abrir los informes:

```powershell
Get-Content '<status_file mostrado por el comando>'
```

El estado final será `completed` o `failed`. Basta conservar o compartir
`suite_directory`: contiene metadatos con commit y parámetros, logs separados y
un subdirectorio de informes por variante. Cuando termina correctamente también
genera `summary.txt` con medianas, mínimos, máximos, medias y contadores
agregados. Los avisos escritos por herramientas nativas en `stderr` se conservan
en el log, pero solo un código de salida o excepción real detiene la suite. Para
elegir otra comparación:

```powershell
.\start_android_suite.ps1 `
  -Runs 10 `
  -Variants 'geometry_only,cached_text_no_effects'
```

Si una suite se detiene, puede completar únicamente los informes que faltan y
recalcular el resumen con el mismo objetivo por variante:

```powershell
.\start_android_suite.ps1 `
  -Resume `
  -Runs 10 `
  -OutputDirectory 'portfolio-local\benchmark-runs\android-suite-AAAAmmdd-HHmmss'
```

Dentro de una campaña, el backend se lee del log de cada arranque. Si Android
omite esa línea después de haberla verificado, el informe registra
`renderer_verification=campaign_cache`; nunca se infiere el primer backend.

Las variantes `cached_text_only_no_effects` y `raster_only_no_effects` separan
el coste del texto cacheado y de las imágenes recortadas. Son ablaciones de
diagnóstico: no sustituyen la variante combinada comparable.

`cached_text_atlas_no_effects` conserva el layout vectorial como fuente de
verdad y usa una caché raster temporal a 3x para las etiquetas estáticas. Desde
metric v6 se divide en páginas de hasta 1024 x 1024 px, admite invalidación por
revisión y registra páginas, píxeles, memoria RGBA estimada y tiempo de
construcción. Metric v7 también reconstruye de forma atómica la página
del nodo 84 y registra `atlas_page_rebuild_ms`, manteniendo la revisión anterior
hasta que la sustituta está lista. Sirve para medir el intercambio entre tiempo
de frame, memoria, coste de edición y nitidez durante la interacción.

`cached_text_atlas_512_no_effects` usa el mismo contenido y escala 3x, pero
limita cada página a 512 x 512 px. Permite comparar granularidad de invalidación
contra coste de enlazar más texturas sin confundirla con el baseline vectorial.
`cached_text_atlas_768_no_effects` mide el punto intermedio con el mismo
procedimiento y telemetría.

`cached_text_atlas_active_rebuild_no_effects` conserva páginas de 1024 px y
reconstruye la página del nodo 84 cinco segundos después de iniciar la ventana
medida. Metric v8 registra los offsets del evento y los máximos de pipeline,
total e intervalo visible en una ventana alineada de 100 ms antes a 250 ms
después. La imagen anterior sigue visible hasta completar el intercambio.

`cached_text_atlas_dirty_label_no_effects` mantiene estable ese atlas, omite la
entrada del objeto seleccionado y pinta solo su `TextPainter` en vivo. Simula
la ruta propuesta durante un gesto sin reconstruir ni subir texturas mientras
la interacción está activa. Al terminar espera 100 ms, reconstruye la página,
hace el intercambio atómico y registra `atlas_deferred_page_rebuild_ms`; en
`autorun` este trabajo ocurre después de cerrar la ventana medida.

`cached_text_atlas_adaptive_no_effects` elige entre atlas 1,5x, 3x y 6x según
los píxeles físicos cubiertos por cada unidad del documento. Conserva el nivel
durante pan/zoom y solo lo cambia tras 150 ms de inactividad, con histéresis y
cancelación por revisión para evitar thrashing o intercambios obsoletos.

`cached_text_atlas_adaptive_transition_no_effects` parte del mismo estado 3x en
Android DPR 3 y, cinco segundos después de iniciar la medida, termina un zoom a
1x. Tras los 150 ms de reposo fuerza la transición 3x→6x y registra duración,
offsets y máximos de una ventana alineada. Es una prueba adversa del cambio de
calidad, no una variante representativa de navegación continua.

`cached_text_atlas_adaptive_visible_transition_no_effects` repite el mismo zoom,
pero conserva el atlas 3x completo y crea un overlay 6x únicamente para los
nodos visibles con margen. Las entradas ausentes siguen usando 3x. Permite
comparar la transición completa contra una política de detalle por viewport.
El overlay se divide en páginas de 512 px y cede 17 ms entre ellas para repartir
la rasterización/subida entre frames; el atlas 3x permanece visible hasta el
intercambio atómico final.

`cached_text_atlas_adaptive_live_transition_no_effects` evita el atlas 6x: tras
el mismo zoom conserva 3x como estado estable y pinta los layouts cacheados de
las etiquetas visibles directamente. Mide si la menor cantidad de objetos a
zoom alto hace viable recuperar nitidez vectorial sin una subida de texturas.

`cached_text_atlas_adaptive_live_transition_effects` conserva exactamente esa
ruta híbrida, pero reactiva sombras, blur y `saveLayer` en el mismo fixture.
Su comparación con la variante sin efectos aísla el coste visual sobre una
estrategia de texto que ya ha sido validada por separado.

`editor_interaction_effects` usa esa ruta híbrida para un guion medido de 20 s:
4 s de paneo, 4 s de zoom 0,64x→1x, 4 s de selección y arrastre, 4 s de edición
incremental del texto seleccionado y 4 s de reposo. Desde metric v9 añade frames,
build/raster/pipeline p95, pipeline p99/máximo e intervalo visible máximo para
cada fase. Así un pico queda atribuido a una interacción concreta sin depender
de automatización ADB ni de la precisión de eventos táctiles externos.

Metric v10 conserva los contadores históricos de 8,33 y 16,67 ms, pero añade
una clasificación basada en `display_refresh_hz`: presupuesto real de pipeline,
máximo expresado en periodos e intervalos que superan 1,5 y 2,5 periodos. Los
puntos medios toleran el jitter alrededor del vsync y distinguen con claridad
un intervalo de dos o tres refrescos tanto a 60 como a 120/144 Hz.

`touch_input_effects` mantiene la cámara bajo control de eventos reales mientras
la ventana está midiendo. En Android, el runner v11 inyecta mediante `adb input`
una selección, un arrastre y un paneo reproducibles. Registra cuántos eventos
`Scale` llegan a Flutter y aproxima la latencia desde cada callback hasta el
siguiente `rasterFinishWallTime`. Esta medida incluye despacho de entrada,
lógica del gesto y presentación del frame dentro de la instrumentación Flutter,
pero no sustituye una medida fotodiodo/cámara de dedo a píxel ni cubre multitouch
o IME.

Para una aproximación energética A–B–A con el teléfono desconectado del
cargador se puede lanzar en segundo plano:

```powershell
.\measure_android_energy.ps1 -DeviceSerial '<serial-adb>'
```

El script compara dos tramos de reposo con un tramo de carga y conserva las
muestras de `dumpsys battery`. Es solo un proxy de sistema. Si el contador de
carga no cambia al menos una vez en cada tramo, el resumen devuelve
`result=inconclusive` y no publica potencia incremental: repartir una
actualización tardía entre fases produciría una cifra falsa.

Para generar una matriz visual reproducible de los tres niveles a zoom 0,75x,
1,25x y 2x en Windows:

```powershell
.\capture_atlas_quality.ps1
```

Las nueve capturas y sus metadatos se guardan bajo `portfolio-local`. El modo
de captura acepta `--preview-scale` y `--atlas-pixel-ratio`; este último fuerza
el nivel solo para inspección visual y no cambia la política adaptativa.

El script compila solo `arm64`, instala el APK, conserva un informe por proceso
y rechaza ejecuciones cuya ventana medida no este entre 19,5 y 20,5 segundos.
Por defecto deja cinco segundos de enfriamiento entre procesos. Al iniciar
tolera hasta 15 segundos para que reaparezca un único dispositivo ADB
autorizado; nunca elige automáticamente entre varios dispositivos.
Después de instalar realiza un arranque de preflight que verifica el backend
Impeller antes de medir y se detiene durante el warm-up. Cada run vuelve a
consultarlo; si Android omite la línea informativa, usa solo el valor confirmado
por ese preflight o por un run anterior del mismo APK.

No mezclar ejecuciones con distinta frecuencia, alimentación o política de
energía. Un smoke sin cargador cambió la pantalla del equipo de 144 a 60 Hz y
se descartó como dato comparativo; la métrica v3 hizo visible el cambio.

`Copiar CSV` conserva cada tiempo de frame para analisis y graficas. El resumen
no incluye esa serie larga y es el formato apropiado para una ficha de portfolio.

Tambien se puede arrastrar el fondo, usar la rueda para zoom y arrastrar un
objeto para inspeccion manual. La ejecucion automatica es la comparable.

## Interpretacion

Este primer prototipo valida el bucle basico de pintura e interaccion. El proxy
energético disponible en el POCO resultó demasiado granular para ventanas
cortas; tampoco mide tiempo GPU separado, IME, stylus ni accesibilidad. No
debe usarse para aceptar Flutter hasta completar la matriz definida en
`../../docs/performance/benchmark-plan.md`.

## Evidencia para portfolio

Conservar por cada campana: captura de la escena, resultado copiado, datos del
equipo, modo de compilacion, commit, observaciones y una conclusion que separe
hallazgos de hipotesis. Los datos adversos tambien son resultados utiles.
