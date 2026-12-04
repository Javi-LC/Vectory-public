# Técnicas de rendimiento en editores visuales y aplicación a Vectory

Fecha: 2026-09-19

Estado: **investigación; no selecciona tecnología ni arquitectura definitiva**

## Pregunta

¿Qué patrones de rendimiento documentan públicamente editores y motores gráficos
maduros como Figma, Canva, Rive, Flutter/Impeller y Skia, y cuáles merecen ser
validados en Vectory antes de decidir si Flutter es suficiente o si hace falta
una ruta de renderizado especializada?

## Contexto de Vectory

Las campañas actuales ya permiten acotar el problema:

- La geometría vectorial base no aparece como cuello de botella dominante.
- En POCO X6 Pro, Flutter mantiene pipeline p95 de 5,094 ms en geometría y
  6,295 ms con texto/imágenes cacheados a 120 Hz.
- En Realme 5 Pro, la misma transición lleva pipeline p95 de 9,768 ms a
  19,634 ms y agota el presupuesto interno de 16,67 ms.
- Las ablaciones Windows mostraron que recalcular layout de texto por frame era
  muy caro y que retirar blur/saveLayer reducía aproximadamente a la mitad el
  raster p95 de aquella escena.

Estos resultados sugieren investigar primero cuánto trabajo se evita por frame,
no solo cuánto tarda el renderer en procesar una escena completa.

## Evidencia externa

### 1. Figma: cálculo incremental, dependencias y caché

Figma documenta que reconstruyó el panel de capas porque calculaba datos para
muchos nodos que no eran visibles y recalculaba demasiado ante cualquier
cambio. La nueva arquitectura separa una pasada estructural de los datos caros,
calcula estos últimos solo para las filas visibles y reutiliza propiedades
derivadas mediante un grafo de dependencias. Figma reporta mejoras del 30-50 %
en algunas interacciones de archivos grandes.

También ha descrito una arquitectura reactiva para instancias de componentes
donde las propiedades derivadas conocen sus dependencias y solo se invalidan
cuando cambia algo que realmente las afecta.

**Aplicación hipotética a Vectory:** el modelo de documento debería permitir
invalidación granular de transform, bounds, layout de texto, cachés y región
visible. Mover un objeto no debería provocar trabajo proporcional al número
total de nodos si la mayoría son independientes.

### 2. Figma: convertir trabajo frecuente O(n) en O(1)

En el sistema de comentarios de Figma, cada cambio de viewport reposicionaba
cada pin individualmente, una operación O(n). La solución fue mantener los pins
estáticos dentro de un contenedor y transformar el contenedor una sola vez al
hacer pan/zoom.

**Aplicación hipotética:** pan y zoom deben medirse como operaciones de cámara.
Hay que comprobar si Vectory reconstruye o recalcula trabajo por objeto que
podría mantenerse retenido y transformarse de forma agregada.

### 3. Figma/WebGPU: batching y reducción de overhead CPU-GPU

En su migración a WebGPU, Figma describe oportunidades como agrupar uploads,
reutilizar grupos de recursos, reducir cambios de estado y organizar draws en
passes. La lección transferible no es usar WebGPU, sino minimizar trabajo fijo
por objeto y transferencias repetidas.

**Aplicación hipotética:** si Vectory llega a una ruta especializada, batching y
buffers reutilizables deben medirse antes de microoptimizar geometría.

### 4. Canva: procesamiento incremental del input

Canva documenta que su herramienta de dibujo sufría porque recalculaba el stroke
completo al añadir cada nuevo punto. Segmentó los strokes para limitar el
trabajo repetido y, en móvil, añadió un overlay nativo que captura y bufferiza
input aunque la VM principal esté ocupada.

También aplica simplificación geométrica y técnicas para reducir la
representación almacenada de strokes.

**Aplicación hipotética:** stylus y freehand deberían desacoplar captura de input
y procesamiento geométrico. Un stroke largo no debería tener coste creciente
sin límite por cada punto nuevo.

### 5. Rive: representación híbrida vector/raster

Rive recomienda combinar vector y raster según el contenido. Señala que
ilustraciones estáticas muy detalladas pueden costar menos rasterizadas que
como miles de curvas Bézier y que una representación híbrida puede reducir
draw calls y carga en hardware limitado.

**Aplicación hipotética:** el documento puede seguir siendo vector-first aunque
su representación temporal para render no lo sea. Grupos estáticos complejos
podrían convertirse en cachés raster y volver a vector cuando se editan.

### 6. Rive: efectos diseñados para el dominio vectorial

Rive construyó un renderer propio y ha publicado un enfoque de feathering donde
el borde suave forma parte de la representación vectorial en lugar de depender
siempre de un postproceso raster convencional. Es una referencia de hasta dónde
puede llegar un motor especializado, no evidencia de que Vectory deba construir
uno ahora.

**Aplicación hipotética:** si blur, glow o sombras se convierten en un límite
estructural reproducible, entonces sí tendría sentido comparar algoritmos o un
backend especializado para esos efectos concretos.

### 7. Skia: shaping de texto como fase separada y reutilizable

La documentación de Skia trata el shaping como una fase compleja y
computacionalmente cara, separada del dibujo de glyphs, y propone reutilizar el
resultado procesado para renderizado y animación eficientes.

**Aplicación directa:** coincide con la ablación de Vectory. El layout/shaping de
texto debe invalidarse por cambios de contenido, fuente, estilo o restricciones,
no por cada repaint.

### 8. Flutter/Impeller: previsibilidad y cuidado con capas offscreen

Impeller precompila shaders, prepara estados de pipeline, mantiene cachés
explícitas y puede repartir trabajo de un frame entre varios threads. Flutter
también documenta saveLayer como una operación cara, especialmente en GPU
móvil, porque crea buffers offscreen y puede introducir cambios de render
target. Recomienda revisar clipping, opacity, shadows, filtros y cachés raster.

**Aplicación directa:** antes de atribuir un límite a Flutter, Vectory debe
perfilar cuántas capas offscreen produce su escena real y experimentar con
caché/invalidation y calidad adaptativa de efectos.

## Patrón común

La coincidencia principal entre estas fuentes es:

> La mayor optimización suele ser evitar trabajo, no ejecutar el mismo trabajo
> completo un poco más rápido.

Para Vectory esto se traduce en cinco líneas prioritarias:

1. invalidación granular y propiedades derivadas;
2. culling/virtualización del conjunto visible;
3. caché de texto, geometría y representaciones raster temporales;
4. batching y reutilización de recursos;
5. priorización de la interacción y calidad adaptativa durante gestos.

Ninguna de ellas se adopta todavía como arquitectura definitiva.

## Hipótesis que deben probarse

### H1 - El coste futuro depende más de nodos afectados que de nodos totales

Una edición localizada debería tener un coste cercano al número de nodos
afectados/visibles, no al tamaño completo del documento.

### H2 - Pan/zoom puede evitar gran parte de la reconstrucción

Cambiar solo la cámara debería reutilizar geometría, texto y grupos estáticos
si sus contenidos no cambian.

### H3 - El texto/raster del Realme puede reducirse sin cambiar de engine

El pipeline p95 de 19,634 ms en cached_text_no_effects debe descomponerse en
texto, imágenes, clipping, composición e invalidación antes de declararlo un
límite estructural de Flutter.

### H4 - Los efectos deben tener una política interactiva

La calidad de preview durante drag/pan/zoom puede ser distinta de la fidelidad
en reposo o exportación, siempre que no introduzca artefactos perceptibles o
cambios de contenido.

### H5 - Un backend especializado solo se justifica ante un límite reproducible

Rust/Vello u otra ruta especializada debe seguir siendo referencia hasta que
Flutter incumpla una puerta importante después de optimizaciones razonables y
exista evidencia de que la alternativa resuelve ese mismo caso.

## Siguientes pasos recomendados

### P0 - Automatizar las campañas

Separar preparación, ejecución y análisis:

- runner autónomo Windows/Android;
- salida JSON/CSV por proceso;
- metadatos de dispositivo, frecuencia, temperatura y configuración;
- validación automática de campañas;
- resumen estadístico local;
- ejecución sin mantener un agente esperando.

Esto reduce coste operativo y mejora reproducibilidad.

### P1 - Crear benchmark incremental_edit

Fixture inicialmente grande, por ejemplo 5.000 nodos, con un único objeto
modificado por frame. Además de frame times, registrar:

- nodos visitados;
- nodos invalidados;
- nodos recalculados;
- layouts de texto ejecutados;
- paths reconstruidos;
- objetos enviados a paint;
- objetos visibles;
- regiones o tiles invalidados, si existen.

Objetivo: descubrir si una edición localizada escala con el documento completo.

### P2 - Ablación específica del Realme 5 Pro

Mantener el mismo dispositivo y comparar al menos:

- geometría;
- geometría + texto;
- geometría + imágenes;
- geometría + texto + imágenes;
- escalas de 50/100/200/500 elementos cuando sean comparables.

Objetivo: explicar el salto de 9,768 a 19,634 ms de pipeline p95 antes de añadir
efectos.

### P3 - Medir culling e invalidación

Construir una escena grande donde solo una fracción sea visible. Comparar:

- documento completo;
- culling por viewport;
- actualización de cámara;
- edición de un objeto visible;
- edición de un objeto fuera del viewport.

El benchmark debe demostrar cuánto trabajo deja de ejecutarse, no solo FPS.

### P4 - Probar caché retenida/raster de grupos estáticos

Seleccionar grupos complejos que no cambian durante interacción y comparar
render vectorial completo frente a una representación cacheada. Medir tiempo,
memoria y coste de invalidación para evitar optimizaciones que solo intercambien
jank por consumo excesivo de GPU.

### P5 - Efectos y calidad adaptativa

Solo después de tener una base incremental razonable:

- blur;
- shadows;
- clips complejos;
- opacity/grupos;
- saveLayer implícitos/explicitos;
- calidad completa en reposo;
- versión interactiva durante drag/pan/zoom.

### P6 - Entrada de alta frecuencia

Cuando exista freehand/stylus real, medir captura, buffering, smoothing y
segmentación de strokes por separado del render.

## Criterio para una futura decisión tecnológica

No seleccionar un engine por una cifra aislada. La decisión debería exigir una
matriz que incluya:

- 60 Hz en hardware suelo;
- 120 Hz donde sea objetivo razonable;
- p95/p99 y rachas de stutter;
- documentos densos e interacción localizada;
- efectos;
- texto real y edición;
- memoria/energía;
- input;
- complejidad de implementación y mantenimiento.

El resultado deseable no es demostrar que un motor es universalmente más
rápido, sino conocer qué arquitectura permite que Vectory haga el mínimo trabajo
necesario por frame con margen suficiente en sus plataformas objetivo.

## Fuentes primarias

- Figma, “Improving performance in the layers panel”, 2026:
  https://www.figma.com/blog/improving-performance-in-the-layers-panel/
- Figma, “How we rebuilt the foundations of component instances”, 2026:
  https://www.figma.com/blog/how-we-rebuilt-the-foundations-of-component-instances/
- Figma, “React at 60fps: improving scrolling comments in Figma”, 2020:
  https://www.figma.com/blog/improving-scrolling-comments-in-figma/
- Figma, “Figma rendering: Powered by WebGPU”, 2025:
  https://www.figma.com/blog/figma-rendering-powered-by-webgpu/
- Canva Engineering, “Behind the draw”, 2024:
  https://www.canva.dev/blog/engineering/behind-the-draw/
- Rive, “Rive Renderer — now open source and available on all platforms”, 2024:
  https://rive.app/blog/rive-renderer-now-open-source-and-available-on-all-platforms
- Rive, “Vector, raster, or both?”, 2025:
  https://www.rive.app/blog/vector-raster-or-both
- Rive, “Reinventing feathering for the Vectorian era”, 2025:
  https://www.rive.app/blog/how-rive-reinvented-feathering-for-the-vectorian-era
- Flutter, “Impeller rendering engine”:
  https://docs.flutter.dev/perf/impeller
- Flutter, “Performance best practices”:
  https://docs.flutter.dev/perf/best-practices
- Flutter, “Flutter performance profiling”:
  https://docs.flutter.dev/perf/ui-performance
- Skia, “Text API Overview”:
  https://docs.skia.org/docs/dev/design/text_overview/

## Limitaciones

- Las cifras publicadas por cada empresa corresponden a sus propios productos y
  no predicen directamente el rendimiento de Vectory.
- Algunos detalles de implementación son propietarios; este documento solo
  recoge información publicada por las fuentes citadas.
- Las recomendaciones son hipótesis de ingeniería. Deben validarse con
  benchmarks reproducibles antes de convertirse en ADR o código de producción.
