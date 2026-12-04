# Roadmap hacia la primera versión útil

Revisión: 2026-11-25. Estado: **en ejecución**, sin fechas comprometidas.
Fuente de evidencia: [revisión del estado](../devlog/state-review-2026-11-10.md).
El [roadmap anterior](history-through-2026-10-08.md) se conserva como historia;
las fases y prioridades vigentes se describen aquí. No cambia los ADR aceptados.

## Punto de partida

La puerta tecnológica inicial está cerrada por ADR 0006. Hay un editor funcional
con Home, sesiones por pestaña, formas, texto básico, capas/grupos, transformación,
snapping, historial, persistencia recuperable, rellenos, biblioteca y bordes.
Esto no cierra una versión útil: faltan imágenes, tipografía suficiente,
multiselección, intercambio de archivos y validación del flujo en hardware real.

Sombras avanzadas pertenecen a Effects Lab. Cristal tiene una integración parcial
modelo/codec/controlador/render/PNG en el editor, con JSON v8, sin panel de creación conectado
en el inspector. La estabilización añade cobertura y representación del material
ya guardado; su creación sigue experimental ([ADR 0019](../adr/0019-experimental-glass-document-compatibility.md)).
Los resultados históricos de benchmarks no acreditan el rendimiento del editor actual.

## Qué significa «versión útil»

**Propuesta de aceptación:** una persona puede crear una miniatura 1280×720,
un cartel 1080×1350 y una composición vectorial sencilla en Android y Windows:
importar una imagen, añadir texto y formas, organizar y transformar varios objetos,
volver a abrir el proyecto conservando recursos/editabilidad y entregar un PNG
con tamaño y destino elegidos. El subconjunto SVG se documenta y cualquier efecto
no representable se advierte antes de exportar.

La primera versión útil se alcanza al cerrar F0–F5. La beta de distribución es F6.
No se exige paridad con una suite profesional. Trazos simples y sombra/blur básico
acotado forman parte del alcance; paths avanzados, booleanas y cristal no bloquean
este hito. El alcance completo de referencia permanece en [producto](../product/scope.md).

## F0 — Recuperar una base verificable

Estado: **activa**. Arranque/cierre seguros, cobertura v8 y
aislamiento del cristal implementados; análisis limpio, 373 pruebas del editor,
76 del Lab y builds Windows/APK correctos; [validación y pendientes](../devlog/f0-stabilization-2026-11-11.md).
La puerta física Android/Windows permanece abierta.

Prioridad: inmediata. Presupuestos: integridad, compatibilidad y memoria de efectos.

- Inventariar cambios reales frente a HEAD, separando CRLF de cambios semánticos;
  preservar archivos sin seguimiento y material privado. No integrar/publicar la rama.
- Reproducir analyze y suite completa; corregir fallos antes de ampliar funciones.
- Resolver explícitamente el estado del cristal: completar como incremento aislado
  o mantenerlo experimental sin comprometer documentos v8 ya creados. No rebajar
  versiones ni eliminar datos silenciosamente.
- Si continúa: pruebas v1–v8, round-trip, valores inválidos, undo/redo/cancelación,
  múltiples capas/grupos, PNG, rechazo SVG y liberación/admisión de cachés;
  ADR nuevo antes de declarar su activación en producción.
- Compilar Windows y APK y comprobar arranque, edición, guardar/reabrir y exportar.

**Salida:** análisis sin incidencias, suite aprobada con resultados registrados,
builds reproducibles y smoke real de ambas plataformas. Los límites de hardware
pendientes se registran como pendientes; no se declara la fase cerrada sin evidencia.

## F1 — Proyectos seguros y transportables

Estado: **primer incremento implementado y validado automáticamente**. Análisis
limpio, 435 pruebas y builds Windows/APK correctos. Borradores automáticos separados
del guardado manual, recuperación de proyectos y estado/reintento implementados.
[Contrato](../adr/0020-local-document-recovery-journal.md),
[evidencia](../devlog/f1-autosave-2026-11-11.md). F0 conserva sus puertas físicas pendientes.

Depende de F0. Presupuestos: I/O, latencia de edición, espacio y recuperación.

- Apertura/guardado mediante el sistema, con cancelación y errores comprensibles.
- Completar el intercambio de archivos del proyecto. El primer formato portable
  de recursos usa JSON v9; un contenedor binario queda para una decisión futura.
  [ADR 0021](../adr/0021-embedded-images-and-textures.md).
- Autosave de contenido con política explícita de intervalo/recuperación/retención;
  distinguirlo del guardado automático del catálogo de Home.
- Recuperación tras interrupción, corrupción o fallo de escritura; conservar el
  último guardado válido. Proteger cambios de todas las pestañas al cerrar.

**Salida:** crear/editar/guardar/cerrar/reabrir, mover el proyecto entre Windows y
Android y recuperar la última copia prevista por la política de autosave;
pruebas de interrupción y error de escritura sin sobrescribir la copia válida.

## F2 — Imágenes como recursos del documento

Estado: primer incremento implementado con imágenes incrustadas y texturas.
Las texturas tienen capas con opacidad, ajuste al objeto y mosaico con escala.
Quedan el recorte editable y la transferencia de proyectos entre plataformas.
Presupuestos: decodificación, memoria, tamaño de proyecto y exportación.

- Importar imágenes desde archivos, pegarlas desde el portapapeles o arrastrarlas
  y soltarlas sobre el editor. Incorporar el recurso al proyecto con identidad
  estable y metadatos de integridad; límites de bytes, dimensiones y píxeles.
- Nodo imagen con transformación, opacidad, orden, ocultación/bloqueo e historial;
  recorte no destructivo y ajuste al marco en un subconjunto explícito.
- Usar imágenes como textura en cualquier propiedad que admita color, incluidos
  los rellenos de formas y texto y los bordes. Conservar la textura al reabrir
  el proyecto y al exportar a PNG.
- Caché acotada, carga fuera de la interacción y estado de recurso ausente/dañado.
- Incluir imagen en PNG y definir su representación o rechazo explícito en SVG.

**Salida:** una miniatura con una foto y texturas en texto y bordes se guarda,
se transporta y se reabre sin depender de los archivos originales. Se verifican
las tres vías de importación, deshacer recorte/transformación y la coincidencia
del PNG con el lienzo. Medir importación, memoria y exportación con recursos
dentro del límite.

## F3 — Texto y composición cotidiana

Depende de F2 para el flujo completo; el diseño del modelo puede prepararse antes.
Presupuestos: layout de texto, latencia de entrada e historial.

Estado: enlace de tamaño en el lienzo, límites con bordes, rueda en campos
numéricos y agrupación de capas hermanas con Ctrl + clic implementados.
El lienzo permite mover, borrar y copiar/pegar selecciones y grupos entre
pestañas mediante atajos o menú contextual.
El [inspector unificado](../ux/editor-panels.md#inspector) comparte la
transformación y las propiedades visuales entre cuatro modos de lienzo.
La alineación y la distribución de selecciones tienen un comando reversible.

- Primer incremento de [formato de bloque](../adr/0023-formatted-text-blocks.md)
  implementado con Inter variable, composición multilínea, caja fija, listas,
  formato reversible, copia de estilo, búsqueda y reemplazo en la mesa activa
  y PNG. La exportación SVG de la caja,
  la edición por rangos y la validación del IME en Android físico siguen
  pendientes.
- Añadir una biblioteca de fuentes y otra de estilos, con estilos vinculados.
  Ampliar la caja con autoajuste y columnas. Incorporar revisión lingüística,
  texto sobre curvas y conversión del texto compuesto en geometría.
- Fuentes incorporadas con licencia o sustitución visible si faltan; evitar
  sustituciones permanentes silenciosas. Comparar apariencia Android/Windows.
- Multiselección por teclado y táctil, marco de selección, transformar/duplicar/
  borrar/agrupar varios objetos y distribuirlos con un solo comando semántico.
  En Windows, Ctrl + clic en Capas añade o quita objetos de la selección y
  permite agruparlos directamente desde el panel.
- Las formas nuevas tienen el enlace de tamaño desactivado. Al activarlo,
  redimensionar mediante los tiradores del lienzo mantiene la relación de aspecto.
- El borde amplía el área interactiva y los límites usados para alinear,
  distribuir y ajustar a guías en la medida en que sobresale de la figura.
- Hacer clic en un campo numérico y girar la rueda del ratón aumenta o disminuye
  su valor mientras conserva el foco.
- Trazos simples editables con relleno/borde dentro de un subconjunto documentado;
  no requiere editor avanzado de nodos ni booleanas.

**Salida:** cartel con titular/subtítulo, imagen y formas; seleccionar tres objetos,
alinear/distribuir/agrupar y deshacer recupera geometría y orden exactos. Verificar
en el lienzo el redimensionado con el enlace activado y desactivado y la
alineación de dos objetos con distinto grosor de borde. Texto multilínea,
acentos y entrada móvil se conservan al reabrir y exportar.

## F4 — Acabado y entrega predecible

Depende de F3. Presupuestos: área de filtros, buffers de exportación y latencia.

- Sombra tradicional y blur acotados con preview cancelable, codec, historial y
  PNG; adoptar límites medidos. Las variantes Suelo/Pared y cristal son posteriores.
- Presets y edición del tamaño de lienzo; exportación con escala/dimensiones,
  transparencia, progreso, errores y límites antes de reservar buffers.
- Elegir destino Windows y guardar/compartir mediante Android. Exponer ubicación
  real y recuperación si el destino falla.
- Tabla de compatibilidad SVG para texto, bordes, imágenes y efectos; rechazo o
  aproximación consentida, sin pérdidas silenciosas.

**Salida:** entregar los tres proyectos de aceptación a tamaños conocidos,
comprobar dimensiones/alfa de los PNG y abrirlos fuera de Vectory. SVG conserva
el subconjunto declarado y explica las incompatibilidades antes de exportar.

## F5 — Validar la primera versión útil

Depende de F1–F4. Presupuestos: frame, memoria, latencia, batería y accesibilidad.

- Suite de documentos de regresión, migraciones y comparación visual entre
  plataformas; sesiones sostenidas de edición/undo/guardar/exportar.
- Validar teclado/foco, lector de pantalla, contraste, texto ampliado, reducción
  de movimiento, objetivos táctiles e IME sin ocultar la edición.
- Fijar hardware suelo, escenas y build; medir el editor real S1/S2 y efectos
  soportados, incluidos paneles, imágenes y texto. S3 caracteriza límites;
  S6 no es una promesa de producto.
- Proponer como puerta 60 Hz: ≥99 % de frames dentro de 16,67 ms tras warm-up,
  sin bloqueos habituales >50 ms y memoria explicada durante ≥10 minutos;
  ratificar el presupuesto por dispositivo antes de aplicarlo como contrato.
  120 Hz es objetivo adicional medido en hardware capaz, nunca inferido del build.
- Propuesta de piloto: tres personas nuevas completan las tres tareas sin ayuda;
  registrar bloqueos, corregirlos y repetir las tareas afectadas.

**Salida / primera versión útil:** matriz Android/Windows con tareas completas,
recursos conservados, exportaciones correctas, cero defectos conocidos que pierdan
trabajo y puertas funcionales, de accesibilidad y rendimiento aprobadas dentro
del alcance declarado. Registrar dispositivo, SO, commit o snapshot reproducible,
build, escena, procedimiento y trazas. Los resultados pendientes impiden cerrar
esta fase, aunque haya una preview instalable.

## F6 — Beta distribuible

Depende de F5. Presupuestos: tamaño, compatibilidad, instalación y soporte.

- Paquetes Windows/Android, firma y actualización probadas preservando datos.
- Política de versiones y compatibilidad; recuperación y diagnóstico exportable.
- Licencias/atribuciones, privacidad y guía breve; plantillas propias pequeñas
  sólo si facilitan las tareas ya validadas.
- Matriz ampliada de hardware y validación de instalación limpia/actualización.

**Salida:** otra persona instala, completa el flujo, actualiza y conserva sus
proyectos; versión, limitaciones y canal de incidencias identificables.

## Después del hito

Cristal y sombras de estudio en producción, clipping/máscaras avanzados, paths y
booleanas, componentes, bibliotecas de plantillas, temas instalables, sincronización,
plugins, colaboración y animación se evalúan por separado. Su presencia en un Lab
no les da prioridad sobre integridad, imágenes, texto o entrega.

## Cómo ejecutar

Una fase se cierra por evidencia, no por número de controles. Implementar porciones
verticales: modelo/validación → comandos/historial → persistencia → renderer/UI →
exportación → pruebas y medición Android/Windows. Cada cambio de formato o decisión
transversal requiere ADR; cada cierre actualiza roadmap y devlog. No se asignan
fechas hasta reproducir F0 y dimensionar F1/F2. La siguiente acción es estabilizar
el árbol actual y ejecutar el primer ciclo completo de proyecto.
