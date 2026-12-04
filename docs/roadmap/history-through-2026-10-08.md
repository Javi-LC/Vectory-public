# Roadmap

El roadmap está organizado por reducción de riesgo y flujos completos. Las fases no son fechas; cada una termina cuando cumple sus criterios de salida.

## Fase 0 — Definición y benchmark

Estado: **completada**. La puerta tecnológica se cerró mediante el
[ADR 0006](../adr/0006-flutter-initial-application-and-renderer.md) y el primer
contrato ejecutable de documento/comandos valida round-trip e historial.

Objetivo: cerrar las incógnitas que podrían invalidar el producto o la pila.

- Validar visión, público y flujo esencial.
- Definir fixtures y hardware objetivo.
- Construir benchmark de canvas, texto, entrada y efectos.
- Evaluar Flutter y al menos una referencia útil.
- Prototipar contrato de documento y comandos.
- Registrar la elección tecnológica mediante ADR o ampliar investigación.

Salida: resultados reproducibles, riesgos clasificados y estrategia tecnológica defendible.

## Fase 1 — Núcleo vertical

Estado: **activa**. El scaffold Android/Windows, viewport, selección, drag,
undo/redo, codec y persistencia local recuperable forman los primeros
incrementos. La creación/eliminación reversible y el primer panel responsive de
capas/inspector ya están operativos. El inspector modifica geometría, color y
texto mediante comandos reversibles. El formato sigue siendo interno; imágenes
y una experiencia de exportación más completa continúan pendientes. La mesa
activa ya produce PNG y un subconjunto SVG inicial.
El primer traslado del UI Lab añade snapping y guías durante el movimiento de
objetos reales. El segundo conecta tamaño, rotación y radios por esquina a
tiradores de selección, snapping y comandos reversibles, sin introducir estado
efímero en el documento persistido. El tercero adapta la estructura del editor:
capas redimensionables a la izquierda, inspector por secciones a la derecha y
herramientas contextuales en móvil, sin duplicar el estado del documento.
El cuarto sustituye la cabecera y el estado persistente heredados por una
barra compacta con la pestaña del documento activo, menú de acciones y marco
personalizado redimensionable en Windows. No representa aún varias pestañas ni
el explorador de proyectos del Lab.
El quinto adapta filas, campos e iconografía de capas/inspector y conecta
alineación al lienzo, nudges, proporción, opacidad y radios independientes a
comandos. La apariencia tiene tokens compartidos; el home, las pestañas
múltiples y los controles avanzados restantes continúan pendientes.
El sexto recupera la fidelidad del árbol del Lab (Inter, medidas, selección e
iconos) y conecta bloqueo/visibilidad con historial, guardado, grupos,
hit-testing, snapping y exportación. La selección múltiple sigue pendiente.

Objetivo: abrir, editar, guardar y exportar una composición pequeña de extremo a extremo.

- Documento versionado con forma, texto e imagen.
- Viewport, selección y transformaciones.
- Inspector mínimo y capas básicas. (primer incremento completado)
- Historial con coalescencia de gestos.
- Guardado atómico y recuperación inicial.
- Exportación PNG y subconjunto SVG. (primer incremento completado)
- Telemetría local de rendimiento para desarrollo.

Salida: flujo completo en Android y Windows con presupuesto medido.

El séptimo traslado corrige la fidelidad del inspector y los modos móviles del
Lab, añade cámara persistente independiente de paneles, selector de primitivas
y pestañas reales con guardado independiente. El octavo traslado se centra sólo
en el [Home](../ux/home-explorer.md): disposición aprobada, recientes, árbol y
carpetas, grid/list, filtro/orden, creación/importación en el desplegable y
papelera recuperable, con catálogo persistente separado. Siguen pendientes
los modelos de plantillas/componentes y el selector de archivos nativo. El
octavo incremento no modifica el panel de color.

El noveno traslado conecta el [selector de color sólido](../ux/color-picker.md)
del Lab a formas y texto: tono, saturación/brillo, alfa, HEX/RGB/HSL,
previsualización cancelable y un único paso de historial por confirmación.
Se abre como panel flotante a la izquierda del inspector, conservando cámara y
entrada del lienzo; el clic exterior confirma el color y ejecuta su acción.
La edición hexadecimal conserva el alfa existente salvo que se escriba ARGB
explícitamente. El siguiente bloque solicitado es gradientes; paletas guardadas,
bordes y sombras siguen pendientes.

## Fase 2 — Editor útil

Objetivo: cubrir composiciones reales de creadores.

- Tipografía y estilos esenciales.
- Grupos, snapping, guías, alineación y distribución. (movimiento, tamaño,
  rotación y radios integrados; selección múltiple, distribución automática y
  controles restantes pendientes)
- Gradientes, bordes, sombras y clipping dentro de límites.
- Presets y experiencia de exportación.
- Accesibilidad base, teclado y táctil refinados.
- Suite de documentos de regresión.

Salida: usuarios piloto completan tareas sin asistencia y los documentos sobreviven round-trip.

## Fase 3 — Profundidad y robustez

Objetivo: soportar documentos mayores y uso prolongado.

- Edición de paths/booleanas si la investigación lo valida.
- Cachés, culling e invalidación refinados.
- Gestión de fuentes y recursos ausentes.
- Migraciones, modo seguro y diagnóstico.
- Importación/exportación ampliada por subconjuntos explícitos.

Salida: estabilidad y degradación controlada en escenas densas.

## Fase 4 — Beta de producto

Objetivo: preparar distribución y aprendizaje real.

- Onboarding y plantillas iniciales.
- Packaging, actualización y crash reporting respetuoso.
- Rendimiento en matriz ampliada de hardware.
- Privacidad, licencias, atribuciones y documentación de usuario.
- Política de compatibilidad del formato.

Salida: criterios de beta, soporte y recuperación definidos.

## Horizonte, no compromiso

Sincronización, componentes, automatización, plugins, animación y colaboración se evaluarán después del núcleo. Cada uno requiere investigación y ADR propio; no debe influir prematuramente en el diseño actual.

## Regla de priorización

1. Riesgo de inviabilidad.
2. Integridad del documento y trabajo del usuario.
3. Flujo completo y medible.
4. Rendimiento y accesibilidad.
5. Profundidad de función.
6. Amplitud de catálogo.

## Incremento 2026-10-05: gradientes

Lineal, circular y angular conectados al panel flotante, historial, JSON v5 y PNG.
SVG admite lineal/circular; angular requiere PNG. Paletas, textura de imagen y
validación de FPS en hardware siguen pendientes. Véase
[selector](../ux/color-picker.md) y [ADR 0007](../adr/0007-gradient-fills.md).

## Incremento 2026-10-05: biblioteca de rellenos

Guardado de colores/gradientes completos, carpetas, recientes y reutilización
entre proyectos con persistencia local y undo propio.
[Biblioteca](../ux/fill-library.md), [ADR 0008](../adr/0008-fill-library.md).
Bordes, sombras, textura y validación física siguen pendientes.

## Incremento 2026-10-05: controles y menús compartidos

Medidas centralizadas y patrones reutilizables para campos, barras, presets
y acciones. Menús del editor y Home adoptan la fila común; gradientes adopta
la fila de propiedad con control a la derecha.
[Base de controles](../ux/editor-controls.md).

## Incremento 2026-10-05: bordes

Panel flotante con color, grosor uniforme/por lado, tres estilos y posición
interior/centrada/exterior; conectado a preview cancelable, historial, JSON v6,
PNG y SVG. [Bordes](../ux/borders.md), [ADR 0009](../adr/0009-node-borders.md).
Sombras, textura y validación física siguen pendientes.

## Incremento 2026-10-05: bordes apilados y letras

Lista de bordes, Letras/Cuadro, gradientes/biblioteca compartidos, edición
automática reversible, posición con iconos y configuración de patrones cerrados.
JSON v7 y geometría común Canvas/PNG/SVG.
[ADR 0010](../adr/0010-stacked-borders-and-text-outlines.md).
Sombras, textura y validación física de rendimiento siguen pendientes.

## Incremento 2026-10-08: Effects Lab

Entorno independiente para preparar efectos con módulos compartidos, hot reload,
escenas de prueba y sombras exteriores experimentales. Sombras aún no se activan
en documentos/inspector de producción. Integración, sombras interiores, texturas
y campañas de rendimiento permanecen pendientes.
[Lab](../../labs/vectory_effects_lab/README.md), [ADR 0011](../adr/0011-effects-lab.md).

## Incremento 2026-10-08: sombras proyectadas de estudio

Estudio es utilizable en Effects Lab junto a Tradicional: proyección del contorno
rotado sobre un plano inferior, contacto concentrado, penumbra por profundidad,
transparencia fuente y tinte configurable. Comparte renderer y controles con
Vectory; admite cancelación, historial de sesión, ajustes v1/v2 y exportación
PNG del Lab. Las imágenes revisadas muestran un candidato de calidad
diferenciado, sin cerrar la validación perceptual en todas las plataformas.
[Sombras](../ux/shadows.md), [ADR 0012](../adr/0012-studio-projected-shadows.md).

El harness Windows compara tipos, retención/referencia y paneo/edición sobre
tres escenas, conservando datos crudos de procesos independientes. Comandos y
límites instrumentales: [Lab](../../labs/vectory_effects_lab/README.md).
Las pruebas funcionales, builds, capturas y resultados de campaña se registran
en el [devlog](../devlog/README.md); no equivalen por sí solos a la puerta de
60/120 FPS. Android físico sigue pendiente mientras no haya dispositivo
conectado. Antes de activar sombras en producción faltan documento/codec,
historial y exportadores reales, presupuesto por área, culling y campañas de
rendimiento/memoria en hardware Windows/Android. Sombras interiores y texturas
continúan pendientes.

## Incremento 2026-10-08: sombra de estudio sobre pared

Pared añade una proyección paralela detrás del objeto, separación ficticia
ajustable y penumbra inferior de intensidad central con laterales suaves.
El Lab abre esa escena y mantiene Tradicional y la proyección anterior como
Suelo. Conserva texto/vector, alfa fuente, edición cancelable, historial,
ajustes v3 con lectura v1/v2 y PNG desde los comandos. Reutiliza caché y culling
sin reescribir el renderer ni activar sombras en proyectos de producción.
[ADR 0014](../adr/0014-wall-studio-shadows.md),
[resultados y pendientes](../devlog/wall-shadows-2026-10-08.md).

La revisión visual del usuario tiene prioridad antes de nuevas optimizaciones.
Las mediciones anteriores pertenecen a Suelo; Pared requiere medición propia.
Android físico, memoria sostenida, zoom y activación en producción siguen
pendientes. El selector adicional de calidad queda sujeto a necesidad visual
y evidencia, sin exponer parámetros técnicos en el flujo común.

La referencia blanca aportada después se reproduce como escena inicial
«Pared · referencia», con Fondo blanco, laterales tenues y cola inferior más
larga. El [ADR 0015](../adr/0015-wall-reference-penumbra.md) registra la revisión
del acabado y su mayor área de filtros. La identidad exacta con la captura y
el rendimiento por plataforma siguen pendientes de validación.

## Incremento 2026-10-08: primer cristal en Effects Lab

Material inspirado en Liquid Glass, con captura local del fondo vectorial,
blur nativo, lente de borde, reflejos direccionales y tinte transparente.
Regular/Clear, tres formas, cuatro fondos, edición cancelable, historial,
ajustes de sesión y PNG comparten código de Vectory. Se conserva el modo sombras.
[ADR 0016](../adr/0016-glass-material-lab.md), [controles](../ux/glass.md),
[medidas](../research/glass-material-2026-10-08.md),
[evidencia](../devlog/glass-material-2026-10-08.md).

Estado: prototipo verificable para revisión visual. No activa cristal en el
documento de producción ni equivale al material nativo Apple. La muestra Windows
corta registra reutilización durante luz/fondo y mayor coste del zoom; no cierra
120 FPS, memoria sostenida ni Android físico. Pendientes antes de integración:
aceptación visual, composición multicapa, codec/historial/exportadores reales,
varios objetos, culling y campañas en hardware Android/Windows.

## Incremento 2026-10-08: cristal en letras y movimiento del objeto

La revisión visual del primer cristal es positiva. El Lab añade Texto editable
con contornos Inter Bold, huecos vectoriales y bisel/reflejos que siguen letras.
Se pueden arrastrar formas y texto dentro del lienzo; el fondo se vuelve a
muestrear en la nueva posición y el contorno/máscara óptica se reutiliza.
Texto, material y posición admiten undo/redo; cada drag es una sesión cancelable.
Ajustes v2 leen v1. [ADR 0017](../adr/0017-glass-text-and-movement-lab.md),
[uso](../ux/glass.md), [evidencia](../devlog/glass-text-and-movement-2026-10-08.md).
La profundidad de glifos es aproximada; varias fuentes/líneas, grupos y la
integración en documento siguen pendientes junto a Android físico y memoria
sostenida. Las medidas de la tarjeta anterior no acreditan coste de las letras.

## Incremento 2026-10-08: muestreo suave y calidad de exportación del cristal

El Lab corrige nearest en los tres samplers y ofrece PNG 960×640/1920×1280
con render a doble resolución por eje y caché aislada. El zoom sigue siendo
independiente de la salida. [ADR 0018](../adr/0018-glass-sampling-and-export.md),
[evidencia](../devlog/glass-quality-2026-10-08.md).
La revisión visual del usuario, Android físico, memoria sostenida y la
integración de cristal en proyectos siguen pendientes.
