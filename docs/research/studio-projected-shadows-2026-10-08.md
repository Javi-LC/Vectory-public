# Sombras proyectadas de estudio: técnica y validación

Fecha: 2026-10-08. Investigación para Effects Lab; decisión limitada al
[ADR 0012](../adr/0012-studio-projected-shadows.md), con retención revisada por el
[ADR 0013](../adr/0013-studio-shadow-screen-cache.md).

## Pregunta y diagnóstico

¿Cómo producir una sombra natural concentrada en la base, con transición hacia
laterales y cola, conservando geometría editable y margen de interacción en
Flutter Android/Windows?

**Hallazgo de código:** la ruta tradicional prepara un `Path`, aplica offsets
Clipper para expansión y lo pinta con `MaskFilter.blur` uniforme. El Lab retiene
geometría y pintura, multiplica la opacidad sólida del nodo y pinta efectos
antes de su relleno/bordes. No evalúa la distribución de alfa de un gradiente
fuente como máscara difuminada. El núcleo de producción no persiste sombras.

**Hallazgo histórico, no medición del efecto nuevo:** las
[campañas Android con efectos](flutter-android-hybrid-effects-2026-09-20.md)
localizan su coste principalmente en raster. La
[investigación de atlas](atlas-quality-policy-2026-09-20.md) demuestra que
reconstrucciones raster durante cambios de escala pueden generar tirones aunque
los percentiles globales parezcan sanos. Esos informes motivan controlar área,
invalidación y preparación; no predicen los FPS de Estudio.

## Alternativas

| Ruta | Ventaja | Coste o limitación para este incremento |
|---|---|---|
| Silueta desplazada + blur uniforme | Compatibilidad y implementación existente | No separa contacto de penumbra distante; permanece como Tradicional. |
| `Canvas.drawShadow` | API de elevación y ruta optimizada | Controles Material, sin dirección, proyección ni perfil de suavidad solicitado. |
| Muestreo de una luz de área | Cobertura derivada de varias proyecciones; geometría natural | Pocas muestras muestran siluetas repetidas; muchas aumentan draw calls y composición. El alfa medio correcto requiere acumulación aislada. |
| SDF + consulta direccional | Borde y distancia disponibles por píxel | Campo derivado por geometría, resolución/caché bajo zoom, generación multipaso y tratamiento de concavidades/huecos. No existe esa infraestructura. |
| Shader con máscara raster y blur variable | Control continuo por píxel | Preparación/subida de máscara, memoria, cancelación por revisión y calidad bajo zoom; muestras de textura por fragmento. |
| Tres bandas suaves + blur nativo | Alfa fuente, sigma creciente, topología del `Path` y coste limitado | Aproximación discreta, capas temporales y trabajo raster por efecto; requiere perfilado y revisión visual. |
| Derivado de pantalla por efecto, sobre los comandos | Evita repetir blur cuando fuente, estilo y escala son compatibles; comparte geometrías equivalentes | Generación inicial, memoria y cambios de bucket; necesita fallback de calidad y exportación independiente del derivado. Adoptado por ADR 0013 tras medir la referencia de comandos. |

La documentación de [`Canvas.drawShadow`](https://api.flutter.dev/flutter/dart-ui/Canvas/drawShadow.html)
define una sombra para elevación Material. [`MaskFilter.blur`](https://api.flutter.dev/flutter/dart-ui/MaskFilter/MaskFilter.blur.html)
desenfoca la forma, usa sigma gaussiana y advierte del coste de blur. Ambas APIs
son útiles para sombras comunes; ninguna describe iluminación de estudio
configurable ni resuelve por sí sola la transparencia espacial del relleno.

Flutter permite fragment shaders como fuentes de color en Skia e Impeller,
incluidos samplers de `ui.Image`; su API `ImageFilter.shader` sólo está soportada
por Impeller. Esa diferencia impide elegirla como única ruta para las dos
plataformas. Una alternativa universal con textura sigue necesitando el ciclo
de máscara/caché y preparación del programa. [Fuente Flutter, consultada el
2026-10-08](https://docs.flutter.dev/ui/design/graphics/fragment-shaders).

La literatura de PCSS relaciona penumbra con distancia oclusor/receptor y tamaño
de la luz, y separa búsqueda de oclusores, estimación y filtrado. Se adopta esa
inspiración visual, sin importar profundidad 3D ni mapas de sombras al editor.
[NVIDIA, GPU Gems 3, capítulo 8](https://developer.nvidia.com/gpugems/gpugems3/part-ii-light-and-shadows/chapter-8-summed-area-variance-shadow-maps).
El [código de Skia](https://skia.googlesource.com/skia/+/refs/heads/main/src/utils/SkShadowUtils.cpp)
también combina geometría de sombra ambiental/proyectada, cachés y fallback a
blur. Apoya evaluar una ruta híbrida acotada, sin demostrar rendimiento de Vectory.

## Ruta seleccionada

**Decisión:** homografía de contorno hacia un receptor inferior, tres bandas
con pesos coseno continuos antes del blur, sigma anisótropa creciente y tinte
final único. Las fórmulas y semántica de coordenadas tienen una sola fuente de
verdad en el ADR. El código vive en
[`studio_shadow.dart`](../../apps/vectory/lib/src/rendering/studio_shadow.dart),
despachado desde el módulo de sombra exterior compartido.

Los pesos forman una partición de unidad: se mezclan contribuciones de una
misma cobertura, no tres sombras independientes que oscurezcan donde se
superponen. La atenuación de profundidad y la distribución lateral de luz se
multiplican antes del filtrado; no es un radial dibujado sobre el fondo. Para
los laterales se utiliza el perfil relativo de irradiancia puntual sobre un
plano, aplicado como aproximación perceptual de emisor de estudio; no resuelve
visibilidad 3D ni deduce un material. El alfa del gradiente fuente se pinta
bajo la misma transformación que el contorno. La opacidad general del nodo y
el alfa del efecto se aplican una vez al resultado.

La caída lateral es una derivación de ingeniería: combinar la ley inversa del
cuadrado de una luz puntual con el coseno de incidencia sobre el plano da
`E(r)/E(0)=(1+(r/H)^2)^-1,5`. Sus fundamentos están en
[PBRT, Point Lights](https://pbr-book.org/4ed/Light_Sources/Point_Lights) y
[PBRT, Radiometry](https://pbr-book.org/4ed/Radiometry,_Spectra,_and_Color/Radiometry).
Aplicarla como alfa de una sombra 2D, elegir `H` desde el ancho/alcance y combinarla
con penumbra de emisor finito son compromisos visuales de Vectory, no resultados
físicos demostrados por esas fuentes.

[`BlendMode.plus`](https://api.flutter.dev/flutter/dart-ui/BlendMode.html)
suma contribuciones; `dstIn` modula por una máscara de pesos y `srcIn` permite
teñir utilizando exclusivamente el alfa acumulado. El buffer aislado evita
sumar contra el fondo del documento. El desenfoque nativo ofrece sigma X/Y y
muestreo exterior controlado mediante `TileMode.decal`.
[API `ImageFilter.blur`](https://api.flutter.dev/flutter/dart-ui/ImageFilter/ImageFilter.blur.html).

**Hipótesis visual:** el contacto de sigma pequeña, la dispersión mayor en la
cola y la geometría de la fuente producen una sensación convincente de luz de
estudio. La distribución de profundidad y luz lateral es perceptual, sin
calibración de distancias físicas o energía; la calidad excepcional solicitada requiere
inspección de resultados y puede necesitar ajustar constantes conservando las
pruebas de corrección.

## Coste y optimización

Cada sombra Estudio tiene tres capas filtradas y una capa local de acumulación.
Los bounds incluyen cuatro sigmas y margen adicional; el artboard recorta el
resultado final. No se aplica filtro al fondo ni a la escena completa.
`saveLayer` puede cambiar el render target, romper batching y producir trabajo
de memoria; reducir su área limita superficie, sin hacer gratis la operación.
[API `saveLayer`](https://api.flutter.dev/flutter/dart-ui/Canvas/saveLayer.html)
y [buenas prácticas Flutter](https://docs.flutter.dev/perf/best-practices).

La primera implementación retenía comandos `ui.Picture` y siluetas. La
referencia sigue disponible: `approximateBytesUsed` estima comandos, no
superficies GPU. **Hallazgo de perfilado:** las primeras mediciones Windows
detectaron que repetir las capas raster dominaba el escenario de 64 objetos;
el recorte explícito redujo memoria sin resolverlo. Los datos y su entorno
quedan en el [devlog](../devlog/README.md).

La optimización del ADR 0013 mantiene esa referencia y añade derivados de
pantalla mediante
[`Picture.toImageSync`](https://api.flutter.dev/flutter/dart-ui/Picture/toImageSync.html).
El handle se devuelve sin esperar su rasterización; con contexto GPU la imagen
permanece allí, sin lectura al host. Su generación sigue costando trabajo
raster y puede usar CPU cuando no hay GPU. Reutilizarla evita repetir las
bandas en pan; cambiar estilo o aumentar la escala puede volver a generarla.

La demanda `DPR × zoom` se redondea hacia arriba en buckets de `√2`. Se conserva
la fuente vectorial y la exportación pinta comandos a su resolución final.
La admisión limita payload estimado y dimensiones; cuando no cabe, conserva
la ruta vectorial a calidad completa. Compartir sólo geometría y máscara
equivalentes reduce derivados repetidos sin mezclar texto, rotación o alfa.
El ADR 0013 define claves, límites, invalidación y liberación como única fuente
de verdad. Esta caché no transforma los objetos ni añade un atlas de escena.

La revisión incremental del ADR 0013 usa comandos y filtros nativos para el
efecto en una sesión activa, después de observar que generar imágenes efímeras
por preview podía ser más caro que esos filtros. Los efectos estables conservan
sus derivados. La cámara inversa define visibilidad en documento; la purga de
imágenes sin propietarios visibles precede la admisión y el culling conserva
el blur proyectado, bordes y glifos exteriores. Los datos completos de esta
revisión se registran en el devlog; la observación parcial no promete FPS.

**Limitación:** una escena que recorra más efectos diferentes que la capacidad
puede perder reutilización. El límite de 16 sombras por objeto es validación
del contrato, no promesa de rendimiento para todos los productos posibles.
Alcances grandes, inclinaciones laterales y blur sobre gran área son escenas
adversas que deben medirse. La caché distingue estimación de comandos, payload
de imágenes y RSS; ninguna equivale a memoria GPU exacta. El fallback puede
ser más lento cuando el working set supera el presupuesto. Los cambios de
bucket y la edición de fuentes únicas requieren medición propia; no se
promete fluidez a partir de hits ni se reduce automáticamente la resolución.

## Criterios y procedimiento de aceptación

- Modelos: finitud y límites; igualdad/copia; v1 como Tradicional; round-trip
  v2; rechazo sin mutación de entrada inválida o incompatible.
- Sesión/UI: elegir tipo, editar controles y presets, cancelar, undo/redo,
  color con subedición cancelable y uso en ventana estrecha.
- Píxeles: rectángulo, elipse, estrella cóncava y texto con huecos;
  transparencia uniforme y gradiente con alfa cero; giro con luz fija de lienzo;
  ausencia de bandas abruptas y cobertura cortada antes del límite de la mesa.
- Consistencia: pintura retenida frente a referencia, varios niveles de zoom,
  y PNG del mismo estado sin selección/checkerboard en el fondo transparente.
  Para el derivado: zoom fraccional, huecos y alfa; admisión y reemplazo;
  comparación con comandos, fallback exacto y exportación independiente de caché.
- Percepción: contacto compacto y oscuro donde hay oclusor, cola más suave y
  tenue, laterales naturales y diferencia visible respecto a Tradicional.
- Coste: preparación fría/caliente, build/raster p95/p99, rachas de frames
  tardíos, hits/misses y memoria durante pan, zoom y edición; variar área,
  suavidad, efectos por nodo y escenas con uno y 64 objetos.

Medir en profile/release con hardware, sistema, backend, DPR, frecuencia,
resolución, warm-up y duración registrados. Comparar sin efectos, Tradicional
y Estudio mediante la misma secuencia y separar preparación CPU de raster.
La [guía de perfilado](../performance/profiling-guide.md) define el informe;
las cifras y capturas correspondientes se registran en el
[devlog](../devlog/README.md), sin extrapolar resultados debug a 60/120 FPS.

El harness distingue `pan`, `edit-one` (preview de un seleccionado dentro de
una sesión) y `edit` (edit/preview/commit de todos por frame, referencia
adversarial). CPU del controlador y pintura se registran por separado. `-Zoom`
permite repetir una campaña a escala fija; no acredita por sí solo un gesto
continuo de zoom. Muestras de recursos cada 500 ms y endpoints permiten
verificar admisión y picos muestreados, pero pueden omitir picos breves. El
[lanzador y resumidor](../../labs/vectory_effects_lab/README.md) conservan datos
crudos y distinguen tiempos del engine de presentación física.

Las pruebas y builds no sustituyen Android físico ni una campaña de memoria/
energía. La validación en móvil requiere un dispositivo disponible y conserva
su estado pendiente cuando no lo hay. La integración posterior en producción
requiere documento/codec, historial real, exportadores y presupuesto propio.

## Referencia visual de Pared

La captura blanca aportada después concreta el acabado de Pared: laterales
tenues, halo superior muy reducido y cola inferior larga. El
[ADR 0015](../adr/0015-wall-reference-penumbra.md) revisa su distribución sin
cambiar la ruta de caché ni el número de filtros. Las contribuciones más suaves
se desplazan más; con suavidad cero vuelven a coincidir. El mayor área de los
filtros requiere perfilado propio y no hereda las cifras de Suelo. La escena
inicial y el PNG de referencia permiten comparar con el usuario; sus pruebas
de distribución no demuestran igualdad exacta con los píxeles de la captura.
