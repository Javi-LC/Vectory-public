# ADR 0019 — Compatibilidad del cristal documental experimental

Fecha: 2026-11-11  
Estado: Aceptado para compatibilidad y aislamiento experimental; no habilita su creación en la UI de producción.

## Contexto

La integración parcial elevó el documento de v7 a v8 y añadió cristal al modelo,
codec, controlador y PNG, pero no conectó un renderer al viewport ni cerró las
pruebas. Volver a v7 o eliminar propiedades podría perder documentos ya creados.
Completar la UI de efectos ahora desplazaría imágenes, texto e integridad del
trabajo, prioridades del roadmap. Los ADR 0016–0018 conservan su alcance de Lab.

## Decisión

Conservar JSON v8 y leer v1–v7 sin inventar cristal. El material es intención
Dart pura opcional en rectángulos, primitivas y texto; se rechaza en grupos o en
versiones anteriores. Conserva el relleno y bordes originales. Los valores fuera
de rango y las versiones futuras se rechazan explícitamente.

El editor puede abrir y representar documentos v8 existentes. Cada viewport es
dueño de su renderer y lo libera al cambiar de sesión o desmontarse. El renderer
compone sólo hojas visibles en orden documental: cada cristal captura el prefijo
anterior, sin selección, guías, UI ni capas posteriores. Los grupos conservan la
semántica actual de coordenadas del documento. El alfa del relleno controla la
opacidad global; la variación de alfa de paradas de gradiente no define una
transmisión óptica espacial en este incremento.

PNG usa renderer y caché propios, demanda a doble resolución por eje y reducción
bilineal. SVG rechaza cristal con indicación de usar PNG. No sustituye el material
por un sólido ni rasteriza silenciosamente una exportación vectorial.

La cuantización de demanda del fondo se aplica una vez. Una referencia fría y
pruebas de bytes/caché verifican que la doble cuantización previa no aumente el
área por redondeo. Se descartan materiales fuera del artboard o de opacidad cero
antes de reservar sus derivados; no es todavía culling por viewport.

Se mantienen los límites de interacción de 48 MiB de derivados, superficie óptica
de 4 MiB/2048 por lado y fondo de 16 MiB por imagen. Exportación: caché de 128 MiB,
superficie de 16 MiB/4096 por lado y fondo de 48 MiB/8192 por lado. El presupuesto
PNG de 32 millones de píxeles también se aplica al buffer supersampleado. En el
máximo nominal, caché y buffers finales suman hasta 288 MiB, además del viewport;
no incluye pictures, scratch de filtros, codec ni driver y **no es una cota RSS**.

El fallo de admisión descarta derivados y comunica imposibilidad de preview;
PNG falla explícitamente. Un fallo al cargar el shader no impide abrir documentos
ordinarios: se avisa y se conservan las propiedades del material.

## Alternativas

- Revertir formato/material: arriesga pérdida de intención v8 y rompe compatibilidad.
- Completar inspector de cristal y declararlo función estable: carece de campaña
  física Android/Windows y aumenta el alcance antes de cerrar el editor útil.
- Conservar compatibilidad con pruebas y mantener creación experimental: permite
  estabilizar sin eliminar datos ni prometer rendimiento no medido.

## Evidencia y seguimiento

Pruebas de v1–v8, historial/cancelación, grupos y prefijos, alfa/huecos, movimiento,
PNG, SVG y admisión/liberación. [Validación F0](../devlog/f0-stabilization-2026-11-11.md).

La compilación de escena/prefijos sigue siendo síncrona. Faltan campañas físicas
de entrada, memoria sostenida, energía y frame pacing en ambas plataformas. Abrir
v8 no equivale a activar el panel experimental ni a cumplir 60/120 FPS. Un nuevo
incremento y evidencia correspondiente deben preceder a su creación en producción.
