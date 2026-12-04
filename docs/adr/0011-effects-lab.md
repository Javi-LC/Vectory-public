# ADR 0011 — Effects Lab independiente con módulos compartidos

Fecha: 2026-10-08  
Estado: Aceptado para el entorno de trabajo. El contrato de sombras sigue siendo
experimental hasta su integración en documento/exportación de producción.

## Contexto y alternativas

El usuario pide iterar efectos complejos fuera de la aplicación principal.
El UI Lab existente conserva prototipos copiados, cuyo traslado exige adaptación.
Se comparan: otro prototipo duplicado (rápido pero diverge), extraer todo el editor
a paquetes (coste transversal prematuro), y un ejecutable pequeño que importa
módulos concretos de la aplicación mediante dependencia path.

## Decisión

labs/vectory_effects_lab es una aplicación Flutter Android/Windows con runner,
assets manifest, sesión y build propios. Importa la superficie explícita
apps/vectory/lib/vectory_effects_lab.dart. Las implementaciones de modelo,
pintura y panel de sombra viven junto a sus capas correspondientes en Vectory.
No importa main/Home/EditorScreen ni depende de fixtures históricos. Los assets
son los originales del paquete Vectory; un adaptador resuelve su prefijo.

Se evita un framework de plugins o una extracción masiva. El grafo es Lab → módulos
compartidos → núcleo; nunca producción → Lab. Cambiar esos módulos recarga el
Lab con hot reload en debug. La integración posterior usa exactamente el mismo
código, añadiendo los adaptadores de controlador, formato y exportación.

El modelo OuterShadow es Dart puro, con color/gradiente, X/Y ±200, blur 0–128,
spread −64–128, visibilidad y Letras/Cuadro. El panel reutiliza controles, selector
y biblioteca existentes, con callbacks del host. Hasta 16 sombras por objeto;
cambios de sesión se cancelan o confirman como una sola acción, con undo/redo.
La biblioteca es local a la sesión, sin acceso al catálogo de producción.

Los ajustes experimentales usan effectsLabVersion=1 y SavedFill; copiar/pegar
valida versión, identidades, listas y números antes de mutar. No se introduce
otro formato de proyecto. JSON v7 ni el inspector principal activan sombras.

## Ruta de pintura y presupuesto

La silueta fuente (incluidos huecos de letras) genera una máscara vectorial.
Las sombras se pintan detrás del relleno/bordes con MaskFilter.blur; el valor
visible es radio convertido a sigma mediante Shadow.convertRadiusToSigma.
Cero usa pintura dura sin filtro. No hay saveLayer explícito global ni caché
raster. Los bordes se pintan con el renderer existente pero no amplían la
silueta de la sombra en este primer módulo.

Spread aproxima métricas a 0,25 unidades, máximo 8192 muestras por contorno y
32768 por máscara, y usa offsets Clipper ya presentes en Vectory. Es un límite
experimental de fidelidad; no garantiza precisión tipográfica ilimitada.
El Lab retiene hasta 128 máscaras y 128 siluetas, con invalidación por nodo/
configuración. Una ruta sin retención permite comprobar píxeles y coste CPU.

Escenas: texto, rectángulo, círculo, estrella, bordes combinados y 64 objetos.
Comparación sin efectos, fondos, zoom, animación opcional, PNG sin overlays,
frame timings y contadores permiten investigar. No prometen FPS desde debug.
La animación comienza apagada; perfilado release/profile y hardware siguen
siendo puertas independientes de la calidad visual.

## Verificación y siguiente integración

Pruebas de parámetros, transacción, ajustes, píxeles y escritorio/móvil;
análisis, capturas, datos CPU y compilaciones se registran en el devlog.
Sombras interiores y otros efectos se desarrollarán después en el mismo Lab.
Antes de activar sombras en producción: modelo/codec/migración, historial real,
restricciones de selección, exportadores y presupuestos de efectos.

## Fuentes

- [Hot reload](https://docs.flutter.dev/tools/hot-reload): sólo debug.
- [MaskFilter.blur](https://api.flutter.dev/flutter/dart-ui/MaskFilter/MaskFilter.blur.html):
  sigma gaussiana y coste del filtro.
- [Investigación previa](../research/flutter-android-hybrid-effects-2026-09-20.md):
  coste raster y necesidad de medir superficies reales.
