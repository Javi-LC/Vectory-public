# ADR 0016 — Material de cristal con fondo explícito en Effects Lab

Fecha: 2026-10-08  
Estado: Aceptado para Effects Lab; material, parámetros e integración de producción experimentales.

## Contexto

El usuario pide avanzar desde sombras a glassmorphism de Apple. Se toma Liquid
Glass como referencia perceptual: transparencia, desenfoque, lente y reflejos.
Un blur del objeto no reproduce el fondo deformado. Capturar el propio cristal
crearía realimentación; volver a componer el fondo sobre sí mismo alteraría su
alfa. El coste afecta raster, memoria de texturas y latencia de zoom/edición.

## Decisión

Prototipo de un objeto en el Lab, compartiendo modelo Dart puro, controles y
renderer desde Vectory. No se añaden propiedades al documento JSON v7 ni al
inspector/exportadores de producción. Formas admitidas: rectángulo con radios
circulares iguales, cápsula y círculo, sin rotación en esta escena.

El host proporciona un `Picture` de las capas anteriores y su revisión. Se
preparan dos derivados locales: nítido y desenfocado mediante filtro nativo.
`Paint.shader` combina ambos con refracción limitada al bisel, tinte y reflejo
según la normal del borde. Esta ruta funciona con Skia/Impeller; no se usa
`ImageFilter.shader`, limitado a Impeller. El shader declara un asset del paquete
Vectory, sin dependencias o imágenes externas.

La salida es alfa premultiplicado. `BlendMode.src` reemplaza el prefijo de fondo
en la forma: no duplica su alfa. Selección, controles, fondo de transparencia y
contenido frontal quedan fuera de la captura. El host futuro deberá definir
explícitamente orden de capas, revisiones y grupos para objetos superpuestos.

Se captura soporte de `4 * sigma + refracción + 2` y 32 unidades de overscan.
La resolución se redondea hacia arriba a potencias de sqrt(2), considerando zoom
por DPR. Cada imagen admite hasta 4096 por lado y 16 MiB; el presupuesto de
48 MiB cuenta imágenes nuevas y anteriores durante reemplazo atómico. No
incluye buffers temporales de filtros, cuadros retenidos por el engine ni
asignaciones del driver: la memoria real exige medición aparte.

La clave incluye revisión del fondo, blur, escala y soporte. Luz, tinte y reflejo
reutilizan texturas; pequeños desplazamientos reutilizan overscan. Si cambia el
contenido, el host debe invalidar la revisión. Un límite rechazado se comunica
y la exportación falla explícitamente; no se rebaja silenciosamente la calidad.
Las texturas son derivados de render, nunca el documento editable.

## Alternativas consideradas

- `BackdropFilter` recortado: apropiado para blur de UI, pero no define por sí
  solo la captura/exportación del documento ni la lente del borde.
- `ImageFilter.shader`: atractivo para distorsión del fondo, incompatible con
  el backend Skia de Windows elegido actualmente.
- Blur de la fuente: representa un objeto desenfocado, no el cristal pedido.
- Rasterizar toda la escena por frame: área/coste innecesarios y mal límite de
  memoria frente a una captura local revisada.
- Paquete externo de Liquid Glass: dependencia y comportamiento adicionales
  antes de validar el material; se empieza por una porción propia verificable.

## Consecuencias y seguimiento

Regular/Clear son presets locales orientativos, no implementaciones nativas de
Apple. No se prometen óptica física, adaptación automática a contraste, morphing,
formas arbitrarias, múltiples cristales ni identidad exacta con Apple. La UI
permanece legible, el fondo se anima sólo por acción del usuario y las ediciones
se confirman en una acción reversible o se cancelan íntegramente.

[Investigación y medidas](../research/glass-material-2026-10-08.md),
[controles](../ux/glass.md), [evidencia](../devlog/glass-material-2026-10-08.md).
El benchmark inicial no cierra las puertas de 60/120 FPS ni memoria sostenida.
Antes de integrar: revisión visual del usuario, composición de grupos/capas,
modelo/codec/historial/exportadores reales, culling, Android físico y campaña
Windows/Android con latencia, memoria, energía y varios objetos.
