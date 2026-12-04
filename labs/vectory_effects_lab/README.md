# Vectory Effects Lab

Aplicación Flutter independiente para pulir efectos. Arranca directamente en una
escena y tiene ejecutable, cachés y directorio de build propios. Los efectos,
controles, geometría, fuentes y selector se importan del código de Vectory mediante
una dependencia local; no se copian desde el UI Lab ni se mantienen dos versiones.

Incluye **Tradicional**, **Suelo** y **Pared**. El Lab abre en «Pared · referencia»:
tarjeta blanca sobre Fondo blanco, con la proporción y radios de la captura
del usuario. Pared conserva la escena con tarjeta, texto, círculo y estrella.
Selecciona un objeto, pulsa su fila de sombra y
elige el tipo. Pared mantiene la orientación del objeto y simula su separación
de una pared: la penumbra visible debajo se concentra en el centro y se atenúa
hacia los lados. Suelo conserva la proyección de estudio anterior, con contacto
definido y cola progresivamente suave. Ambos usan la silueta y su alfa, sin
convertir el objeto en una imagen ni incorporar un motor 3D.

## Iterar en Windows

Desde esta carpeta, en PowerShell:

    .\run.ps1

También funciona:

    flutter run -d windows

Editar un módulo compartido y pulsar r en la terminal recarga el Lab; R reinicia
su estado. Hot reload requiere debug, no una release. El primer arranque compila
el runner; las siguientes iteraciones conservan el proceso.
[Referencia Flutter](https://docs.flutter.dev/tools/hot-reload).

Si Flutter no está en PATH:

    .\run.ps1 -FlutterSdk C:\ruta\al\sdk\flutter

Android usa el mismo proyecto: flutter devices y .\run.ps1 -Device ID.
Para medir: .\run.ps1 -Profile. Debug sirve para iterar; no acredita rendimiento final.

## Qué probar

- Escena inicial Pared · referencia, Pared con varios objetos y escena Suelo;
  texto, rectángulo, círculo, estrella, bordes combinados
  y 64 objetos con efectos.
- Fondo blanco, claro, oscuro o transparente; pan/zoom y encaje explícito.
  La barra superior desplaza horizontalmente en ventanas estrechas.
- Varias sombras exteriores por objeto, color/gradientes y biblioteca compartida.
- Pared: Separación, Dirección y Suavidad. Suelo: Alcance, Dirección, Altura y
  Suavidad. Tradicional: X/Y, desenfoque y expansión positiva/negativa.
  Color y alfa regulan la intensidad; en texto: contorno Letras/Cuadro.
- Presets, visibilidad individual y comparación global sin efectos.
- Cambios automáticos, Cancelar, Deshacer/Rehacer (Ctrl+Z / Ctrl+Shift+Z).
- Copiar/Pegar ajustes versionados en el portapapeles para repetir experimentos.
- Exportar PNG 960×640: se guarda en la carpeta temporal del sistema
  vectory-effects-lab y se copia la ruta. Fondo transparente exporta alfa real.
- Animación opcional y métricas de los últimos 120 frames, pintura CPU e hits/misses.
  La animación está apagada al iniciar. Los tiempos debug son diagnósticos.

La biblioteca y los ajustes viven en la sesión. Copiar ajustes permite guardarlos
externamente; no hay autosave de proyectos ni se abre el catálogo real.
Los ajustes se copian como v3; se siguen leyendo v1 (Tradicional) y v2
(Tradicional/Suelo) con validación previa a la mutación.
Las sombras siguen la silueta fuente, no la unión con los bordes. Éstos se pintan
con el renderer de producción para revisar combinaciones. Suelo y Pared proyectan el
contorno rotado con luz en coordenadas del lienzo, conservan huecos y difuminan
el alfa espacial del relleno, incluidos gradientes transparentes. Tradicional
mantiene su orientación local y comportamiento anterior. Su expansión aproxima
curvas a 0,25 unidades (máximo 8192 muestras por contorno/32768 por máscara).
No se ha habilitado todavía Sombras en el inspector ni en JSON v7 de producción.
La integración posterior requiere historial/documento/codec/exportación y
perfilado propios; sombras interiores y otros efectos permanecen pendientes.

## Código compartido

Entrada explícita: apps/vectory/lib/vectory_effects_lab.dart.
Modelo: src/core/model/outer_shadow.dart (Dart puro).
Pintura: src/rendering/outer_shadow.dart (despacho y máscara tradicional),
src/rendering/studio_shadow.dart (Suelo) y src/rendering/wall_shadow.dart (Pared).
Panel: src/presentation/editor_shadow_picker.dart (callbacks del host).

El Lab contiene sólo escenas, sesión de experimentos, cámara e instrumentación.
Las licencias Inter/Lucide se incluyen en assets/licenses y se registran en Flutter.
No importa main.dart, Home, EditorScreen ni fixtures de benchmarks históricos.
[ADR 0011](../../docs/adr/0011-effects-lab.md),
[ADR 0012](../../docs/adr/0012-studio-projected-shadows.md),
[ADR 0013](../../docs/adr/0013-studio-shadow-screen-cache.md),
[ADR 0014](../../docs/adr/0014-wall-studio-shadows.md).

La distribución visual actual de Pared se define en el
[ADR 0015](../../docs/adr/0015-wall-reference-penumbra.md): laterales tenues,
halo superior reducido y contribuciones suaves más desplazadas debajo. El preset
usa Separación 12, Suavidad 24, Dirección 0° y negro con alfa `0x48`. Suavidad
cero conserva una única silueta dura. El PNG 1024×768 de referencia se genera
en `build/shadow-evidence/wall-reference-<timestamp>/wall-reference.png`, con
perfil de oscuridad en `profile.txt`. Es una comparación visual del renderer
real, sin prueba de identidad píxel a píxel con la imagen del chat.

Suelo y Pared retienen comandos vectoriales en Picture; las tres contribuciones y
su capa de acumulación usan blur nativo acotado. El viewport reutiliza derivados por efecto
a resolución suficiente para `DPR × zoom`, redondeada hacia arriba en buckets
de `√2`. Fuentes con geometría local, rotación, alfa y sombra equivalentes
comparten dibujo y derivado, independientemente de posición o identidad. La
clave distingue texto, radios, tipos de forma y gradientes; no mezcla máscaras.

La admisión limita el payload estimado de imágenes a 96 MiB en Windows y 48 MiB
en Android; cada imagen tiene máximo 16 MiB y 4096 píxeles por dimensión.
Se conservan hasta 128 dibujos y 128 siluetas. Esos bytes estiman imágenes y
comandos; no miden exactamente memoria GPU ni buffers temporales de blur.
Si una imagen no cabe se pintan los comandos a escala completa, sin degradar
resolución ni expulsar otros derivados activos para reintentarlo cada frame.
Ediciones purgan estilos obsoletos; expulsión y cierre liberan Picture e Image.
Durante una sesión abierta, el efecto editado usa sus comandos y filtros
nativos; los demás efectos estables conservan sus derivados. El viewport de
documento se obtiene con la cámara inversa. Libera imágenes sin propietarios
visibles antes de nuevas admisiones y omite pintura exterior con bounds de
fuente, bordes, glifos y proyección completa. Tradicional conserva recorte
global para no perder la penumbra fuera de sus bounds de path.
Al exportar PNG se usa exclusivamente la ruta de comandos. Modelo y ajuste del
efecto permanecen independientes de Flutter.
[Técnica y límites](../../docs/research/studio-projected-shadows-2026-10-08.md),
[uso del panel](../../docs/ux/shadows.md).

Pared combina un núcleo tenue y una penumbra amplia sobre la cobertura atenuada
antes del filtro; no añade una mancha radial al fondo. Separación cambia
desplazamiento, ampliación y penumbra, mientras Suavidad ajusta la dispersión.
La calidad permanece completa, sin otro selector por ahora. El acabado es una
aproximación estética y puede ajustarse sin retirar la infraestructura de caché.
Las campañas de Suelo no acreditan rendimiento de este nuevo tipo.

## Medición autónoma en Windows

Desde esta carpeta, el [lanzador](tool/run-shadow-benchmark.ps1) compila una
entrada de benchmark propia y ejecuta tres procesos con datos crudos JSON:

    .\tool\run-shadow-benchmark.ps1 -Mode profile -Runs 3

Con un SDK fuera de PATH:

    .\tool\run-shadow-benchmark.ps1 -FlutterSdk C:\ruta\al\sdk\flutter -Mode profile -Runs 3

El harness histórico compara Tradicional y Suelo; Pared requiere su campaña
propia antes de atribuirle cifras. Por defecto cada proceso recorre 24 fases:
rectángulo, combinados y 64 objetos; Tradicional/Suelo; dibujo
retenido/referencia; paneo/edición. Cada fase tiene
2 s de warm-up, 5 s medidos y drenaje de FrameTiming. Tres procesos requieren
aproximadamente diez minutos, además de la compilación. Para una campaña
distinta se pueden ajustar Mode, Runs, WarmupMs, MeasureMs, Scenes,
Interactions y OutputDirectory. `-SkipBuild` reutiliza exclusivamente un
harness ya compilado con la configuración deseada; sus parámetros de fase
están fijados en ese binario.

El valor por defecto `-Interactions pan,edit` conserva la secuencia histórica.
`edit` modifica todos los objetos con edit/preview/commit por frame y es
adversarial; `edit-one` mantiene una sesión de preview de un seleccionado,
como un arrastre de propiedad. Para medir esa interacción habitual:

    .\tool\run-shadow-benchmark.ps1 -Mode profile -Runs 3 -Interactions pan,edit-one

Una campaña a zoom fijo 2× usa `-Zoom 2`; el benchmark combina esa escala con
FittedBox y DPR al solicitar derivados. Para una comprobación corta de ocho
fases, antes de la campaña completa:

    .\tool\run-shadow-benchmark.ps1 -Mode profile -Runs 1 -Scenes stress -Interactions pan,edit-one
    .\tool\run-shadow-benchmark.ps1 -Mode profile -Runs 1 -Scenes stress -Interactions pan,edit-one -Zoom 2

Para evitar que los 64 objetos de estrés reutilicen un único ajuste idéntico,
`-Distinct` varía dirección de Suelo y offset tradicional según el índice.
Conserva geometrías, colores y blur. La campaña siguiente comprueba 64 ajustes
distintos en paneo y edición de un seleccionado:

    .\tool\run-shadow-benchmark.ps1 -Mode profile -Runs 3 -Scenes stress -Interactions pan,edit-one -Distinct

Los informes registran `distinct_effects`; el resumidor prohíbe mezclar modos
dentro de una campaña. El caso sin `-Distinct` sigue siendo útil para comprobar
la compartición de geometrías equivalentes y debe identificarse como tal.

Son campañas diferentes: `-SkipBuild` conserva también zoom y Distinct compilados.
Zoom fijo no mide por sí solo las reconstrucciones durante un gesto continuo.
`-RetainedOnly` omite la referencia en ejecución para repetir la ruta optimizada;
funciona con `-SkipBuild` y un harness reciente, y registra `retention_modes`.

Los informes `run-N.json` y el runner completo se conservan en una carpeta
nueva dentro de `build/shadow-evidence/benchmark-runs/`. Incluyen muestras
crudas de frames y pintura CPU, percentiles, primer frame, hits/misses,
CPU del controlador, estimación de bytes retenidos, RSS, DPR, tamaño, frecuencia,
modo y commit. La caché raster informa bytes, límite, hits/misses/bypasses y
escala solicitada. Muestras cada 500 ms y endpoints registran picos por fase;
pueden omitir asignaciones breves entre muestras. El pico RSS del proceso se
conserva por separado y abarca todas las fases.
La primera pintura CPU es fría para la caché del renderer. El primer frame
nativo se atribuye por finalización dentro de la fase y puede preceder a esa
primera pintura. Cachés GPU y de asignación pueden sobrevivir entre fases.
Los tiempos raster del engine y los intervalos
vsync no son timestamps GPU ni medición física de presentación. Se distingue
la edición de un seleccionado de la invalidación adversarial de todos;
ninguna mide latencia del puntero ni estabilidad de memoria durante diez minutos.

El [resumidor](tool/summarize-shadow-benchmark.py) valida muestras, ventanas,
matriz de comparación, presupuesto raster y escala; agrega percentiles de
procesos sin mezclar todos sus frames:

    python tool/summarize-shadow-benchmark.py build/shadow-evidence/benchmark-runs/CAMPAÑA

Una campaña corta usa `--expected-runs 1`. `--allow-partial` identifica el
resumen como incompleto mientras faltan procesos. Se mantienen compatibles
los informes de referencia anteriores; la versión de harness impide mezclar
sus métricas con las nuevas dentro de una misma campaña.

El script se detiene antes de compilar si hay un Lab abierto desde el directorio
que Flutter escribiría. Conserva ese proceso y los resultados anteriores.
Después copia DLLs, assets y ejecutable a su carpeta de campaña y lanza sólo
el harness aislado; no cierra la aplicación del usuario. Si aparece esa
comprobación, termina la sesión del Lab y ciérralo para liberar el directorio.
Tras medir, `run.ps1` vuelve a compilar/abrir la entrada normal del Lab.

## Verificar y compilar

    flutter analyze
    flutter test --reporter expanded
    flutter build windows --release
    flutter build apk --release --target-platform android-arm64

Windows necesita el directorio Release entero (DLL y data).

La revisión actual para la captura blanca está en
`build/releases/2026-10-08-wall-reference/`: aplicación normal en
`windows/Release/vectory_effects_lab.exe`, APK ARM64 en
`android/vectory-effects-lab-wall-reference-arm64.apk` y PNG de referencia en
`preview/wall-reference.png`. Incluye captura del ejecutable Windows real,
perfil de oscuridad y manifiestos de fuentes/artefactos. Pasan 50 pruebas del
Lab, ambos análisis y builds release Windows/Android. El
[devlog](../../docs/devlog/wall-shadows-2026-10-08.md) conserva las muestras
antes/después y los límites: comparación visual, sin identidad exacta acreditada
ni validación física Android o de FPS.

La revisión de Pared con mayor dispersión dispone de paquete local en
`build/releases/2026-10-08-wall-diffuse/`: ejecutable normal en
`windows/Release/vectory_effects_lab.exe` y APK ARM64 en
`android/vectory-effects-lab-wall-arm64.apk`, junto al manifiesto SHA256.
Conserva los artefactos anteriores; para abrir Windows, mantener sus 93 archivos
juntos. Pasan 48 pruebas del Lab y ambos análisis; Windows/APK release compilan.
Estos resultados funcionales no acreditan FPS ni aceptación visual.

La galería de Pared se genera con el renderer real en carpetas independientes
`build/shadow-evidence/wall-visual-<timestamp>/`: `wall-circle.png`,
`wall-scene.png` y `wall-comparison.png`. Compara formas y texto con
Tradicional/Suelo. La dispersión se amplió después de la primera revisión
del usuario; el [devlog](../../docs/devlog/wall-shadows-2026-10-08.md) identifica
las capturas concretas de esta iteración. La galería previa de Suelo sigue en
`studio-vs-traditional.png`. Son evidencias locales, no assets del repositorio.
Las pruebas nuevas comprueban distribución central, orientación, separación,
colas, huecos/alfa, retención, derivado y PNG. Los resultados completos de
pruebas, análisis y builds viven en el [devlog de Pared](../../docs/devlog/wall-shadows-2026-10-08.md).
La revisión perceptual con el usuario y el perfilado propio permanecen
pendientes; el [traspaso de Suelo](../../docs/devlog/studio-shadows-continuation-2026-10-08.md)
conserva sus medidas y pendientes de memoria/zoom. Android físico sigue pendiente
porque no hay un dispositivo conectado; compilar APK no valida gestos, calidad
ni 60/120 FPS en móvil.

## Cristal: primer material inspirado en Liquid Glass

Entrar con **Cristal** en la barra del Lab. **Editar cristal** ofrece Regular/Clear,
desenfoque, refracción, grosor de bisel, reflejo y tinte con alfa. Cambiar forma
(Tarjeta/Cápsula/Círculo) y fondo permite revisar bordes, legibilidad y transparencia.
El cursor cambia la luz; el botón de reproducción anima el fondo. Cerrar confirma,
Cancelar/Escape restaura y Ctrl+Z/Ctrl+Shift+Z deshace/rehace. Copiar/pegar usa
`glassLabVersion=2` (lee v1); PNG ofrece 960×640 o 1920×1280 y copia la ruta temporal.

Modelo, controles y renderer viven en los módulos compartidos de Vectory.
La captura contiene sólo el fondo anterior al material; los derivados raster
no sustituyen vectores del documento. Esta fase no integra cristal en proyectos
ni implementa el material nativo Apple. [Controles](../../docs/ux/glass.md),
[ADR 0016](../../docs/adr/0016-glass-material-lab.md).

Paquete local: `build/releases/2026-10-08-glass-first/`, aplicación normal en
`windows/Release/vectory_effects_lab.exe` (conservar toda la carpeta), APK ARM64
en `android/`, galería/captura real en `preview/`, pruebas y medidas en `evidence/`.

Medición Windows reproducible desde PowerShell en la carpeta del Lab:

    .\tool\run-glass-benchmark.ps1 -FlutterSdk $env:FLUTTER_ROOT -Runs 1

El script comprueba que no haya un Lab abierto desde el directorio de build,
compila una entrada exclusiva, copia un runner aislado, mide cuatro fases y
reconstruye la entrada normal. No cierra aplicaciones ajenas. Los datos crudos
van a una campaña única; cada fase usa 2 s de calentamiento y 5 s de medida.
Las cifras CPU de preparación no incluyen el raster diferido. FrameTiming no
es tiempo GPU físico. [Medidas y límites](../../docs/research/glass-material-2026-10-08.md).
Zoom, varios cristales, memoria sostenida y Android físico requieren su propia
validación antes de integrar el efecto en producción.

### Probar letras y mover el objeto

En Cristal, elegir **Texto** en el selector de forma. El campo **Texto** permite
una línea Inter Bold de hasta 24 unidades UTF-16; confirmar con Enter o al perder
foco. La palabra se centra y encaja; el material sigue sus letras y conserva los
huecos. Puede combinarse con cualquiera de los fondos/presets y exportarse PNG.

Arrastrar sobre la forma o el relleno de una letra mueve el objeto dentro del
lienzo. Soltar confirma una acción de deshacer; Escape/cancelar restaura. Fuera
del objeto, incluido un hueco vacío de letra, se conserva el pan/zoom de cámara.
Texto y posición comparten historial con el material. Copiar/pegar usa ajustes
v2 con texto y posición; se siguen leyendo v1 como cambios sólo de material.

El paquete de esta iteración se conserva en
`build/releases/2026-10-08-glass-text-move/`: Windows normal en
`windows/Release/vectory_effects_lab.exe`, APK ARM64 en `android/`, imágenes en
`preview/` y evidencia/manifestos de procedencia. El paquete anterior permanece.
[ADR 0017](../../docs/adr/0017-glass-text-and-movement-lab.md),
[registro](../../docs/devlog/glass-text-and-movement-2026-10-08.md).

La campaña propia de letras añade movimiento del objeto a las cuatro fases
anteriores, con el mismo calentamiento y medición:

    .\tool\run-glass-benchmark.ps1 -FlutterSdk $env:FLUTTER_ROOT -Text -Runs 1

Harness v2; el script conserva runners aislados y reconstruye la entrada normal.
La máscara de normales/profundidad es una aproximación óptica retenida; curvas
muy estrechas no equivalen a un campo de distancia exacto. El recorte y hit-test
siguen usando los vectores de las letras, incluso al hacer zoom y exportar.

## Cristal: suavizado y PNG de alta calidad (2026-10-08)

El fondo y la superficie óptica ahora se muestrean con interpolación bilineal.
En el inspector, **PNG** elige 960×640 o 1920×1280. Ambos tamaños vuelven a
renderizar vectores y derivados a doble resolución por eje y reducen la salida;
el zoom no afecta al PNG. La exportación tiene caché propia y captura la escena
al pulsar el botón de descarga. Conserva los huecos/transparencia y libera los
buffers incluso al fallar. El PNG sigue siendo una imagen de píxeles.

Paquete para probar: `build/releases/2026-10-08-glass-quality/`, Windows normal en
`windows/Release/vectory_effects_lab.exe` (conservar toda la carpeta), Android en
`android/vectory-effects-lab-glass-quality-arm64.apk`.
[ADR 0018](../../docs/adr/0018-glass-sampling-and-export.md),
[evidencia y límites](../../docs/devlog/glass-quality-2026-10-08.md).
