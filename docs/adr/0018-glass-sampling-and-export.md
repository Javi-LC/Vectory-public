# ADR 0018 — Muestreo del cristal y exportación PNG

Fecha: 2026-10-08  
Estado: Aceptado para Effects Lab

## Contexto

El usuario observa escalones en las diagonales del bisel de letras y solicita
aplicar la corrección. **Hallazgo:** los tres samplers del shader usan el valor
por defecto `FilterQuality.none` en Flutter 3.47.6; PNG reutilizaba el renderer de
pantalla, demanda 1 y salida 960×640. Exportar no aumentaba la calidad por sí solo.
Los ADR [0016](0016-glass-material-lab.md) y
[0017](0017-glass-text-and-movement-lab.md) conservan su historia.

## Decisión

Muestrear fondo nítido, fondo desenfocado y superficie óptica con bilineal
(`FilterQuality.low`), tanto en pantalla como en exportación. El recorte sigue
siendo vectorial; el shader y la aproximación de profundidad no cambian.

PNG ofrece 960×640 y 1920×1280. Captura material, texto, forma, posición, fondo,
fase de movimiento y luz al pulsar exportar. Un renderer propio rasteriza los
vectores y derivados a doble resolución por eje (1920×1280 o 3840×2560), con
superficie óptica a escala 2 o 4; reducción bilineal 2:1 antes de codificar.
La cámara no interviene y la caché de interacción conserva sus recursos.
Sólo se admite una exportación simultánea por pantalla; el botón indica progreso.

Presupuesto de exportación: caché 128 MiB incluyendo máscara y derivados,
48 MiB por imagen de fondo, lado máximo 8192; máscara 16 MiB/lado 4096.
La interacción mantiene los límites anteriores de 48 MiB totales, 16 MiB por
imagen y máscara de 4 MiB a escala 2. No hay reducción silenciosa de resolución.
En la salida grande, los buffers RGBA finales añaden 37.5 + 9.375 MiB: máximo
nominal 174.875 MiB para caché/buffers de exportación, además del viewport.
No incluye scratch nativo, codec, pictures ni asignaciones del driver; no es
una cota del RSS real. Todo recurso temporal se libera también al fallar.

## Alternativas consideradas

- Agrandar el PNG existente: no recupera detalle de vectores/derivados.
- Sólo aumentar la máscara: conserva escalones del sampler nearest.
- Supersampling continuo de pantalla: aumenta coste por frame y memoria.
- PNG 4K o escala libre: requiere otro presupuesto y evidencia Android propia.
- Bicúbico: innecesario para reducción exacta 2:1 y puede introducir ringing.

## Consecuencias y evidencia

El filtrado añade coste al shader; exportar añade trabajo puntual y memoria.
El formato del documento y las sesiones v2 no cambian. Es una decisión limitada
al Lab; no activa cristal en producción ni demuestra identidad con Apple.
Un PNG conserva píxeles y la superficie óptica alfa es de 8 bits; no se promete
suavidad infinita al ampliar. **Hipótesis:** la mejora visual satisface la referencia
del usuario, pendiente de su revisión.

[Pruebas, artefactos, medición y pendientes](../devlog/glass-quality-2026-10-08.md).
La referencia de API es [setImageSampler](https://api.flutter.dev/flutter/dart-ui/FragmentShader/setImageSampler.html).
