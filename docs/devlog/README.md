# Devlog

Registro cronológico de avances, hallazgos y cambios de dirección. No sustituye ADR, roadmap ni documentación normativa.

## 2026-11-26 — Inspector por herramienta

Posición, Tamaño, Apariencia, Geometría y Texto montan sus propias vistas.
La misma acción de la barra abre, cambia u oculta su panel en ambos layouts.
La posición de scroll se conserva por herramienta y documento. La navegación
ya no depende de anclas y mantiene la cámara y la selección. Texto dispone de
una herramienta contextual sin acoplar su barra del lienzo al panel.

Pasaron 476 pruebas. Se revisaron las cinco vistas renderizadas a 1200 y
393 px y se comprobó la restauración del scroll al alternar herramientas.

## 2026-11-26 — Controles contextuales de texto

El inspector reúne la tipografía antes de Relleno y la barra oscura se sitúa
junto a la selección, dentro del área que dejan libre los paneles. Ambas
superficies ofrecen cuatro estilos iniciales que aplican tamaño, peso e
interlineado como una operación reversible. Se reutilizan el control de
relleno, los menús y las acciones del editor. Caja y OpenType conservan sus
controles en el panel de detalle.

Pasaron 473 pruebas. Se revisaron el inspector, la barra y el menú de estilos
renderizados a 1200 y 393 px, y se comprobó el arranque de Windows Release.

## 2026-11-25 — Integración de los controles de texto

Texto abre dos paneles con las filas, encabezados, menús y botones compartidos
del editor. El inspector conserva el tamaño y el contenido del bloque en línea.
Buscar puede reemplazar texto en las capas visibles y desbloqueadas de la mesa
activa con un solo comando de historial, que también respeta el estado heredado
de grupos.

Se revisó el resultado renderizado a 1200 y 393 px, pasaron 471 pruebas y
se compiló Windows x64 en Debug con la edición Release en ejecución.

## 2026-11-25 — Formato de bloques de texto

El inspector permite componer texto en varias líneas, ajustar la tipografía
Inter variable, alinear dentro de una caja fija y copiar el formato y el
tamaño entre bloques. Buscar y reemplazar, cambiar mayúsculas o minúsculas y
consultar espacios, tabulaciones y saltos se hace dentro del bloque
seleccionado. El formato se guarda en JSON v11 y se dibuja en PNG con el mismo
compositor del lienzo.

Las pruebas cubren edición en anchos de 393 y 1200 px, deshacer/rehacer,
ida y vuelta JSON y recorte/alineación del PNG. El [ADR 0023](../adr/0023-formatted-text-blocks.md)
recoge el contrato y las limitaciones de SVG y los efectos por letra.

Con Flutter 3.47.6, el análisis terminó limpio y pasaron 469 pruebas. Se
compiló Windows x64 y se comprobó el arranque de la ventana. Se generaron
los APK ARM64 y x86_64. En un emulador Android API 36 x86_64 se seleccionó
una capa de texto y se activó la composición multilínea desde el inspector.
Quedan por medir la latencia y el coste de repintado en la escena S5.

## 2026-09-17 — Nace el centro de conocimiento

### Contexto

Se define Vectory como editor visual vector-first inspirado en la inmediatez de PixelLab, inicialmente para Android y Windows, con lenguaje de interfaz cercano a Framer y glassmorphism contenido.

### Decisiones registradas

- Vector-first con raster como recurso/representación auxiliar.
- Android y Windows como plataformas iniciales.
- Rendimiento como contrato: 120 FPS cuando sea posible y 60 FPS estables.
- Documento independiente del framework.
- Ninguna tecnología definitiva; Flutter entra como candidato sujeto a benchmark.

### Trabajo realizado

- Creación de fuentes de verdad para producto, UX, arquitectura y rendimiento.
- Roadmap por riesgos y puertas de salida.
- ADR iniciales para preservar decisiones fundacionales.
- Plan de benchmark, guía de perfilado y preguntas de investigación.

### Próximo paso recomendado

Congelar fixtures, dispositivos objetivo y secuencias de interacción; después construir el benchmark mínimo en Flutter y una referencia comparable antes de iniciar el editor de producción.

## 2026-09-18 — Primer benchmark Flutter para Windows

### Contexto

Se prepara el entorno nativo de Windows y se inicia el primer instrumento de
medida para Flutter. El objetivo de producto sigue siendo una experiencia fluida
en hardware de gama media; este prototipo no selecciona todavía la tecnología.

### Cambios

- Fixture S2 determinista de 200 objetos en `benchmarks/flutter_canvas/`.
- Pintura de formas, paths, texto, raster, clipping, opacidad, sombras y blur.
- Paneo, zoom, selección y transformación de un objeto.
- Secuencia automática con 2 segundos de calentamiento y 20 de captura.
- Métricas de frame p50/p95/p99, ventanas de 60/120 Hz y memoria RSS.
- Copia de resultados crudos para conservar evidencia reproducible.

### Evidencia/hallazgos

- Análisis estático y pruebas automatizadas superados.
- Compilación release de Windows completada y ventana nativa iniciada.
- La campaña v2 completó diez repeticiones y 23.307 frames: el 99,79 % del
  pipeline quedó dentro de 16,67 ms y el 85,25 % dentro de 8,33 ms en el equipo
  disponible. Es evidencia favorable para 60 Hz, no una decisión tecnológica.
- Las ablaciones identificaron layout de texto repetido como coste dominante de
  build y blur/capas como coste dominante de raster. Texto cacheado sin efectos
  mantuvo el 99,62 % del pipeline dentro de 8,33 ms en una ejecución inicial.
- Aún faltan un Windows de hardware suelo, GPU efectiva confirmada, Android de
  gama media, trazas CPU/GPU y una referencia comparable.

### Decisiones o ADR

Ninguna decisión nueva. El ADR 0003 continúa vigente: Flutter es candidato.

### Riesgos y siguiente paso

Ejecutar la campaña controlada, conservar datos por equipo y añadir una referencia
comparable antes de formular una recomendación tecnológica.

## 2026-09-18 — Referencia geométrica Rust + Vello en Windows

### Contexto

Se construye una referencia especializada para saber si el canvas geométrico de
Flutter oculta una desventaja estructural frente a un renderizador GPU más
directo. No se evalúa todavía un shell de aplicación completo en Rust.

### Cambios

- Prototipo Rust estable con Vello 0.10.0/wgpu en
  `benchmarks/rust_vello/`.
- Fixture `geometry_only` equivalente: 200 nodos, culling, cámara, selección y
  tiradores en una ventana física de 1280 x 720 px.
- Medición separada de construcción de escena, render a textura, espera de
  superficie, blit/present, trabajo CPU activo y cadencia observada.
- Script para repetir diez procesos release con backend D3D12 explícito.

### Evidencia/hallazgos

- Compilación release y tres pruebas unitarias superadas.
- Diez repeticiones sumaron 28.479 frames. La mediana entre ejecuciones fue
  7,567 ms de p95 de intervalo, 2,960 ms de p95 en `render_to_texture` y
  198,25 MB de RSS.
- El 99,78 % de los intervalos quedó dentro de 16,67 ms y el 97,72 % dentro de
  8,33 ms. Una ejecución sufrió un pico aislado de 231,819 ms y concentró 62 de
  los 63 intervalos sobre 16,67 ms.
- La geometría tampoco aparece como cuello de botella decisivo en Vello. Esta
  referencia no demuestra una ventaja suficiente para reemplazar Flutter.

### Decisiones o ADR

Ninguna decisión nueva. Rust/Vello continúa como referencia y posible motor
especializado; Flutter continúa como candidato.

### Riesgos y siguiente paso

Las métricas de Vello no incluyen timestamps GPU y no son idénticas a
`FrameTiming` de Flutter. Hay que instrumentar GPU, alinear resolución/backend y
comparar texto cacheado y efectos antes de puntuar tecnologías.

## 2026-09-18 — Texto cacheado y timestamps GPU en Vello

### Contexto

La referencia geométrica no cubría el cuello de botella de texto detectado en
Flutter ni medía GPU directamente.

### Cambios

- Variante `cached_text_no_effects` con 200 etiquetas precalculadas y 40
  imágenes recortadas.
- Timestamps GPU opcionales mediante la integración fijada de Vello 0.10.0 con
  wgpu-profiler 0.27.0.
- Feature separada para que los buffers de instrumentación no falseen RSS.
- Lanzador de campaña parametrizable por variante.

### Evidencia/hallazgos

- Diez ejecuciones y 28.741 frames: GPU p95 mediano de 1,367 ms, CPU activa p95
  de 4,168 ms y cadencia p95 de 7,651 ms.
- El 99,97 % de intervalos quedó dentro de 16,67 ms y el 97,92 % dentro de
  8,33 ms.
- Una pausa de 150,906 ms no coincidió con saturación GPU; ese run mantuvo un
  máximo GPU de 2,138 ms.
- Sin profiler, texto e imágenes añadieron aproximadamente 5,2 MB sobre
  `geometry_only` (203,4 frente a 198,2 MB).

### Decisiones o ADR

Ninguna. La evidencia no justifica migrar el motor; Vello sigue siendo
referencia y posible escape hatch.

### Riesgos y siguiente paso

El layout latino usado no cubre tipografía de producción. Antes de ampliar esta
ruta conviene alinear la campaña Flutter a la misma ventana/GPU y medir en
gráfica integrada o hardware suelo.

## 2026-09-18 — Instrumentación Flutter alineada con la referencia

### Contexto

La primera campaña Flutter no fijaba el área cliente física ni identificaba la
GPU efectiva, y su métrica de pipeline no era equivalente a la cadencia medida
en la referencia Rust/Vello.

### Cambios

- Ventana Windows no redimensionable con superficie física de 1280 x 720 px.
- Consulta del adaptador DXGI usado mediante la API del propio engine Flutter.
- Métrica v3 con intervalos entre vsync, tamaño, DPI y frecuencia de pantalla.
- Modo `--autorun` y script PowerShell para campañas reproducibles por proceso.
- Ventana temporal basada en timestamps de animación para excluir warm-up y
  absorber la entrega por lotes de `FrameTiming`.

### Evidencia/hallazgos

- Los smokes v3 confirmaron 1280 x 720 px, 125 % de escala, 144 Hz y NVIDIA
  GeForce GTX 1650 como adaptador devuelto por Flutter.
- Un smoke posterior sin cargador registró el cambio automático de pantalla a
  60 Hz. Se descartó de la comparación y confirma que alimentación/frecuencia
  deben permanecer fijas durante cada campaña.
- Análisis, tres pruebas automatizadas y compilación release de Windows pasan.
- Los smokes sirven para validar el instrumento; no sustituyen la campaña.

### Decisiones o ADR

Ninguna. No cambia la decisión tecnológica.

### Riesgos y siguiente paso

Ejecutar diez repeticiones de `geometry_only` y diez de
`cached_text_no_effects`, consolidarlas y compararlas con Vello. Después repetir
en gráfica integrada o hardware suelo y Android de gama media.

## 2026-09-18 — Comparación alineada Flutter/Vello a 60 Hz

### Contexto

El monitor externo de 144 Hz ya no estaba disponible. Se repitieron ambos
candidatos sobre la pantalla integrada de 60 Hz para validar el suelo de
experiencia bajo las mismas condiciones.

### Cambios

- Veinte procesos release válidos por motor: diez `geometry_only` y diez
  `cached_text_no_effects`.
- Flutter metric v4 filtra los lotes de `FrameTiming` mediante reloj de pared y
  registra la ventana real; una serie v3 inconsistente se descartó.
- El lanzador Rust permite guardar un informe independiente por proceso.
- Informe comparativo con cadencia, coste interno, memoria y limitaciones.

### Evidencia/hallazgos

- Ambos candidatos mantuvieron intervalos p95 por debajo de 17,4 ms y ningún
  intervalo alcanzó dos periodos de pantalla (~33,3 ms).
- Flutter con texto/raster obtuvo pipeline p95 de 9,571 ms y p99 de 14,089 ms.
- Vello con texto/raster obtuvo CPU activa p95 de 7,982 ms y GPU p95 de
  2,397 ms; estas métricas no son equivalentes al pipeline Flutter.
- La geometría base no aporta evidencia para sustituir Flutter por Vello.

### Decisiones o ADR

Ninguna. Flutter sigue como candidato principal y Vello como referencia o vía
de escape; no se selecciona tecnología todavía.

### Riesgos y siguiente paso

Medir Android de gama media, Windows con GPU integrada/hardware suelo y una
pantalla de 120/144 Hz antes de resolver el ADR tecnológico.

## 2026-09-18 — Repetición sobre Intel UHD integrada

### Contexto

La comparación a 60 Hz se repitió sobre la gráfica integrada del portátil para
aproximarse mejor al hardware suelo y separar el comportamiento de la GTX 1650.

### Cambios

- Cuarenta procesos release: diez por motor y por variante.
- Selección explícita y verificada de Intel UHD en ambos ejecutables.
- El lanzador Vello admite un selector opcional de adaptador.
- Dos smokes Vello sin profiler para acotar su impacto sobre RSS.
- Informe específico con contraste frente a la campaña GTX.

### Evidencia/hallazgos

- Flutter mantuvo intervalo p99 de 16,676 ms y ningún salto completo de
  presentación en ambas variantes.
- Flutter con texto/raster alcanzó pipeline p99 de 17,474 ms y 220 de 12.869
  frames internos superaron 16,67 ms.
- Vello alcanzó GPU p95 de 9,734 ms en geometría y 11,475 ms con texto/raster,
  aproximadamente 5,37 y 4,79 veces los valores de la GTX.
- Vello registró saltos esporádicos de al menos dos periodos en cuatro procesos
  de geometría y dos de texto/raster.
- El RSS Vello sin profiler siguió cerca de 675–678 MB; se documenta como
  memoria mapeada de atribución incierta, no como consumo físico comparable.

### Decisiones o ADR

Ninguna decisión tecnológica definitiva. La evidencia refuerza mantener
Flutter como candidato principal y Rust/Vello como referencia especializada.

### Riesgos y siguiente paso

Medir Android real de gama media y después la escena completa con efectos. La
validación de 120 FPS queda pendiente de una pantalla de 120/144 Hz.

## 2026-09-19 — Primera campaña Android real a 120 Hz

### Contexto

Se habilita Android en el benchmark Flutter y se usa un POCO X6 Pro como
primera referencia fisica. El telefono permite observar la cadencia de 120 Hz,
aunque su SoC orientado a rendimiento no representa todavia el hardware suelo.

### Cambios

- Plataforma Android reproducible y APK release ARM64.
- Autorun mediante `dart-define` e informes recuperados por canal nativo y
  `logcat`.
- Registro de dispositivo, SoC, superficie, frecuencia, bateria, temperatura,
  energia, estado termico y escalas de animacion.
- Temporizacion independiente de las escalas de animacion del sistema y
  pantalla activa durante cada medida.
- Lanzador PowerShell que valida dispositivo, variante y ventana temporal.
- Veinte procesos validos: diez por variante.

### Evidencia/hallazgos

- Ambas variantes registraron intervalo p50 de 8,300 ms y p95 cercano a 8,35
  ms sobre la pantalla nativa de 120 Hz.
- Geometria obtuvo pipeline p95 de 5,094 ms; texto/raster cacheado, 6,295 ms.
- El p99 de intervalo rondo 16,6 ms y hubo picos aislados de 25-33 ms. La
  evidencia favorece una experiencia muy fluida, no 120 FPS bloqueados.
- El estado termico permanecio en 0 y la bateria entre 34,8 y 35,5 °C.
- Los smokes iniciales revelaron fallos de instrumentacion y se descartaron
  antes de la campana final.

### Decisiones o ADR

Ninguna decision tecnologica definitiva. Flutter sigue como candidato
principal y Rust/Vello como referencia especializada.

### Riesgos y siguiente paso

Repetir en un Android de menor potencia y medir la escena completa con efectos,
energia y entrada real antes de resolver el ADR tecnologico.

## 2026-09-19 — Hardware suelo Android con Realme 5 Pro

### Contexto

La campaña del POCO no representaba el dispositivo mínimo. Se repite el mismo
instrumento en un Realme 5 Pro de 2019 con Snapdragon 712, Adreno 616, Android
11 y pantalla de 60 Hz.

### Evidencia/hallazgos

- Veinte procesos válidos: diez de geometría y diez de texto/raster cacheado.
- Ambas variantes registraron aproximadamente 58,2 frames por segundo, p50 de
  un periodo y p99 de dos periodos de pantalla.
- Los máximos por proceso rondaron 50 ms, equivalentes a tres periodos.
- Pipeline p95 de 9,768 ms en geometría y 19,634 ms con texto/raster.
- Texto/raster superó el presupuesto interno de 16,67 ms; el objetivo estricto
  de 60 FPS estables no se considera superado.
- La temperatura de batería permaneció entre 32,4 y 33,4 °C y el estado térmico
  fue 0, por lo que no se observó throttling.

### Decisiones o ADR

Ninguna decisión tecnológica definitiva. El Realme pasa a ser una referencia
de regresión útil y el riesgo prioritario se concentra en texto/raster.

### Riesgos y siguiente paso

Perfilar y optimizar texto/raster en el Realme, repetir la campaña y exigir una
mejora antes de añadir efectos o cerrar el ADR tecnológico.

## 2026-09-20 — Atlas de texto y métrica Android corregida

### Contexto

El baseline del Realme 5 Pro situó texto e imágenes por encima del presupuesto
interno de 60 Hz. La investigación de editores visuales recomendó separar el
coste y ensayar representaciones raster derivadas durante la interacción.

### Cambios

- Ablaciones independientes de texto e imágenes para localizar el cuello.
- Variante con las 200 etiquetas en un atlas temporal a 3x.
- Metric v5 sin actualizaciones del HUD durante `autorun`.
- Detección del backend Impeller efectivo desde el log del engine.
- Arranque Android bloqueante y validado para campañas repetibles.
- Suite Android desacoplada y reanudable con estado, PID, logs y metadatos.
- Consolidación automática de medianas, rangos y contadores en `summary.txt`.
- Metric v6 con caché de texto paginada, revisiones e invalidación segura.
- Telemetría de construcción, dimensiones y memoria estimada de las páginas.

### Evidencia/hallazgos

- El texto aislado obtuvo pipeline p95 de 18,978 ms; las imágenes aisladas,
  10,356 ms. Son smokes diagnósticos, no agregados.
- Diez procesos por variante bajo metric v5 redujeron pipeline p95 de 17,204 a
  10,962 ms y p99 de 20,983 a 11,664 ms con el atlas.
- Los frames internos sobre 16,67 ms bajaron de 661/12.011 a 3/12.016.
- Una segunda suite 10+10 reprodujo el resultado: pipeline p95 de 17,374 a
  10,827 ms, p99 de 20,958 a 11,739 ms y frames sobre 16,67 ms de 654 a 5.
- La mediana RSS no aumentó: 158,25 MB en baseline y 155,95 MB con atlas.
- Los `ui.Picture` por nodo y de escena completa fueron descartados por coste o
  granularidad inadecuados.
- La cola v4 estaba contaminada por el cálculo periódico del propio HUD y el
  Realme usa finalmente Impeller OpenGLES, no Vulkan.
- Un smoke v6 dividió las etiquetas en dos páginas de 980 x 980 px, estimó
  7,327 MiB RGBA y midió 65,813 ms de construcción fuera del warm-up. Su
  pipeline p95 durante interacción fue 10,912 ms.
- La campaña v6 10+10 obtuvo pipeline p95 de 17,225 ms en referencia y
  10,971 ms con páginas; p99 de 20,945 y 11,619 ms, respectivamente.
- Los frames internos sobre 16,67 ms bajaron de 654/12.003 a 3/12.012. La
  construcción del atlas tuvo mediana de 60,559 ms y rango de 50,046-86,738 ms.
- Metric v7 añade sustitución atómica por revisión. Un smoke reconstruyó en
  6,134 ms una página caliente con 100 etiquetas, frente a 102,840 ms del build
  frío completo.
- Diez procesos metric v7 situaron esa reconstrucción en 8,565 ms de mediana,
  con rango de 3,804-36,983 ms. Cinco superaron 8,33 ms y dos superaron
  16,67 ms, por lo que la sustitución debe seguir siendo asíncrona aunque la
  mediana sea muy inferior al build completo.
- Una campaña 512 px redujo la reconstrucción mediana a 3,541 ms, pero elevó
  pipeline p95 de 11,007 a 11,774 ms y la construcción fría de 52,886 a
  195,958 ms. Mantiene los mismos 7,327 MiB estimados repartidos en diez
  texturas, por lo que no reemplaza al límite de 1024 px.
- El runner verifica Impeller con un arranque de preflight y ya no interpreta
  los avisos nativos de Gradle en `stderr` como fallos si el proceso termina con
  código cero.
- Diez procesos con páginas de 768 px descartaron el supuesto punto intermedio:
  reconstrucción mediana de 9,219 ms, pipeline p95 de 11,836 ms y build frío de
  137,410 ms. Las tres cifras son peores que con 1024 px.
- Metric v8 comparó diez procesos estables con diez que reconstruyen una página
  de 1024 px durante la animación. Los percentiles globales casi no cambiaron,
  pero el intervalo máximo mediano pasó de 16,797 a 33,338 ms y el total máximo
  de 25,656 a 43,227 ms.
- Las diez reconstrucciones activas provocaron un salto alineado de al menos
  dos periodos; dos alcanzaron unos 50 ms. El intercambio atómico conserva la
  corrección visual, pero no aísla el coste de rasterización y subida.
- Una comparación 10+10 mantuvo una etiqueta seleccionada fuera del atlas y la
  pintó en vivo. Pipeline p95 subió de 11,714 a 13,692 ms y p99 a 14,746 ms,
  pero los diez máximos visibles quedaron entre 16,741 y 17,046 ms, sin saltos
  de dos periodos.
- El cierre diferido espera 100 ms tras el gesto, admite cancelación por revisión
  y vuelve atómicamente al atlas. Un smoke reconstruyó en 16,102 ms fuera de la
  ventana; durante el gesto mantuvo p95 de 13,588 ms e intervalo máximo de
  16,949 ms.
- La calidad adaptativa añade niveles 1,5x/3x/6x, histéresis y un cambio atómico
  tras 150 ms de reposo; nunca cambia de nivel durante el gesto.
- En un smoke Windows a DPR 1,25 y escala 0,64 eligió 1,5x: redujo la textura
  estimada de 8,434 a 2,440 MiB y el build frío de 60,379 a 14,789 ms frente a
  3x, con pipeline p95 prácticamente idéntico (6,650 frente a 6,647 ms).
- Una matriz reproducible de nueve capturas comparó atlas 1,5x/3x/6x a zoom
  0,75x/1,25x/2x. A 0,75x, 1,5x fue adecuado; a 1,25x y 2x quedó visiblemente
  más blando. Entre 3x y 6x no apareció una mejora clara ni siquiera a 2x.
- En Realme, diez transiciones a un atlas 6x completo tardaron 149,476 ms de
  mediana, usaron 27,826 MiB y causaron un intervalo máximo mediano de 41,663
  ms. Limitarlo al viewport y fragmentarlo redujo coste, pero no evitó saltos de
  33–50 ms en los smokes.
- El fallback a texto vivo para las 54 etiquetas visibles completó diez procesos
  sin saltos de dos frames: intervalo alineado mediano de 16,676 ms, pipeline
  máximo alineado de 13,181 ms y p95 global de 10,912 ms, conservando el atlas
  3x de 7,327 MiB.
- En POCO a 120 Hz, la misma ruta completó diez procesos con pipeline p95 de
  5,122 ms, máximo alineado de 5,434 ms e intervalo alineado de 8,383 ms. Hubo
  máximos globales aislados de hasta 24,917 ms fuera de la transición.
- Una desconexión ADB tras cuatro runs validó la reanudación: conservó los
  informes existentes y generó únicamente los seis restantes.
- Diez procesos POCO con sombras, blur y `saveLayer` elevaron pipeline p95 de
  5,122 a 6,310 ms y p99 de 5,781 a 7,230 ms frente a la ruta sin efectos.
  Los diez cambios a texto vivo conservaron intervalos alineados de un periodo
  y no hubo intervalos globales sobre 16,67 ms.
- En Realme, los mismos efectos elevaron pipeline p95 de 10,912 a 13,534 ms y
  p99 de 11,668 a 14,524 ms. Conservan margen para 60 Hz y ningún intervalo
  visible alcanzó dos periodos; el máximo fue 16,968 ms.
- Metric v9 añade un guion determinista de paneo, zoom, selección/arrastre,
  edición incremental y reposo, con métricas separadas para cada fase. El smoke
  Windows a 144 Hz cubrió los 20 s con 590–614 frames por fase; valida el
  instrumental, pero no sustituye las campañas Android.
- En Realme, diez procesos del guion mantuvieron todos los intervalos visibles
  por debajo de 16,951 ms. Paneo fue la fase sostenida más cara con pipeline
  p95 de 14,495 ms; selección/arrastre tuvo un máximo interno mediano de 19,109
  ms sin provocar un salto visible de dos periodos.
- En POCO, el guion obtuvo pipeline global p95 de 5,856 ms y p99 de 6,714 ms;
  zoom fue la fase sostenida más cara con p95 de 6,154 ms. Nueve procesos
  mostraron algún intervalo aislado de dos periodos y dos alcanzaron 24,9 ms en
  reposo, por lo que los percentiles cumplen 120 FPS sin una cadencia perfecta.
- Metric v10 sustituye la interpretación de umbrales redondeados por periodos
  derivados de los Hz registrados. Un smoke a 144 Hz clasificó 6,950 ms como
  1,001 periodos, 13,900 ms como 2,002 y 17,702 ms como 2,549; el consolidador
  preservó los nuevos contadores y máximos por fase.
- Metric v11 validó la ruta Android→Flutter con tres gestos inyectados y 248
  eventos emparejados. Callback→siguiente raster obtuvo p50 3,685 ms, p95 6,843
  ms y máximo 9,304 ms. La escena confirmó selección, transformación y paneo;
  también apareció un hitch global aislado de 33,203 ms que la muestra única no
  permite atribuir.
- El proxy energético A–B–A completó 71 muestras sin alimentación externa,
  pero `Charge counter` permaneció congelado durante reposo inicial y carga, y
  publicó sus dos únicos saltos durante el reposo final. Se descartan las
  potencias derivadas y el instrumental queda marcado como inconcluso; repetir
  el mismo método no aportaría evidencia comparable.

### Decisiones o ADR

Ninguna decisión tecnológica definitiva. La evidencia favorece mantener
Flutter y diseñar una caché raster derivada e invalidable antes de introducir
un motor especializado.

### Riesgos y siguiente paso

Resolver el ADR tecnológico con la evidencia acumulada. La energía queda como
control posterior que requiere instrumental externo o telemetría más fina.

## 2026-09-21 — Selección tecnológica inicial

### Contexto

Las campañas ya cubren Windows con GPU dedicada e integrada, Android de 60 y
120 Hz, texto, imágenes, efectos, calidad adaptativa, interacción por fases,
entrada táctil reproducible y una referencia Rust/Vello. El proxy energético
quedó explícitamente inconcluso.

### Decisiones o ADR

El [ADR 0006](../adr/0006-flutter-initial-application-and-renderer.md) selecciona
Flutter y Dart para la aplicación y el canvas inicial de Android y Windows.
Rust/Vello permanece como referencia y vía de escape. Documento, comandos,
formato y evaluación de escena deben conservar contratos independientes del
framework.

### Motivo

Flutter mantiene la cadencia visible de 60 Hz en el Realme y margen p95 para
120 Hz en el POCO con la ruta híbrida medida. La comparación Windows no mostró
una ventaja de extremo a extremo que justifique introducir ahora un motor Rust.
La decisión reconoce los hitches aislados, el escaso margen del hardware suelo
y las áreas aún no medidas; no declara que Flutter sea universalmente superior.

### Riesgos y siguiente paso

Crear un flujo vertical mínimo fuera del benchmark: documento portable, comando
reversible, viewport Flutter y round-trip probado. IME, stylus, S3/S5, sesiones
largas y energía válida pasan a controles del producto y disparadores de
revisión, no a motivos para prolongar indefinidamente la Fase 0.

## 2026-09-21 — Primer flujo vertical de producción

### Contexto

Tras aceptar Flutter, el primer incremento debía demostrar que el benchmark no
se convertiría accidentalmente en la arquitectura del producto.

### Cambios

- Scaffold independiente en `apps/vectory` para Android y Windows.
- Documento Dart puro con artboard, rectángulo, texto e identidades estables.
- Codec JSON versionado que excluye selección y estado efímero.
- Comando de movimiento con undo/redo y descarte correcto de la rama redo.
- Drag con previsualización sin revisiones intermedias y un único comando al
  finalizar.
- Adaptador `CustomPainter` con hit-testing, selección y tiradores básicos.

### Evidencia/hallazgos

- `flutter analyze` termina sin incidencias.
- Once pruebas cubren modelo, orden/hit-testing, validación del codec,
  round-trip, historial, gesto y shell de widgets.
- Las once pruebas pasan.
- Compilación release validada en Windows y Android ARM64; el APK resultante
  ocupa 14,8 MB.

### Decisiones o ADR

No cambia el ADR 0006. El JSON v1 es instrumental y no fija todavía el formato
nativo público.

### Riesgos y siguiente paso

La Fase 0 queda cerrada y comienza la Fase 1. El siguiente incremento debe
añadir persistencia atómica real y pruebas de recuperación, sin mezclar I/O con
el modelo ni bloquear el hilo de interacción.

## 2026-09-21 — Persistencia local recuperable

### Cambios

- Puerto `DocumentStore` independiente de archivos y plataforma.
- Adaptador que escribe una copia temporal con `flush`, conserva el principal
  anterior como respaldo y completa mediante renombrado local.
- Apertura que valida principal, temporal y respaldo, y elige por revisión y
  prioridad determinista.
- Límite de 16 MiB aplicado antes de decodificar una copia local.
- Reparación del principal tras recuperar una copia temporal o de respaldo.
- Directorio privado resuelto con `path_provider` en Android y Windows.
- Estados de guardado/carga visibles y confirmación antes de descartar cambios
  sin guardar.

### Evidencia/hallazgos

- Veintiuna pruebas pasan con análisis estático limpio.
- Las pruebas simulan escritura interrumpida, principal corrupto, respaldo
  válido, todas las copias inválidas y fallo de almacenamiento.
- Builds release Android ARM64 y Windows enlazan correctamente el adaptador de
  directorios.

### Decisiones o ADR

No se fija aún el formato público. JSON v1 y los nombres de archivo son una
implementación interna reemplazable detrás de los contratos existentes.

### Riesgos y siguiente paso

El renombrado es local y recuperable, pero todavía no incluye recursos
empaquetados, migraciones ni selector de archivos del usuario. El siguiente
incremento debe ampliar el editor con creación de nodos y una lista/inspector
mínimos antes de abordar exportación.

## 2026-09-21 — Creación y capas responsive

### Cambios

- Inserción y eliminación inmutables con validación de identidad global.
- Comandos `AddNodeCommand` y `RemoveNodeCommand` que restauran el índice exacto
  de capa al deshacer.
- Creación de rectángulos y texto con identidad de sesión, selección automática
  y borrado reversible.
- Panel de capas ordenado de frente a fondo e inspector inicial de posición y
  tamaño.
- Panel persistente en escritorio y hoja modal en pantallas Android estrechas.

### Evidencia/hallazgos

- Veintisiete pruebas pasan con análisis estático limpio.
- Las pruebas cubren orden inmutable, IDs duplicados, add/delete con undo/redo,
  selección por capa y el flujo responsive en un viewport de 393 x 852.
- La selección sigue siendo estado de sesión: si undo elimina el nodo
  seleccionado, el controlador descarta la referencia huérfana.

### Decisiones o ADR

No cambia el ADR 0006. La lista visual refleja el orden persistido del documento
sin introducir widgets o tipos Flutter en el núcleo.

### Riesgos y siguiente paso

El inspector todavía es de lectura y no existen imágenes ni exportación. El
siguiente incremento debe producir PNG y un subconjunto SVG desde el mismo
snapshot lógico, con pruebas de dimensiones y orden de pintura.

## 2026-09-21 — Primera exportación PNG y SVG

### Cambios

- Puerto de exportación independiente del almacenamiento y del controlador.
- PNG generado desde la misma pintura Flutter que usa el viewport, excluyendo
  overlays de selección.
- SVG en Dart puro para fondo, rectángulos y texto, conservando orden, color,
  opacidad y radios.
- Escritura temporal con `flush` y renombrado final en la ubicación de descarga
  que ofrece cada plataforma.
- Fallback al directorio de documentos de la aplicación si la primera ubicación
  no está disponible o no permite escritura, con estado visible en la interfaz.
- Menú de exportación PNG/SVG y ruta final presentada al usuario.

### Evidencia/hallazgos

- Treinta y cinco pruebas pasan con análisis estático limpio.
- El test PNG decodifica la imagen, valida dimensiones 2x y comprueba píxeles
  solapados para demostrar el orden de pintura.
- Los tests SVG validan dimensiones, escape XML, opacidad y orden de capas.
- Se simulan colisiones, destino preferido no escribible y fallo de exportación
  sin inutilizar el editor.
- Builds release Android ARM64 y Windows completan correctamente.

### Decisiones o ADR

No cambia el formato nativo ni el ADR 0006. Los exportadores leen snapshots y
no son una ruta alternativa de mutación del documento.

### Riesgos y siguiente paso

El layout de texto SVG depende del visor y todavía no hay fuentes embebidas,
imágenes, escalas configurables ni una acción Android de compartir/guardar en el
sistema. El siguiente incremento de producto debe hacer editables posición,
tamaño, color y contenido de texto, y después incorporar nodos de imagen.

## 2026-09-21 — Inspector editable y reversible

### Cambios

- Comando genérico de reemplazo con snapshots antes/después del nodo.
- `copyWith` inmutable para rectángulos y texto.
- Edición de X/Y, ancho/alto y color en ambos tipos de nodo.
- Radio de esquina para rectángulos y contenido/tamaño para texto.
- Confirmación al pulsar “hecho” o perder foco: una edición genera un solo paso
  de historial, no uno por pulsación.
- Entrada decimal con punto o coma y rechazo visible de dimensiones, tamaños o
  colores inválidos.

### Evidencia/hallazgos

- Treinta y nueve pruebas pasan con análisis estático limpio.
- Las pruebas cubren reemplazo completo, undo/redo, propiedades de ambos tipos,
  sincronización del campo tras undo, coma decimal y rechazo de ancho cero.
- El panel con todos los campos continúa validado en un viewport móvil de
  393 x 852 sin desbordamientos.

### Decisiones o ADR

Las propiedades persistentes cambian exclusivamente mediante comandos. El
estado interno de los campos y el foco permanecen en presentación y no se
serializan.

### Riesgos y siguiente paso

Faltan selección múltiple, controles visuales de color y edición tipográfica
rica. El siguiente incremento vertical debe introducir nodos de imagen con
recurso estable, codec, pintura, historial y exportación.

## 2026-09-21 — Primera base jerárquica de capas

### Contexto

Las referencias visuales locales sitúan Capas a la izquierda, permiten ocultar
el panel y usan iconos por tipo. La interacción objetivo para móvil y escritorio
es mantener pulsado y arrastrar para ordenar o anidar, sin introducir todavía
el tratamiento avanzado de bordes de las referencias.

### Cambios

- `GroupNode` estructural con hijos anidados, límites derivados y movimiento de
  todo el subárbol.
- Búsqueda, selección, reemplazo, borrado, pintura, JSON y SVG recursivos.
- Reordenación y cambio de padre mediante comandos reversibles.
- Árbol de capas a la izquierda en escritorio, ocultable y modal en móvil.
- Iconos de rectángulo, texto y grupo, expansión/contracción y resaltado azul
  neutro.
- Arrastre con pulsación prolongada para reordenar, anidar y devolver capas al
  nivel principal.

### Validación

- Análisis estático sin incidencias.
- 45 pruebas automatizadas cubren jerarquía, ciclos, round-trip, historial y
  posición/ocultación del panel.

### Siguiente paso

Validar la interacción real en PC y Android antes de ampliar el sistema visual
o añadir nuevos tipos de nodo.

## 2026-09-23 — Base de personalización del UI Lab

### Contexto

El diseño del UI Lab externo avanzó en pestañas, capas, movimiento, menús,
estilo, biblioteca de colores y creación. Se necesitaba preservar las
decisiones visuales y evitar que el acento de interfaz cambiase colores del
documento.

### Cambios

- Catálogo de temas por ID, preferencias inmutables y roles de color en el Lab.
- Ajustes accesibles desde la V: acento predefinido o HEX y reducir movimiento.
- Registro de secciones de ajustes extensible por ID.
- Panel de capas de escritorio con anchura inicial 288 px y ajuste limitado por
  el lienzo, ratón, teclado y acción accesible; mantiene la medida al ocultarse.
- Fichas de [traspaso UX](../ux/ui-lab-handoff.md) y
  [estrategia de personalización](../architecture/ui-customization-extensions.md).

### Evidencia y límites

- Análisis estático, siete pruebas de widgets y compilación Windows release
  superados. Los tests incluyen cambio de acento, reducción de movimiento y
  anchura del panel. Falta medir rendimiento en Android/Windows tras integrar
  los widgets.
- Persistencia de preferencias, tema claro completo e instalación de temas o
  plugins siguen pendientes. El Lab permanece separado de producción.

### Siguiente paso

Revisar la apariencia actualizada, migrar los colores neutros restantes a
tokens y portar por componentes con medición y pruebas de accesibilidad.

## 2026-09-30 — Primer traslado funcional del snapping del UI Lab

### Contexto

Se inicia el traslado incremental de las interacciones ya exploradas en el UI
Lab al editor principal para poder probarlas con documentos, historial y
exportación reales en Windows y Android, manteniendo el Lab separado.

### Cambios

- Motor de snapping geométrico sin Flutter, con sesión e índice espacial por
  gesto, integrado en el arrastre de nodos de la mesa activa.
- Guías transitorias sobre el lienzo; umbrales y grosor visual adaptados al
  zoom, bypass temporal con `Alt` en PC.
- Previsualización sin revisión nueva y un único comando reversible al soltar.
- La cabecera de selección conserva su altura en pantalla estrecha durante el
  gesto para no desplazar el viewport bajo el dedo.
- El acento inicial de la aplicación usa el azul de referencia del Lab.

### Evidencia/hallazgos

- Análisis estático limpio y 80 pruebas automatizadas, incluidas pruebas de
  gesto de escritorio y móvil, motor, historial, zoom y bypass.
- Compilaciones release de Windows y Android verificadas por separado.
- Las pruebas de widget y las compilaciones no sustituyen una medición de
  latencia ni una sesión manual en dispositivos físicos.

### Decisiones o ADR

No cambia el formato del documento ni se añade persistencia a las guías. El
motor vive en la capa de aplicación y el Lab conserva su ciclo independiente.

### Riesgos y siguiente paso

Conectar los gestos de resize, rotación y radios del editor principal a los
métodos ya disponibles del motor; medir coste por frame e interacción real en
hardware Windows/Android antes de declarar cumplido el presupuesto de
rendimiento. Los checkpoints requieren diseño propio de almacenamiento y no
se infieren de este traslado.

## 2026-09-30 — Transformaciones directas en el editor principal

### Contexto

El motor de snapping ya actuaba sobre movimientos, pero el editor principal
seguía mostrando una caja de selección sin tiradores funcionales. El siguiente
incremento debía poder editar geometría real sin perder historial, guardado ni
exportación.

### Cambios

- Ocho tiradores de tamaño, uno de rotación y cuatro de radio por esquina para
  rectángulos; el texto dispone de tamaño y rotación. Su posición visual y su
  zona de toque se calculan con el mismo módulo y se adaptan al zoom.
- Previsualización transitoria y un comando reversible por gesto; tamaño,
  rotación y radios usan las sesiones del motor de snapping, con `Alt` como
  bypass temporal en escritorio. El borde opuesto queda fijo al redimensionar
  formas giradas.
- Hit-testing orientado y pintura/exportación PNG y SVG de formas giradas.
  Los radios independientes se exportan como path SVG cuando no son uniformes.
- Formato JSON interno versión 2 para ángulo y radios; lectura de la versión 1
  con rotación cero y radio uniforme. La versión nueva impide que lectores
  antiguos descarten silenciosamente estas propiedades al volver a guardar.
- Los objetos diminutos muestran menos tiradores para preservar una zona
  central desde la que moverlos.

### Evidencia/hallazgos

- Análisis estático limpio y 94 pruebas automatizadas. Cubren redimensionado,
  rotación, radios, snapping, cancelación, undo/redo, migración v1, SVG, píxeles
  PNG y gestos de widget en tamaños de escritorio y móvil.
- Compilaciones release de Windows y Android completadas. La prueba manual en
  dispositivo se verifica por separado.
- Aún falta medir latencia y frame pacing en gestos sostenidos sobre hardware
  objetivo; estas pruebas de corrección no prueban el presupuesto de FPS.

### Decisiones o ADR

El formato sigue siendo interno, sin compatibilidad pública prometida. La
separación documento/comandos/sesión se conserva; no cambia la estrategia de
almacenamiento ni adelanta el diseño de checkpoints.

### Riesgos y siguiente paso

Los grupos conservan su selección y reordenación de capas, pero este incremento
no añade transformación directa de grupos. Faltan selección múltiple,
controles de transformación avanzados y evaluación de rendimiento en
escenas densas y dispositivos reales. El siguiente traspaso puede abordar la
interfaz responsive del editor sin duplicar el estado de documento.

## 2026-09-30 — Estructura responsive del editor principal

### Contexto

Después de integrar snapping y transformaciones directas, el editor real
seguía agrupando capas e inspector en el mismo panel. Se porta la siguiente
parte del UI Lab sin copiar su estado de demostración al documento.

### Cambios

- Capas a la izquierda en PC, ocultables y redimensionables entre 248 y 360 px;
  doble clic restaura 288 px. El control ofrece flechas de teclado y acciones
  de accesibilidad para ajustar su tamaño.
- Inspector independiente a la derecha con secciones Mover, Tamaño, Estilo y
  Vector, reutilizando los comandos reales de geometría, color y texto. Pulsar
  la sección activa cierra el panel; cambiar de sección no modifica la
  selección ni la revisión del documento.
- Lienzo central con dock de creación real en PC. En móvil, herramientas
  inferiores, inspector contextual superpuesto y cajón lateral de capas, sin
  hoja modal para este flujo. Las transiciones respetan movimiento reducido.
- Tokens de estructura y animación concentrados en presentación; no se añade
  ninguna propiedad al formato del documento ni dependencia del UI Lab.

### Evidencia/hallazgos

- `flutter analyze` limpio y 98 pruebas automatizadas, incluidas apertura y
  cierre de paneles, creación por comandos, teclado del separador y cambio de
  tamaño de ventana entre móvil y PC.
- Compilaciones release de Windows y Android completadas. La aplicación de
  Windows abre y responde; Android no figuraba como dispositivo conectado al
  verificarlo. Las pruebas de widget no son una medición de frame pacing.

### Decisiones o ADR

La estructura vive sólo en presentación. El dock no muestra controles de
medios o formas que el modelo todavía no puede crear.

### Riesgos y siguiente paso

Falta trasladar la barra de pestañas/ventana, menús e iconografía aprobados,
controles avanzados del inspector y la creación móvil directa. Medir tiempos
de frame y accesibilidad real antes de cerrar el traspaso del Lab.

## 2026-09-30 — Barra compacta y marco de Windows del editor

### Contexto

Tras el traspaso responsive, la cabecera Material y la banda permanente de
revisión/diagnóstico seguían exponiendo la interfaz anterior y consumían
espacio del lienzo. El Lab tiene una barra de pestañas y marco más limpios,
pero la aplicación principal todavía gestiona un solo documento.

### Cambios

- La franja superior presenta una única pestaña vinculada al nombre de la
  mesa activa. Su punto de cambios sin guardar desaparece tras guardar; no se
  muestran pestañas ni botones de añadir/cerrar proyectos sin soporte real.
- Abrir copia local, guardar y exportar PNG/SVG permanecen conectados a los
  servicios de producción mediante un menú compacto con entrada/salida suave;
  `Ctrl+O` y `Ctrl+S` funcionan como atajos. Desaparecen las filas persistentes
  de revisión, selección y estado de exportación; los resultados de acciones
  se comunican cuando ocurren.
- Windows dibuja la barra de ventana en Flutter, conserva la zona nativa de
  redimensionado y esquinas redondeadas, y muestra minimizar, maximizar y
  cerrar sólo en ancho de PC. Esos controles no aparecen en Android ni en la
  previsualización estrecha. Los tiempos de transición se centralizan y
  respetan la preferencia de movimiento reducido.
- El botón de cierre personalizado solicita decisión ante cambios sin guardar.
  Esto aún no intercepta todos los cierres externos del sistema operativo.

### Evidencia/hallazgos

- `flutter analyze` limpio y 101 pruebas automatizadas, incluidas pestaña
  vinculada al documento, guardado/indicador, atajo, menú, visibilidad de
  controles en ancho estrecho y confirmación de cierre personalizado.
- Compilaciones release de Windows y Android completadas. El ejecutable nuevo
  de Windows abre y responde. El marco nativo necesita además una comprobación
  manual de los bordes de redimensionado y del aspecto
  maximizado/restaurado en Windows; no se midió rendimiento en el móvil.

### Decisiones o ADR

La barra y el menú son presentación. El documento, historial y formato de
persistencia no cambian; las pestañas múltiples esperan al modelo real de
proyectos, evitando estado ficticio que luego habría que retirar.

### Riesgos y siguiente paso

Quedan elementos visuales heredados en capas e inspector y falta el home del
Lab. Seguir el traspaso por zonas, comparar escritorio/móvil en dispositivos
reales y medir frame pacing antes de declarar integrada toda la interfaz.

## 2026-10-01 — Capas e inspector compartidos con el estilo del Lab

### Contexto

El marco responsive y la barra compacta ya estaban integrados, pero las filas
de capas y los campos del inspector conservaban la presentación anterior.
Este quinto incremento sustituye esos controles sin importar estado ficticio
del Lab ni modificar el formato de persistencia.

### Cambios

- Árbol de capas compacto, iconos SVG Lucide locales, selección y hover suaves,
  expansión animada de grupos y menú contextual compartido con el inspector.
  Reordenar, anidar, sacar del grupo y eliminar usan comandos reales.
- Inspector modular reutilizado en PC y móvil: posición, alineación al lienzo,
  movimiento preciso en ocho direcciones, dimensiones con proporción opcional,
  rotación, color hexadecimal, opacidad, texto y radios independientes.
- Campos estables durante actualizaciones externas: conservan entrada pendiente
  y caret, confirman al enviar o perder foco y permiten cancelar con Escape.
  La proporción bloqueada actualiza ambas dimensiones en un único comando.
- Paleta semántica mediante `ThemeExtension`, acento inyectable y componentes
  compartidos de controles, iconos y acciones. Las transiciones siguen tiempos
  centralizados y respetan movimiento reducido.
- La revisión visual corrigió el centrado vertical de secciones cortas y el
  estiramiento de iconos dentro de controles con restricciones ajustadas.
  Comportamiento y límites documentados en `docs/ux/editor-panels.md`.

### Evidencia/hallazgos

- `flutter analyze` limpio y 112 pruebas automatizadas. La cobertura incluye
  alineación de objetos rotados, undo, opacidad, radios independientes, campos
  estables, acciones sobre la capa objetivo, drag y expansión interrumpida.
- Pruebas de widget en anchos de 320, 393 y 720 px con escala de texto 1,5
  sin desbordamientos. Compilaciones release de Windows y Android completadas.
- Ejecutable de Windows abierto y respondiendo; capturas de las secciones del
  inspector revisadas. No se ha validado este incremento en hardware Android
  ni medido frame pacing: los tests y builds no prueban rendimiento real.

### Decisiones o ADR

La modularización vive en presentación; la opacidad utiliza el alfa existente
del relleno y las acciones reutilizan el historial del editor. La personalización
se puede inyectar, pero aún no se añade una pantalla ni persistencia de ajustes.

### Riesgos y siguiente paso

Quedan controles avanzados del Lab, visibilidad/bloqueo y selección múltiple,
además del home y la gestión real de proyectos. Validar interacción y rendimiento
en PC/móvil reales antes de dar por terminado el traspaso.

## 2026-10-01 — Fidelidad del árbol de capas y estados persistentes

### Contexto

La primera adaptación de capas/inspector se parecía al Lab, pero no conservaba
todos sus detalles. Tras la revisión del usuario, este sexto incremento toma
las filas del Lab como referencia concreta, no como inspiración para otro árbol.

### Cambios

- Medidas de filas, sangría, radio, pesos tipográficos, selección sólida y
  controles de bloqueo/visibilidad del Lab. Se copia el mismo asset Inter y su
  licencia OFL; la tipografía del documento no cambia. Los grupos empiezan
  abiertos y pueden contraerse individualmente o desde la cabecera.
- Flags inmutables `visible`/`locked` para rectángulos, textos y grupos, con
  comandos reversibles. Las restricciones efectivas se heredan sin sobrescribir
  flags individuales. La ocultación afecta pintura, selección por coordenadas,
  snapping y PNG/SVG; el bloqueo protege edición, borrado y reordenación.
- Formato interno v3 con validación de booleanos y lectura de v1/v2 mediante
  defaults. Los ejecutables antiguos rechazan v3 explícitamente. Se documenta
  esta compatibilidad; no se declara un formato público estable.
- Menú contextual compartido con acciones de estado y eliminación protegida;
  inspector con explicación cuando la selección está oculta/bloqueada. La
  apertura de un documento prepara su árbol expandido y los cambios posteriores
  no reabren los grupos que el usuario ha contraído.

### Evidencia/hallazgos

- `flutter analyze` limpio y 136 pruebas, incluyendo migración, round-trip,
  herencia, undo/redo, bloqueo durante gestos, snapping sin nodos ocultos,
  píxeles PNG, omisión SVG y árboles de 12 niveles en ancho móvil con texto 1,5.
- Una prueba golden conserva la apariencia del árbol a 288 px usando Inter y
  Material Icons reales. Su imagen de referencia se inspeccionó; complementa,
  no sustituye, la comparación con el Lab y las pruebas funcionales.
- Releases Windows/Android compiladas. Capturas del ejecutable de Windows
  revisadas y proceso respondiendo. No se ha instalado este incremento en
  Android físico ni medido frame pacing o consumo de batería.

### Decisiones o ADR

Se mantienen los límites modelo/comandos/presentación. No se añaden datos de
demostración al proyecto abierto ni controles ficticios. Los SVG Lucide siguen
en los docks e inspector; las filas conservan los iconos Material del Lab.

### Riesgos y siguiente paso

La selección múltiple y otras zonas del inspector/home todavía no reproducen
todo el Lab. Seguir trasladando sus componentes concretos, validar objetivos
táctiles y revisar rendimiento con escenas reales antes de cerrar el traspaso.

## 2026-10-01 — Inspector del Lab, sesiones reales y cámara estable

### Contexto

La adaptación anterior reinterpretaba el diseño aprobado: añadía «Movimiento
preciso», cambiaba el orden del inspector y conservaba una barra de documento
distinta de las pestañas del Lab. Además, ajustar el viewport al espacio entre
paneles repetía el encaje y desplazaba el lienzo al mostrar/ocultar herramientas.
El séptimo incremento corrige esas diferencias concretas, no sólo las etiquetas.

### Cambios

- Posición y Tamaño recuperan orden, medidas e iconos del Lab; Estilo vuelve a
  sus filas compactas. Pad/Flechas y los cuatro modos del componente móvil se
  conectan a operaciones reales; un gesto del Pad o de opacidad confirma un
  único comando reversible. La captura infinita nativa sigue pendiente.
- Los paneles pasan a superponerse a un viewport de origen estable. Una cámara
  por sesión conserva zoom/pan incluso durante animaciones, redimensión de
  capas y cambios de breakpoint. Sólo el encaje explícito repite el fit.
  Zoom superior, Ctrl+rueda, pan con rueda/Espacio/botón central y pellizco no
  forman parte del documento ni de su historial.
- Pestañas de 136 × 34 px, punto/X en el slot de cierre, animaciones locales,
  menú contextual y flechas cuando desbordan. Se crean/duplican sesiones reales
  con selección e historial propios; cerrar una pestaña conserva su proyecto
  en Inicio durante la sesión, incluido el trabajo sin guardar.
- El selector inferior recuerda la forma elegida. Elipse, triángulo y estrella
  son primitivas del modelo Dart puro con hit-testing y PNG/SVG, no iconos que
  siguen creando rectángulos. JSON v4 mantiene lectura de v1/v2/v3.
- Los proyectos nuevos guardan en archivos independientes. Inicio muestra
  miniaturas de sesiones reales y un formulario dentro del menú compartido;
  no se declara trasladado el explorador completo del Lab ni se inserta su
  catálogo ficticio. El cierre de la app comprueba todas las sesiones sucias.
- Catálogo y guardado se serializan por directorio: una prueba detectó la
  lectura de un temporal durante su reemplazo en Windows. La cola compartida
  impide esa carrera sin hacer I/O durante gestos o animaciones.

### Evidencia/hallazgos

- `flutter analyze` limpio; `flutter test --reporter expanded`: 155 pruebas.
  Incluyen disposición y medidas del Lab, transacciones del Pad, selector de
  formas, pestañas con overflow y cambio de anchura, cámaras por documento,
  invariancia del lienzo durante paneles y guardado/reapertura de proyectos.
- Compilaciones release de Windows y Android ARM64 completadas. La versión
  Windows se abrió para comparar el inspector con el Lab. El fondo blanco
  permanece porque es un dato del proyecto, no un color de interfaz.
- La validación automatizada no demuestra frame pacing ni interacción en
  Android físico; esos ensayos siguen pendientes.

### Decisiones o ADR

La cámara y las sesiones son estado de presentación/aplicación, separados del
formato y comandos. Se conserva el Lab como fuente visual, con adaptadores a
estado real. El traspaso y sus límites se mantienen en
[UI Lab](../ux/ui-lab-handoff.md) y [paneles](../ux/editor-panels.md).

### Riesgos y siguiente paso

Faltan el home completo, selección múltiple/distribución, selector avanzado de
color, bordes/sombras/gradientes, medios y edición de paths. No se promete una
migración visual terminada. Validar táctil, accesibilidad y coste de animaciones
con documentos representativos en PC y Android antes de cerrar el traspaso.

## 2026-10-02 — Octavo traslado: Home fiel al Lab y catálogo separado

### Contexto

Se limita el incremento al Home por petición del usuario. El selector de color
avanzado queda fuera: no se retoca el inspector ni se declara terminado.
El explorador básico no conservaba todavía la presentación aprobada del Lab.

### Cambios

- Se trasladan disposición, medidas, iconos Lucide, recientes, breadcrumb,
  buscador, grid/list de carpetas/proyectos, filtro, orden y desplegable de
  creación del `home_page.dart` del Lab, sin insertar su catálogo de ejemplos.
- Los formularios cambian el desplegable, no abren diálogos adicionales.
  Creación, presets e importación JSON producen sesiones/documentos reales.
- Renombrado inline con selección nativa del nombre, mover, duplicar contenido
  y papelera recuperable desde el árbol y explorador. Crear carpeta sólo se fija
  abajo si desbordaría y desplaza el nuevo nombre a una posición visible.
- Previews del artboard real; recientes conservan máscara alfa y recorte final
  para evitar el borde residual sin depender del color del tema.
- Separación en componentes de presentación, controlador de aplicación,
  catálogo inmutable Dart puro y adaptador local. Organización en
  `workspace.catalog.json`, versión 1, sin cambiar el JSON de documento v4.
- Guardado agrupado y recuperable, cola compartida, protección contra ciclos y
  contra sobrescribir metadatos ilegibles; flush al cerrar/pasar a segundo plano.
  Los frames de gesto y las notificaciones sin revisión nueva no recorren ni
  copian el catálogo. La navegación se conserva al volver desde una pestaña.
- Plantillas/componentes conservan accesos con biblioteca vacía y límites
  explícitos, sin simular importación o creación de tipos aún no soportados.

### Evidencia/hallazgos

- Windows desde WSL, Flutter 3.47.4: `flutter analyze` sin incidencias y
  `flutter test --reporter expanded`, **178 pruebas aprobadas**.
- Nuevas pruebas de codec/jerarquía, organización, duplicación real, papelera,
  importación, recuperación `.tmp`, persistencia tras reinicio y protección de
  un catálogo corrupto. Widgets verifican medidas desktop/móvil, grid/list,
  filtro de tres filas, expansión, renombrado seleccionado, acciones contextuales,
  cajón al cambiar breakpoint y conservación de vista al regresar al Home.
- `flutter build windows --release` correcto; ejecutable actualizado.
- `flutter build apk --release --target-platform android-arm64` correcto;
  APK de 18,5 MB. No se instala en dispositivo en este incremento.
- Se abre la release Windows y se inspeccionan capturas del Home en ancho y
  estrecho, DPR 1,25. Se restaura la ventana ancha; aplicación responde.
  Estas capturas y builds no son un benchmark ni una validación táctil Android.

### Decisiones o ADR

Se mantienen los límites existentes del documento independiente de Flutter.
El catálogo de organización es un sidecar privado, no una versión pública del
formato ni un sistema de checkpoints/plugins. Fuente de verdad de componentes,
contratos y extensiones: [Home](../ux/home-explorer.md),
[traspaso](../ux/ui-lab-handoff.md) y
[personalización](../architecture/ui-customization-extensions.md).

### Riesgos y siguiente paso

El catálogo no guarda el contenido de un proyecto sin guardar: sólo los archivos
de documento guardados sobreviven al cierre. Importación actual mediante JSON
pegado, no selector nativo. Faltan modelos de plantillas/componentes, preferencias
durables, accesibilidad ampliada y medición de grandes catálogos/hardware.
Checkpoints y plugins siguen siendo futuros, y el panel de color permanece
pendiente tal como solicitó el usuario.

## 2026-10-04 — Noveno traslado: selector de color sólido para objetos

### Contexto

El usuario da por bastante terminado el Home y prioriza una base sólida de
objetos. Solicita conectar el selector de colores y abordar gradientes después;
esta petición actualiza la prioridad de la entrega de migración.

### Cambios

- Selector sólido del Lab conectado al relleno de rectángulos, primitivas y texto:
  saturación/brillo, tono, alfa y formatos HEX/RGB/HSL. Se conserva su cabecera y
  fila de tipos; gradientes/textura permanecen desactivados hasta su integración.
- Componente visual reutilizable, conversiones de presentación y adaptador de
  selección separados. Los callbacks podrán editar stops en el siguiente bloque.
- Transacción de color con preview sin revisión, confirmación en un único comando
  y cancelación al snapshot exacto. Guardado/exportación no consumen previews.
  Se respeta la restricción de capas y se invalida una selección cambiada.
- HEX/RGB/HSL conservan alfa; ARGB explícito lo reemplaza. Se rechazan entradas
  inválidas y se confirma lo pendiente al aplicar, cambiar formato o usar barras.
- Foco y flechas de teclado, semántica de valores, zona táctil de 44 px, adaptación
  a alturas pequeñas/teclado y reducción de movimiento mediante tokens del editor.
- Roadmap y traspaso actualizados. Contrato: [selector sólido](../ux/color-picker.md).

### Evidencia/hallazgos

- Flutter Windows 3.47.4/Dart 3.13.3: `flutter analyze --no-pub` limpio y
  `flutter test --no-pub --reporter expanded`, **196 pruebas aprobadas**.
  Las 18 nuevas cubren formatos, alfa, objetos, historial/redo, cancelación,
  persistencia, SVG, campos pendientes, teclado, selección y responsive.
- Render del selector con Inter/Material Icons reales revisado en escritorio y
  móvil; capturas locales en `apps/vectory/build/color-picker-desktop.png` y
  `color-picker-mobile.png`. La captura auxiliar vive en `build/`, no en la suite.
- Builds release Windows y Android ARM64 correctos (APK 18,5 MB). La compilación
  se realiza en una copia local aislada porque la release anterior está abierta.
  Se conserva el runner custom y el toolchain fijado, sin cambiar dependencias.
  MSBuild emite su aviso de directorio temporal; Android muestra avisos del
  toolchain/SDK. Ninguno impide las compilaciones.
- La nueva distribución Windows conserva EXE, DLLs y `data` juntos en
  `apps/vectory/build/color-picker/windows/Release/`; APK en
  `apps/vectory/build/color-picker/android/app-release.apk`.
  La ventana anterior sigue ejecutando la versión anterior y debe guardarse y
  cerrarse antes de abrir la nueva, para conservar sesiones/datos del usuario.

### Decisiones o ADR

Se mantienen documento JSON v4, color ARGB entero y comandos independientes de
Flutter. No se altera renderizado, exportación ni persistencia. La transacción
de propiedades distingue color y opacidad y reutiliza su mecanismo de historial.
No requiere un nuevo ADR porque no cambia contratos arquitectónicos o de formato.

### Riesgos y siguiente paso

Gradientes es el siguiente incremento solicitado: modelo, comandos, renderizado,
selector de stops y exportación coherentes. Paletas guardadas, bordes, sombras y
textura quedan pendientes. Las pruebas/builds y capturas no verifican FPS,
lector de pantalla ni gestos en Android físico; esa validación continúa pendiente.

## 2026-10-05 — Selector de color como panel flotante junto al inspector

### Contexto

Tras revisar el selector sólido, el usuario pide abrirlo en un panel compacto
a la izquierda del inspector derecho. Gradientes sigue siendo el siguiente
incremento, después de cerrar este ajuste de presentación.

### Cambios

- Superficie de 300 × 420 px en el Stack del editor, a 8 px del inspector y
  alineada con Relleno. El lienzo conserva cámara, rueda y entrada exterior.
- Clic fuera, X o la misma muestra aplican el color; el clic exterior ejecuta
  además su acción. Escape/volver cancela, conservando el snapshot exacto.
  La entrada pendiente se confirma antes de aplicar.
- Sesión de edición propiedad de `EditorScreen`, vinculada al objeto/controlador.
  La selección externa invalida la edición; guardar, exportar, cerrar o deshacer
  terminan la transacción antes de continuar.
- Panel limitado a la ventana, desplazable en alturas pequeñas y situado sobre
  el inspector inferior en estrecho. Cambiar de breakpoint conserva la cámara.
- Campos, acciones de capa y menú de documento admiten el clic que confirma
  el color; los gestos de geometría/opacidad mantienen sus restricciones.

### Evidencia/hallazgos

- Flutter Windows 3.47.4/Dart 3.13.3: análisis limpio y **200 pruebas aprobadas**.
  Las cuatro pruebas añadidas cubren anclaje, cámara, rueda, selección exterior,
  resize, atajos y bloqueo de capa con un único clic. Se actualiza la cobertura
  anterior de aplicación/cancelación, campos pendientes, móvil y teclado.
- Se reprodujo que el primer clic en Bloquear sólo cerraba el selector porque
  el control seguía desactivado durante la edición de color. El control ahora
  admite ese clic y color/bloqueo conservan sus dos pasos independientes de undo.
- Capturas de toda la aplicación con Inter/Material Icons revisadas en
  `apps/vectory/build/color-panel-floating-desktop.png` y
  `color-panel-floating-mobile.png`; auxiliar fuera de la suite, en `build/`.
- Windows release y Android ARM64 correctos (APK 18,5 MB), usando copia aislada
  y el mismo toolchain/dependencias. MSBuild avisa del directorio temporal y
  Gradle del acceso nativo de Java; las compilaciones terminan correctamente.
- Distribución nueva, con EXE, DLLs y `data` juntos, en
  `apps/vectory/build/color-panel-floating/windows/Release/`; APK en
  `apps/vectory/build/color-panel-floating/android/app-release.apk`.
  Se conserva la distribución anterior del selector.

### Decisiones o ADR

El ajuste se limita a presentación y finalización de la transacción existente;
mantiene modelo, comandos, JSON v4, persistencia y exportación. No requiere ADR.
La especificación actual está en [selector de color](../ux/color-picker.md).

### Riesgos y siguiente paso

Gradientes continúa pendiente. Capturas, pruebas y compilaciones no sustituyen
la validación de FPS, lector de pantalla ni gestos táctiles en Android físico.

## 2026-10-05 — Gradientes del panel flotante conectados al documento

### Contexto

El usuario pide continuar el panel flotante y hacer los distintos tipos de
gradiente del Lab. Se conservan la posición junto al inspector, la entrada al
lienzo y la transacción cancelable del selector sólido.

### Cambios

- Tipos lineal, circular y angular operativos en rectángulos, primitivas y texto.
  Paradas con color/alfa individual, posición numérica, arrastre, añadir y eliminar;
  máximo 32, mínimo dos. La selección de parada admite teclado y semántica.
- Ángulo lineal/angular; centro circular/angular y radio circular. Las paradas se
  conservan al cambiar tipo y se recuperan al reabrir. El inspector muestra el
  gradiente en su muestra. El panel crece hasta 560 px y puede desplazarse.
- Preview sin revisión, aplicar como un único comando, cancelar restaura snapshot;
  volver a sólido elimina el gradiente sólo al confirmar. Guardado JSON v5 con
  lectura de v1–v4, validación de geometría/paradas e igualdad inmutable.
- Canvas/PNG usan los mismos shaders. Opacidad del objeto multiplica el alfa de
  las paradas; convertir un sólido conserva su transparencia sin duplicarla.
  El angular gira alrededor de su propio centro, incluso cuando está desplazado.
- SVG lineal/circular usa definiciones nativas y stop-opacity. Angular devuelve
  un error que recomienda PNG para preservar la apariencia.

### Evidencia/hallazgos

- Flutter Windows 3.47.4 / Dart 3.13.3: análisis limpio, **215 pruebas aprobadas**.
  Pruebas nuevas de historial/cancelación, migración, geometría retenida,
  persistencia, alpha/SVG, paradas y entrada pendiente en ancho/estrecho.
  PNG verificado por píxeles para los tres tipos y alfa combinado; el gradiente
  de texto conserva su apariencia al mover los glifos.
- Se corrigieron dos problemas encontrados por las pruebas: semántica de
  incremento sin increasedValue y etiquetas de centro que desbordaban los campos.
  El foco del panel se conserva tras cambiar tipo para que Escape siga cancelando.
- Capturas con fuentes reales revisadas en `apps/vectory/build/gradient-panel-desktop.png`
  y `gradient-panel-mobile.png`; auxiliar visual fuera de la suite, en build/.
- Windows release correcta, con EXE, DLLs y data juntos en
  `apps/vectory/build/gradients/windows/Release/`. Compilación desde copia aislada;
  se comprobó igualdad byte a byte de todo lib con el workspace. MSBuild avisa
  del directorio temporal; no afecta al resultado de la compilación.
- Android ARM64 release correcta (18,5 MB), disponible en
  `apps/vectory/build/gradients/android/app-release.apk`. Gradle avisa del acceso
  nativo de Java y versión XML del SDK; termina correctamente.

### Decisiones o ADR

[ADR 0007](../adr/0007-gradient-fills.md) fija modelo, opacidad, JSON v5 y límites
SVG. Especificación en [selector](../ux/color-picker.md). No se modifica el Lab
ni se publica o integra la rama de migración.

### Riesgos y siguiente paso

SVG angular, paletas y textura siguen pendientes. Pruebas, capturas y builds no
sustituyen FPS, gestos táctiles o lector de pantalla en hardware Android/Windows.

## 2026-10-05 — Biblioteca compartida de colores y gradientes

### Contexto

Tras probar y aprobar los gradientes, el usuario autoriza continuar con la
biblioteca del panel flotante siguiendo la presentación del UI Lab.

### Cambios

- Biblioteca local compartida entre proyectos, sin muestras de demostración.
  Guarda el relleno completo: color, opacidad, tipo de gradiente, paradas y geometría.
  Aplicar una muestra mantiene la preview cancelable y un único comando al confirmar.
- Carpetas: crear, renombrar, duplicar, eliminar y ordenar; muestras: arrastrar,
  mover entre carpetas y eliminar. Historial propio de 20 cambios, independiente
  del documento; seis rellenos recientes reales.
- Persistencia independiente en biblioteca JSON v1, manteniendo documento JSON v5.
  Escritura temporal y respaldo, recuperación por revisión, reintento de guardado
  y conservación de archivos corruptos. Un fallo de guardado pendiente impide cerrar
  la ventana hasta resolverlo.
- Panel desplazable de 520 px para sólidos y 660 px para gradientes, limitado al
  espacio disponible. Campos pendientes se confirman antes de guardar una muestra.

### Evidencia/hallazgos

- Flutter Windows 3.47.4 / Dart 3.13.3: análisis limpio y **224 pruebas aprobadas**.
  Cobertura de codec, persistencia y recuperación, fallos/reintento, historial
  independiente, rellenos completos, carpetas y arrastre real entre carpetas.
- Pruebas del panel a 1200×900 y 390×844. Capturas con fuentes reales revisadas en
  `apps/vectory/build/fill-library-desktop.png` y `fill-library-mobile.png`;
  auxiliar visual adicional aprobado fuera de la suite.
- Windows release y Android ARM64 release correctos en
  `apps/vectory/build/fill-library/windows/Release/` y
  `apps/vectory/build/fill-library/android/app-release.apk` (18,7 MB).
  Todo lib de la copia aislada de compilación coincide byte a byte con el workspace.
  Logs de compilación y hashes junto a los artefactos.

### Decisiones o ADR

[ADR 0008](../adr/0008-fill-library.md) y
[especificación de biblioteca](../ux/fill-library.md) documentan snapshots
independientes, límites, almacenamiento y recuperación. No se modifica el Lab.

### Riesgos y siguiente paso

Biblioteca local a esta instalación; sincronización, importación y exportación
quedan pendientes. SVG angular y texturas siguen pendientes. La validación
realizada no sustituye gestos, rendimiento o accesibilidad en hardware físico.

## 2026-10-05 — Correcciones del lienzo y controles de gradiente

### Contexto

El usuario solicita recortar el lienzo bajo las pestañas y barra superior,
eliminar la segunda línea del borde de capas, facilitar ángulo/radio/centro
y retirar los iconos del menú HEX/RGB/HSL.

### Cambios

- ClipRect del viewport en escritorio y móvil: la pintura del documento,
  selección y sombra no invade la cabecera ni el dock al hacer pan/zoom.
- Tirador de capas conserva arrastre, doble clic, teclado y 8 px de interacción;
  se elimina su línea decorativa independiente del borde del panel.
- Dial radial para ángulo lineal/angular, con campo numérico en grados.
  Centro X/Y y radio usan barras, rueda y entrada numérica. Se mantienen
  límites, posición de paradas, preview y la transacción cancelable.
- Menú HEX/RGB/HSL sin iconos de formato; conserva texto y selección actual.

### Evidencia/hallazgos

- Análisis limpio y **224 pruebas aprobadas**. La interacción de gradientes
  verifica dial, ángulo numérico, barras y rueda a 1200×900 y 390×844,
  conservando revisión, aplicación, cancelación y undo/redo.
- Capturas con fuentes reales revisadas a 1400×900 y 390×844 en
  `apps/vectory/build/panel-corrections-desktop.png` y `panel-corrections-mobile.png`.
  Se ajustó el reparto de anchura entre barras y campos para evitar desbordamiento.
- Windows release y Android ARM64 release correctos (18,7 MB). Builds, hashes
  y logs de esta revisión en `apps/vectory/build/panel-corrections/`;
  lib de la copia aislada coincide byte a byte con el workspace. Rama
  `feature/object-color-picker`, base `a141ac9`, con cambios locales sin commit.

### Decisiones o ADR

Cambios de presentación documentados en [selector](../ux/color-picker.md) y
[paneles](../ux/editor-panels.md); sin cambios de formato ni arquitectura.

### Riesgos y siguiente paso

La comprobación mediante pruebas y capturas no sustituye la validación física
con ratón, pantalla táctil o lector de pantalla. El alcance se limita a estas
correcciones solicitadas.

## 2026-10-05 — Ángulo a la derecha y presets de dirección

### Contexto

El usuario pide equilibrar los controles de gradiente: dial a la derecha,
alineado con Añadir/Eliminar, y presets debajo del valor numérico.

### Cambios

- Lineal/angular: campo numérico y cuatro botones de dirección a la izquierda;
  dial a la derecha de 80 px en escritorio y 88 px en móvil, alineado con
  el grupo Añadir/Eliminar. Presets horizontal 0°, vertical 90°,
  diagonal 1 a 45° y diagonal 2 a 135°, con estado seleccionado y tooltip.
- Circular/angular: valores de centro y radio a la izquierda, barras compactas
  a la derecha. Conservan rueda, edición numérica, límites y cancelación.
- Separación de 8 px entre filas y 6 px entre presets. En centro/radio,
  12 px entre valor, etiqueta y porcentaje, según la aclaración del usuario.
- Presets confirman el texto pendiente antes de cambiar la preview; todo el
  ajuste de relleno continúa agrupado en un único comando al aplicar.

### Evidencia/hallazgos

- Flutter Windows 3.47.4 / Dart 3.13.3: análisis limpio y **224 pruebas aprobadas**.
  Pruebas existentes ampliadas para los cuatro presets con número pendiente,
  además de dial/barras/rueda, recuperación del relleno, cancelar y undo/redo
  en 1200×900 y 390×844.
- Capturas de los tres tipos con fuentes reales a 1400×900 y 390×844 en
  `apps/vectory/build/gradient-controls-{desktop,mobile}-{linear,radial,angular}.png`.
- Windows release y Android ARM64 release correctos (18,7 MB), incluyendo la
  separación final del porcentaje. Compilación aislada con lib idéntico byte
  a byte al workspace; artefactos, logs y hashes en
  `apps/vectory/build/gradient-controls/`. Rama
  `feature/object-color-picker`, base `a141ac9`, cambios locales sin commit.

### Decisiones o ADR

Presentación documentada en [selector](../ux/color-picker.md). Sin cambios
al documento, al almacenamiento ni al Lab.

### Riesgos y siguiente paso

La validación visual y de interacción no sustituye las pruebas de uso con
hardware físico. Este ajuste se limita al panel de gradientes solicitado.

## 2026-10-05 — Base común de menús y herramientas

### Contexto

El usuario pide estandarizar el diseño para evitar calcular espaciados y tamaños
al incorporar cada herramienta. Se consolidan los componentes existentes del
editor y los ajustes recién aprobados de gradientes.

### Cambios

- `EditorControlStyle` y `EditorMenuStyle` centralizan gaps, etiquetas/unidades,
  campos, radios, botones por breakpoint y medidas de menús.
- `EditorControlRow`, `EditorPresetRow`, `EditorPresetButton` y
  `EditorControlSlider` resuelven composición, ancho de grupos, estilo, rueda
  y tamaños táctiles. Gradientes los consume sin medidas locales repetidas.
- `EditorMenuItem` da altura y padding comunes a las acciones de menú del
  editor, Home, capas, pestañas, biblioteca, selector y herramientas.
  Las entradas de formulario conservan su altura necesaria.
- Campos omiten etiquetas vacías y conservan 12 px antes de etiquetas/unidades.
  Menús ajustan su altura disponible al espacio real hasta el borde inferior,
  también cuando una etiqueta larga o ampliada supera la altura nominal.
- [Guía de controles](../ux/editor-controls.md) establece los patrones de uso
  para los siguientes incrementos, manteniendo dominio e historial independientes.

### Evidencia/hallazgos

- Flutter Windows 3.47.4 / Dart 3.13.3: análisis limpio, **225 pruebas aprobadas**.
  Se conserva la suite del editor/Home y se añade interacción de menú a 320×260
  con texto al 160%: scroll de etiquetas largas, selección real y cierre exterior.
- Capturas con fuentes reales de los tres gradientes y menú HEX/RGB/HSL a
  1400×900 y 390×844 en `apps/vectory/build/shared-controls-*.png`.
- Windows release y Android ARM64 release correctos (18,7 MB). Fuente de lib
  de la compilación aislada idéntica byte a byte al workspace. Artefactos, logs
  y hashes en `apps/vectory/build/shared-controls/`. Rama
  `feature/object-color-picker`, base `a141ac9`, cambios locales sin commit.

### Decisiones o ADR

Consolidación de presentación documentada en la guía UX; mantiene el tema
semántico y los límites de Flutter del ADR 0006. Sin cambios de formato,
persistencia, modelo ni Lab.

### Riesgos y siguiente paso

Los formularios y controles especializados del canvas conservan su disposición
funcional; sus nuevas herramientas deben consumir la base compartida. Pruebas
visuales y de interacción y builds no sustituyen hardware físico ni mediciones de FPS.

## 2026-10-05 — Bordes desde el panel flotante

### Contexto

El usuario aporta una referencia de Border con color, grosor uniforme o por
lado y estilo. Se conecta al inspector de Estilo reutilizando la base común
de controles y manteniendo rellenos, cámara e historial existentes.

### Cambios

- Panel flotante adaptable: muestra/HEX, selector de color existente, grosor
  con modos a la derecha, cuatro campos con etiquetas debajo, menú de estilo
  sólido/discontinuo/punteado y presets Interior/Centro/Exterior.
- Preview sin revisión, cancelación exacta y una sola acción al confirmar.
  Escape/volver atrás cierra primero el selector de color; el clic exterior
  confirma y permite su acción. Quitar durante la edición confirma la ausencia
  en la misma transacción; crear y quitar sin aplicar conserva el historial.
- `NodeBorder` inmutable en rectángulos, primitivas y texto. Texto bordea su
  cuadro; elipse/triángulo/estrella usan grosor uniforme. Conserva transformaciones,
  visibilidad/bloqueo, opacidad, radios y rellenos. JSON v6 lee documentos v1–v5.
- Geometría vectorial común para Canvas/PNG y SVG: anillos redondeados, clips
  por lado/alineación, subtrazos y círculos explícitos. Sin `saveLayer` ni bitmap
  de sustitución. La densidad máxima de 4096 repeticiones se aplica a ambos.
- Pintura derivada retenida por nodo inmutable con límites de 256 entradas y
  32768 partes. Campos de los paneles usan su propio `FocusScope` para conservar
  Escape tras terminar de escribir. Botones compartidos respetan 40/44 px.

### Evidencia/hallazgos

- Flutter Windows 3.47.4 / Dart 3.13.3: análisis limpio, **262 pruebas aprobadas**
  (37 nuevas sobre la suite anterior). Cubren contratos/codec, transacciones,
  reapertura, PNG/SVG con tres estilos y alineaciones, lados a cero, radios,
  rotación, opacidad, caché y los flujos de escritorio/móvil con teclado.
- PNG y un decodificador SVG independiente verifican posición y cobertura;
  círculos comparten centros. El antialiasing a 1x puede variar entre motores,
  por lo que la comparación geométrica de patrones uniformes se comprueba a 4x.
  La ruta retenida y la referencia sin caché producen píxeles idénticos.
- Dos pruebas auxiliares de revisión aprobadas; capturas con Inter de uniforme,
  lados, menú, discontinuo y color a 1400×900 y 390×844. Inspección visual de
  escritorio y móvil sin etiquetas pegadas ni desbordamiento del panel.
- Medición de registro CPU en `flutter_test` debug Windows: 200 rectángulos,
  15 pasadas de calentamiento y 80 medidas por estilo. Antes/después de retener
  geometría, p50/p95 en ms:

  | Estilo | Antes p50/p95 | Retenido p50/p95 |
  | --- | --- | --- |
  | Sólido | 0,947 / 1,422 | 0,109 / 0,246 |
  | Discontinuo | 8,372 / 9,522 | 1,436 / 1,719 |
  | Punteado | 7,229 / 7,803 | 2,798 / 3,147 |

- Windows x64 release y Android ARM64 release correctos (APK 18,8 MB). Las 61
  fuentes Dart, 73 assets, pubspec y lockfile coinciden byte a byte con la fuente
  aislada de compilación. Verificado antes y después; `data/app.so` difiere del
  release anterior. Los artefactos anteriores se conservan.
- Artefactos completos, capturas, logs, hashes y `provenance.json` en
  `apps/vectory/build/borders/`. Verificación 2026-10-05 20:30 UTC; rama
  `feature/object-color-picker`, base `a141ac9`, cambios locales sin commit.

### Decisiones o ADR

[ADR 0009](../adr/0009-node-borders.md) fija formato, alineación, lados,
geometría y límites. [Bordes](../ux/borders.md) y
[controles](../ux/editor-controls.md) documentan la interacción compartida.
El modelo lógico sigue independiente de Flutter y el Lab permanece separado.

### Riesgos y siguiente paso

La medición describe registro CPU de esa escena en tests debug; no demuestra
presupuesto GPU, FPS ni comportamiento en Android físico. Capturas, simulación
de IME y builds no sustituyen lectores de pantalla o campañas en hardware.
Sombras, textura y validación física siguen pendientes.

## Formato para nuevas entradas

```markdown
## AAAA-MM-DD — Título
### Contexto
### Cambios
### Evidencia/hallazgos
### Decisiones o ADR
### Riesgos y siguiente paso
```


## 2026-10-05 — Bordes apilados, letras y selector compartido

El usuario pide contornos de letras o cuadro, varios bordes con exterior
acumulado, color/gradientes/biblioteca comunes, edición automática y patrones
sin cortar el cierre. Se implementa el [ADR 0010](../adr/0010-stacked-borders-and-text-outlines.md).

- Lista inmutable de hasta 32 bordes y JSON v7, con migración v6 a Cuadro.
  Añadir/editar/eliminar conserva orden, los demás bordes y undo/cancelación.
- Texto nuevo comienza en Letras; Cuadro mantiene ancho por lado. El relleno y
  contorno usan la misma instancia licenciada Inter 700. SVG de Letras conserva
  curvas y huecos mediante paths, sin sustituir el texto editable del modelo.
- Selector completo compartido: sólido/lineal/radial/angular y biblioteca,
  con muestra de transparencia/gradiente. No hay Aplicar en Bordes.
- Posición con iconos; Interior conserva figura original y Exterior/Centro usan
  exterior acumulado. Patrones con densidad, extremos y tramo/espacio.
  Repeticiones enteras y fragmentos comunes a Canvas/PNG/SVG.
- Las capturas detectaron etiquetas partidas: la columna común pasa a 80 px,
  con 12 px de separación; se vuelve a verificar escritorio/móvil.

### Evidencia

Rama feature/object-color-picker, HEAD a141ac9781886b6438464f203b26f36dedcd72b7
del 2026-10-03; cambios locales sin commit. Flutter 3.47.4 / Dart 3.13.3.
Análisis sin incidencias y 287 pruebas. Las pruebas nuevas cubren migración,
historial, glifos/huecos, límites, apilado, estilos y PNG/SVG, además del flujo
completo de biblioteca/gradientes y múltiples bordes en 1200×900 y 390×844.

Diez capturas con fuentes reales, escritorio 1400×900/móvil 390×844, y dos
pruebas auxiliares de revisión/CPU, sin excepciones. Windows x64 release y APK
Android ARM64 compilados desde árbol aislado; 64 Dart, assets, pubspec/lock
verificados byte a byte después de compilar. Fuente estática 343628 bytes,
regeneración idéntica con fontTools 4.66.1. Artefactos, logs, capturas, hashes y
procedencia: apps/vectory/build/border-stack/. Se conserva build/borders/ anterior.
El hash de data/app.so y APK cambia; el EXE host no identifica por sí solo el Dart.

### CPU y caché

Windows, flutter_test debug, sólo grabación CPU de Picture, 5 pasadas de
calentamiento y 20 medidas. No mide GPU ni acredita 60/120 FPS.
Valores p50 / p95 en milisegundos:

| Escena (nodos) | Retenida | Referencia sin caché |
|---|---|---|
| rectangles-solid (200) | 0.522 / 0.781 | 2.002 / 4.574 |
| rectangles-dashed (200) | 2.432 / 3.102 | 11.968 / 12.754 |
| rectangles-dotted (200) | 4.246 / 4.686 | 7.651 / 8.555 |
| text-two-borders (12) | 0.417 / 0.733 | 549.344 / 619.215 |

La escena de 12 textos y dos bordes expulsaba paths con 32768 partes: p50
558,411 ms frente a 417 microsegundos después del ajuste a 131072 partes,
reteniendo sus 12 nodos/78720 partes. El límite sigue acotado a 256 nodos;
una prueba fuerza expulsión por número y complejidad y compara píxeles exactos
contra la referencia. Se conserva cpu-before-cache-budget.json. La compilación
fría de esa escena final sigue costando 670,432 ms en debug: queda perfilado de
edición/carga en release y hardware, sin presentar la caché como prueba de FPS.

### Límites y siguiente paso

No había dispositivos en adb devices: gestos, accesibilidad y rendimiento físico
Android/Windows siguen pendientes. Texto mantiene una línea y la fuente Inter;
no es un motor completo RTL/fallback/emoji. SVG angular exige PNG.
Sombras y textura permanecen pendientes después de esta base de bordes.


## 2026-10-08 — Effects Lab independiente y primer módulo de sombras

El usuario pide pulir efectos complejos fuera de la aplicación principal y
reducir las compilaciones repetidas. Se crea labs/vectory_effects_lab con runners
Windows/Android propios y dependencia local a Vectory; consume una superficie
explícita compartida, sin duplicar controles ni copiar el UI Lab.
[ADR 0011](../adr/0011-effects-lab.md), [guía](../../labs/vectory_effects_lab/README.md).

### Implementación

Se añaden cuatro fuentes compartidas: modelo OuterShadow Dart puro, máscara
preparada, panel con callbacks y barrel de acceso. No se cambia el entrypoint,
inspector, historial ni formato v7 de producción para activar este efecto.
El Lab conserva sesión experimental propia con una acción por edición,
cancelación, undo/redo y ajustes versionados del portapapeles.

Texto/rectángulo/círculo/estrella, combinaciones con bordes y 64 objetos; fondos
claros/oscuros/transparentes, zoom, vista móvil, PNG, comparación sin efectos,
animación opcional y frame timings. Sombras exteriores múltiples con selector
completo/biblioteca, X/Y, desenfoque, spread positivo/negativo y Letras/Cuadro.
Las capturas llevaron a anclar el inspector arriba, desplazar la barra estrecha
horizontalmente y dedicar la hoja móvil al efecto activo. Se corrige la escala
Z de la matriz para que zoom menor al 100% se informe correctamente.

### Evidencia

Windows 11, Flutter 3.47.4/Dart 3.13.3, revisión SDK 9584c6713b.
Rama feature/object-color-picker, HEAD a141ac9781886b6438464f203b26f36dedcd72b7;
cambios locales sin commit. Ambos análisis limpios; 9 pruebas del Lab y
287 de regresión de la aplicación. Lab cubre sesiones/redo, imports atómicos,
límites, expansión/contracción, huecos de letras, píxeles con/sin retención,
cache acotada y flujo UI en 1440×960, 390×844 y 320×400.
Dos pruebas auxiliares de revisión/CPU y 16 capturas con fuentes originales.

Se arranca el runner Windows debug (primera compilación 43,0 s). Hot reload
real de cambios en Lab y módulo compartido: 10/1329 bibliotecas, 822 ms
(compilar 170, recargar 249, reassemble 239), manteniendo la sesión.
No se presenta esto como comparación estadística contra el editor completo.

Windows x64 y APK ARM64 release compilados, con fuentes/licencias y
directorio Windows completo verificado byte a byte. Windows release inicial
81,806 s de pared; Gradle Android inicial 196,3 s. El entorno separado evita
reconstruir el ejecutable principal en cada iteración; el beneficio verificado
es hot reload, no una promesa de builds fríos más cortos.
Artefactos: labs/vectory_effects_lab/build/releases/2026-10-08/.
Fuentes/hashes, logs, capturas y medición: build/evidence dentro del Lab.
Las releases anteriores de la aplicación se conservan.

### CPU de 64 efectos

Windows flutter_test debug, sólo grabación CPU de Picture; 5 warm-up y 20
medidas por variante. Se conserva ruta sin retención y comparación de píxeles.
P50 / p95 en milisegundos:

| Escena | Retenida | Referencia |
|---|---|---|
| spread-0.0 | 2.448 / 4.568 | 2.349 / 3.915 |
| spread-8.0 | 0.957 / 1.220 | 152.289 / 200.892 |

Con spread 8 la construcción fría de 64 máscaras cuesta 336,808 ms; la caché
retiene 64 entradas, con 64 misses/1536 hits durante las 25 pasadas.
Sin spread, la retención no mejora esta muestra; no se generaliza una ventaja.
Estos datos no miden GPU ni acreditan FPS. Perfilado release/profile y hardware
siguen pendientes; blur añade coste raster aunque la máscara se retenga.

### Límites y siguiente paso

ADB sin dispositivos conectados: no hay campaña Android física.
Sombras de la silueta fuente, sin ampliar por la unión de bordes; el alfa base
del objeto se aplica, no la variación de alfa de cada parada de su relleno.
Texto mantiene el contorno Inter y una línea. Spread es aproximado y acotado.
La biblioteca vive en sesión; los ajustes se conservan copiándolos externamente.
Sombras interiores, otros efectos y activación en producción requieren su
propio incremento (codec/historial/exportación y presupuesto de rendimiento).

## 2026-10-08 — Sombra sobre pared tras revisión visual

Se conserva la proyección inferior como Suelo y se añade Pared: objeto
separado de una pared ficticia, orientación conservada, núcleo inferior más
intenso en el centro y extremos suaves. Reutiliza retención/culling sin fijar
su apariencia a las optimizaciones previas. El Lab abre Pared, conserva
Tradicional y usa ajustes v3 con lectura v1/v2; producción sigue sin activar
sombras. [ADR 0014](../adr/0014-wall-studio-shadows.md).

Las capturas provienen del renderer real y las pruebas propias verifican
distribución, separación, alfa/huecos, derivado y PNG. Resultados de esta
iteración y pendientes en el [devlog de Pared](wall-shadows-2026-10-08.md).
No se atribuyen al nuevo tipo las medidas previas de Suelo. Revisión visual,
perfilado de Pared, memoria/zoom y Android físico siguen pendientes.
La primera vista de Pared se revisa para dar más dispersión según la petición
del usuario; 48 pruebas completas del Lab pasan con esa penumbra ampliada.
El devlog de Pared conserva la revisión inicial, las capturas por ejecución
y el estado de análisis/builds sin declarar aceptación estética.

La siguiente revisión toma la captura blanca del usuario como referencia.
El Lab abre una tarjeta equivalente sobre Fondo blanco; Pared reduce el halo
superior y prolonga la cola inferior mediante contribuciones suaves más
desplazadas. Se conserva la silueta única a suavidad cero. El
[ADR 0015](../adr/0015-wall-reference-penumbra.md) conserva las fórmulas y el
[devlog de Pared](wall-shadows-2026-10-08.md) registra la evidencia de esta
iteración sin declarar identidad exacta ni aceptación visual.

## 2026-10-08 — Primer cristal en Effects Lab

Material inspirado en Liquid Glass con blur del fondo, lente de borde y reflejos;
modelo/controles/render compartidos, edición cancelable, ajustes y PNG. 63 pruebas,
análisis limpios, Windows/APK release y captura Windows. La muestra corta registra
mayor coste del zoom y no cierra 120 FPS, Android físico ni memoria sostenida.
[Registro y pendientes](glass-material-2026-10-08.md),
[ADR 0016](../adr/0016-glass-material-lab.md),
[medidas](../research/glass-material-2026-10-08.md).

## 2026-10-08 — Cristal en texto y objeto arrastrable

El Lab incorpora letras Inter Bold editables con huecos vectoriales y movimiento
de formas/texto, conservando pan fuera del objeto y una acción de undo por drag.
Ajustes v2 incluyen texto y posición y leen v1. [Registro y medición propios](glass-text-and-movement-2026-10-08.md),
[ADR 0017](../adr/0017-glass-text-and-movement-lab.md).

## 2026-10-08 — Muestreo y exportación del cristal

Interpolación bilineal en pantalla y PNG 960×640/1920×1280 con supersampling,
captura de escena y caché temporal aislada.
[Registro y pendientes](glass-quality-2026-10-08.md),
[ADR 0018](../adr/0018-glass-sampling-and-export.md).


## 2026-11-10 — Revisión de estado y roadmap hacia versión útil

Inspección del editor y separación del alcance experimental del Lab. La suite
actual arroja 286 pruebas aprobadas y una expectativa de versión desactualizada;
el análisis informa una incidencia de estilo. Builds, hardware y rendimiento
no se verifican en esta revisión. Se propone priorizar base verificable, proyectos
portables, imágenes, texto/composición y entrega antes de ampliar efectos.
[Estado y evidencia](state-review-2026-11-10.md),
[fases y criterios de salida](../roadmap/README.md).


## 2026-11-11 — F0: arranque/cierre seguros y compatibilidad v8

El arranque lee el documento local antes de mostrar el editor y protege archivos
ilegibles; el cierre Windows revalida cambios aparecidos durante guardado y
incluye solicitudes nativas. Se aíslan las operaciones posteriores a dispose
y se prueba/libera el renderer experimental de cristal sin añadir su creación
al inspector. Análisis limpio, 373 pruebas editor, 76 Lab y builds Windows/APK
correctos. F0 sigue abierta por hardware Android y campañas de rendimiento.
[Resultados, procedimiento y límites](f0-stabilization-2026-11-11.md),
[compatibilidad v8](../adr/0019-experimental-glass-document-compatibility.md).


## 2026-11-11 — F1: borrador automático de contenido y recuperación

Journal independiente por proyecto, pausa de escrituras al descartar, recuperación
al arrancar/Home e indicador con reintento. La copia manual se conserva y el
borrador no contiene previews. Análisis limpio, 435 pruebas y builds Windows/APK
correctos; medición exploratoria del almacenamiento real Windows con fuente y
datos crudos. F1 continúa con archivos del sistema y contenedor portable.
[Implementación y evidencia](f1-autosave-2026-11-11.md),
[ADR 0020](../adr/0020-local-document-recovery-journal.md).

## 2026-11-25 — Interacción del editor, imágenes y texturas

El editor importa archivos, portapapeles y arrastre en el lienzo. Las imágenes
pueden ser objetos o texturas en rellenos y bordes, con guardado JSON v9
y exportación PNG/SVG. El enlace de tamaño se aplica a los tiradores, el borde
cuenta para selección y alineación, los campos numéricos enfocados admiten
rueda y Ctrl + clic en Capas permite agrupar una selección de hermanas.
[F2](../roadmap/README.md#f2--imágenes-como-recursos-del-documento),
[F3](../roadmap/README.md#f3--texto-y-composición-cotidiana),
[ADR 0021](../adr/0021-embedded-images-and-textures.md).

Validación en Windows 11 con Flutter 3.47.6: análisis limpio, 448 pruebas
aprobadas y arranque del ejecutable Debug en un espacio de trabajo independiente.
El APK ARM64 compiló con Gradle usando el SDK 36 instalado para la dependencia
de portapapeles, mediante un ajuste local de compilación.
La validación de rendimiento y el flujo en Android físico siguen pendientes.

## 2026-11-25 — Edición desde el lienzo y capas de textura

Las flechas, Supr y el portapapeles actúan sobre selecciones y grupos desde el
lienzo. Copiar entre pestañas conserva la jerarquía y los recursos de imagen.
El menú contextual abre con clic derecho o pulsación larga y permite ampliar
la selección en táctil. Imagen se importa desde el desplegable de objetos.

Los rellenos y bordes admiten capas de imagen con opacidad, ajuste completo,
mosaico y color base opcional. JSON v10 conserva el orden y los recursos.
El [ADR 0022](../adr/0022-layered-image-textures.md) recoge el contrato y los
límites de exportación.

Análisis limpio, 459 pruebas en la suite completa y 14 dirigidas tras añadir
la multiselección táctil. PNG verificado por píxeles, compilación Release de
Windows correcta y APK ARM64 compilado con el ajuste local del SDK para
la dependencia de portapapeles. La interacción en Android físico queda
pendiente.

## 2026-11-25 — Inspector unificado y modos de lienzo

El [inspector de producción](../ux/editor-panels.md#inspector) ofrece secciones
contextuales plegables en Windows y móvil. Los cambios de modo revelan los
controles especializados y conservan los campos del objeto. El pad y los
ajustes continuos de geometría y radio agrupan cada gesto en el historial.

La alineación y la distribución usan los límites visibles de los objetos.
Los tiradores y las guías se dibujan en una capa de presentación del lienzo.
El editor de esquinas y el lienzo comparten la esquina activa.
