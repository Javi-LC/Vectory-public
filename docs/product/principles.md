# Principios de producto

Estos principios resuelven conflictos cuando varias soluciones parecen válidas.

## 1. Fluidez antes que ornamentación

Una superficie translúcida, una sombra o una animación se elimina o simplifica si amenaza la estabilidad del frame. El estilo sirve al trabajo; no compite con él.

## 2. Edición directa primero

El usuario debe poder actuar sobre el lienzo y obtener respuesta inmediata. Los paneles complementan la manipulación directa con precisión numérica y propiedades avanzadas.

## 3. Vector-first, no vector-only

Texto, formas, trazos y transformaciones mantienen estructura vectorial. Las imágenes raster pueden formar parte del documento, pero no definen su modelo. Los efectos pueden usar buffers raster internos sin convertir destructivamente los objetos fuente.

## 4. Complejidad progresiva

La ruta común debe ser obvia; los controles avanzados aparecen al necesitarlos. No se oculta potencia, pero tampoco se muestra toda a la vez.

## 5. Un modelo mental, dos interfaces adaptadas

Android y Windows comparten documento, términos, iconos y reglas de interacción. La distribución, densidad, accesos rápidos y uso de hover se adaptan a cada plataforma.

## 6. Experimentar debe ser seguro

Deshacer/rehacer, guardado confiable, previsualización y operaciones no destructivas permiten probar sin miedo. La herramienta debe explicar pérdidas de fidelidad antes de exportar o importar.

## 7. Presupuestos explícitos

Tiempo de frame, memoria, latencia de entrada, tamaño y batería tienen presupuestos. Una función que no cabe debe degradarse, diferirse, limitarse o replantearse.

## 8. Medir en escenas reales

Las demos vacías no validan el motor. Se mide con texto, imágenes, transparencias, efectos, selección múltiple, zoom y documentos grandes.

## 9. El formato pertenece al producto

El documento no depende de widgets, controles o tipos de un framework. Debe poder migrarse y renderizarse mediante implementaciones futuras.

## 10. Honestidad sobre el estado

La interfaz muestra cuándo está guardando, exportando, usando una previsualización reducida o aproximando un efecto. Nunca finge precisión o finalización.

