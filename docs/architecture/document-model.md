# Modelo de documento

## Objetivos

- Preservar editabilidad y precisión vectorial.
- Ser independiente del framework y del backend gráfico.
- Permitir migraciones, historial, autoguardado e inspección.
- Evaluarse incrementalmente para documentos grandes.
- Ser determinista dentro de tolerancias numéricas documentadas.

## Estructura conceptual

```text
Document
├─ metadata / formatVersion / units
├─ artboards[]
├─ root children[]
│  ├─ Group
│  ├─ Shape / Path
│  ├─ Text
│  ├─ Image
│  └─ future node types
├─ resources
└─ optional application state
```

Cada nodo tiene `id` estable, `type`, transformación local, visibilidad, bloqueo, opacidad, nombre, orden y propiedades específicas. Los valores derivados no se serializan salvo como caché descartable.

## Separaciones importantes

- **Documento:** intención persistente del usuario.
- **Escena evaluada:** geometría y estilos resueltos para un instante.
- **Estado de sesión:** selección, herramienta, viewport, hover y gesto activo.
- **Caché:** aceleración reconstruible sin autoridad semántica.

## Coordenadas y precisión

- Espacio de documento independiente de píxeles físicos.
- Transformaciones afines componibles; origen y convención se fijarán mediante ADR.
- El zoom pertenece al viewport, no modifica geometría.
- Los redondeos se aplican sólo donde el formato de salida lo requiera.
- Se deben probar escenas con coordenadas grandes, escalas extremas y rotaciones anidadas.

## Texto

El texto conserva contenido, rangos de estilo, propiedades de párrafo, referencia de fuente y comportamiento de caja. El layout visual derivado puede variar por motor y debe tratarse como riesgo explícito. Nunca se sustituye permanentemente una fuente ausente sin consentimiento.

## Recursos

Imágenes, fuentes incorporables y futuros recursos se identifican por ID y metadatos de integridad. El formato debe distinguir recursos embebidos, enlazados y ausentes. Las rutas absolutas locales no son portables.

## Historial

- Comandos semánticos, no snapshots completos por movimiento.
- Coalescencia de cambios durante gestos y escritura.
- Límite por memoria con puntos de control cuando sea necesario.
- Deshacer restaura documento; la selección puede ajustarse de forma predecible.
- Operaciones de migración no aparecen como acciones del usuario.

## Formato nativo: requisitos antes de elegir codificación

- Versión explícita y migraciones encadenables.
- Escritura atómica y detección de corrupción.
- Manifest inspeccionable y recursos empaquetados.
- Extensibilidad sin ignorar silenciosamente datos esenciales.
- Pruebas golden de round-trip.
- Límites de seguridad para tamaños, rutas y contenido no confiable.

JSON, binario, ZIP u otra representación siguen abiertos; el contrato lógico precede a la codificación.

## Prototipo ejecutable

El primer contrato verificable vive en
[`apps/vectory/lib/src/core/`](../../apps/vectory/lib/src/core/). Incluye un
documento con artboards ordenados, nodos rectángulo/texto, identidades estables,
revisión y comandos para mover, insertar o eliminar conservando el orden exacto
de capas en undo/redo. La edición de propiedades reemplaza nodos inmutables
mediante pares antes/después, por lo que geometría, color y texto comparten las
mismas garantías de historial. El codec JSON interno usa actualmente `formatVersion=8`; el incremento v4
añadió `ShapeNode` para elipse, triángulo y estrella, con geometría de primitivas
Dart pura compartida por hit-testing y exportadores. Conserva visibilidad y
bloqueo de v3, rotación y radios independientes por esquina. Lee v1/v2 con
capas visibles/desbloqueadas; v1 recibe ángulo cero y radio uniforme. Rechaza
versiones no admitidas, valores inválidos e identidades duplicadas.
V3 sigue siendo legible sin perder flags; un nombre de forma desconocido se
rechaza, nunca se sustituye por un rectángulo.

La visibilidad efectiva combina la del nodo y sus ancestros; el bloqueo se
hereda si cualquiera está bloqueado. Son restricciones derivadas, no cambios
en los flags de los hijos. El hit-testing ignora subárboles ocultos/bloqueados;
el render y PNG/SVG omiten los ocultos y conservan los bloqueados. Abrir v4 en
un ejecutable anterior falla explícitamente, evitando perder estos estados.

Este JSON es un formato interno de prototipo. No decide todavía el contenedor
nativo, recursos, migraciones ni política de compatibilidad pública.

El adaptador de archivos ya prueba el ciclo de fallo básico: escritura temporal
con `flush`, principal anterior conservado como respaldo y selección de la
revisión válida más reciente al abrir. Una recuperación repara después la copia
principal. Estas garantías pertenecen al almacenamiento local actual; no
equivalen todavía a una política pública de compatibilidad o migración.

La exportación consume un snapshot lógico sin modificar el documento. PNG usa
la misma rutina de pintura que el viewport, sin selección ni sombra exterior;
el codificador SVG es Dart puro y recorre los nodos en su orden persistido. El
subconjunto actual cubre fondo, rectángulos, elipses, triángulos, estrellas y
texto, y no convierte SVG en
una segunda fuente de verdad.

Las pestañas son sesiones independientes (`EditorWorkspace`): no reescriben un
único documento al cambiar de pestaña. Cada sesión conserva selección e historial;
su cámara es estado de presentación, fuera del JSON. Los archivos de proyectos
nuevos tienen identidad propia. Estos límites permiten añadir checkpoints más
adelante como una política de snapshots/retención por proyecto, sin convertir
zoom, paneles o hover en versiones del contenido. Esa política aún no existe.

## Rellenos v5

Los nodos de rectángulo, primitiva y texto admiten un gradiente opcional Dart puro.
Se leen v1–v4 sin alterar sus sólidos. Paradas, geometría, opacidad y exportación
se definen en [ADR 0007](../adr/0007-gradient-fills.md).

## Bordes v6

Rectángulos, primitivas y cuadros de texto admiten un borde opcional Dart puro,
con ancho uniforme/por lado, color, estilo y alineación. Conserva rellenos v5
y documentos v1–v5. Geometría, límites, opacidad y exportación se definen en
[ADR 0009](../adr/0009-node-borders.md).

## Bordes v7

Cada hoja admite una lista inmutable ordenada de hasta 32 bordes,
con relleno sólido/gradiente, estilo configurable y destino Letras/Cuadro en
texto. V6 migra a una entrada conservando Cuadro; v1–v5 mantienen ausencia.
El exterior se deriva de las entradas anteriores, nunca se persiste. El dominio
conserva texto editable y paths puros para contornos, patrones y exportación.
Contrato y límites: [ADR 0010](../adr/0010-stacked-borders-and-text-outlines.md).

## Compatibilidad experimental v8

V8 conserva material de cristal opcional en hojas y sigue leyendo v1–v7.
Su representación y PNG están aislados; crear cristal desde el inspector sigue
pendiente. Contrato, límites y decisión de compatibilidad:
[ADR 0019](../adr/0019-experimental-glass-document-compatibility.md).

## Imágenes y texturas v9

Los nodos de imagen, los rellenos de formas y texto y los bordes referencian
recursos deduplicados de la tabla del documento. La tabla guarda bytes y MIME,
sin rutas de origen ni tipos de Flutter. El lector conserva compatibilidad con
v1–v8. [ADR 0021](../adr/0021-embedded-images-and-textures.md).

## Capas de textura v10

Cada relleno o borde puede guardar varias referencias a imágenes, con modo
de ajuste, escala y opacidad por capa, y un color base opcional. El documento
mantiene la tabla de recursos de v9. [ADR 0022](../adr/0022-layered-image-textures.md).
