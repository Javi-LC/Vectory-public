# Selector de color y gradientes

Fecha: 2026-10-05. Décimo incremento del traspaso del UI Lab: gradientes en el panel flotante.

## Presentación e interacción

La muestra de Relleno en Estilo abre el selector en escritorio y móvil. Se
trasladan el encabezado, la fila de tipos de relleno, el área de saturación/brillo,
las barras de tono y alfa y el menú HEX/RGB/HSL de
`labs/vectory_ui_lab/lib/mobile_color_panel.dart`.

En escritorio se presenta en un panel flotante de 300 × 520 px, con 8 px de
separación a la izquierda del inspector y alineado con la muestra de Relleno.
Al editar gradientes dispone de hasta 660 px de altura, limitado a la ventana.
Se superpone al lienzo sin mover la cámara, oscurecer el fondo ni bloquear la
entrada fuera del panel. La rueda del canvas sigue disponible mientras se edita.

El color se previsualiza sobre el rectángulo, primitiva o texto seleccionado.
El botón X, la misma muestra de Relleno o pulsar fuera aplican el color, también
si hay texto pendiente sin confirmar con Enter. El clic exterior continúa a la
acción elegida en el editor. Volver atrás o Escape fuera de un campo cancela.
Escape dentro de un campo descarta primero su entrada pendiente, como en el
resto del inspector. Abrir/cerrar sin cambios conserva historial y revisión.
Cambiar de selección desde el controlador invalida la edición pendiente.

HEX admite RGB corto/largo y ARGB de ocho dígitos (`AARRGGBB`, igual que el
inspector anterior). RGB acepta tres enteros entre 0 y 255; HSL acepta tono
0–360 y porcentajes 0–100. HEX de tres/seis dígitos, RGB y HSL conservan el
alfa actual. ARGB explícito y los controles de opacidad pueden cambiarlo.
Valores inválidos restauran el texto vigente sin cambiar el documento.
Cambiar formato o actuar sobre una barra confirma antes la entrada pendiente.

El selector se limita al espacio de la ventana, área segura y teclado móvil;
en estrecho flota sobre el inspector inferior. Su contenido puede desplazarse
en alturas pequeñas. Las barras tienen una
zona táctil de 44 px en estrecho; las flechas del teclado ajustan tono/alfa y
saturación/brillo, con paso mayor mediante Shift. Hay foco visible y valores
semánticos.

## Componentes y transacción

- `presentation/editor_color_picker.dart`: superficie reutilizable con color
  inicial y callbacks de previsualización, confirmación y cancelación. No conoce
  documentos ni controladores; sus controles editan también las paradas de gradiente.
- `editor_color_values.dart`: conversión y validación HEX/RGB/HSL de presentación.
- `editor_inspector.dart`: muestra de Relleno que comunica su posición al editor.
- `editor_screen.dart`: posición del panel en el Stack, grupo de clics y sesión
  vinculada al controlador/objeto. Termina la edición al cerrar, guardar,
  exportar o deshacer, y la invalida si cambia la sesión o selección externa.
- `application/editor_controller.dart`: `beginColorEdit`, `previewColor` y
  `endColorEdit`; comparte la transacción de propiedades con opacidad, pero
  distingue ambos tipos para impedir que terminen o sobrescriban otro gesto.

Cada preview reemplaza el color desde el snapshot original, sin incrementar
revisión. Confirmar ejecuta un único `ReplaceNodeCommand`; cancelar restaura el
snapshot exacto, incluido alfa, revisión e historial de rehacer. Bloqueo,
visibilidad heredada, grupos y selección nula conservan sus restricciones.
Guardado y exportación confirman la edición antes de continuar. El documento JSON v5 incorpora gradientes opcionales independientes de Flutter;
lee los documentos sólidos v1–v4. El renderizador y PNG comparten los shaders
lineal, circular y angular. SVG admite lineal/circular; para angular muestra un
error explícito que recomienda PNG. Véase [ADR 0007](../adr/0007-gradient-fills.md).

## Gradientes

La fila activa sólido, lineal, circular y angular. En rellenos de formas y texto
y en bordes también permite elegir o pegar una textura de imagen.

En **Textura de imagen** se pueden combinar capas. Cada capa tiene opacidad
propia y se puede reordenar. **Rellenar** ocupa el relleno completo.
**Mosaico** repite la imagen. El tamaño del mosaico se puede ajustar a la
forma o indicar como porcentaje de los píxeles de origen. Las zonas
transparentes dejan ver las capas inferiores. **Color bajo la textura** añade
el color sólido debajo de la pila. Para cambiarlo se puede editar **Sólido**
y volver a **Textura de imagen** dentro del mismo panel.
El editor de paradas conserva la barra y marcadores del Lab: pulsar un marcador
selecciona su color, arrastrarlo cambia su posición y pulsar una zona libre añade
una parada interpolada en RGB. Añadir/eliminar también tienen botones; la
pulsación prolongada elimina, con un mínimo de dos y máximo de 32 paradas.
Las flechas ajustan posición (1%, Shift 10%); Enter/Espacio seleccionan y Suprimir
elimina. En móvil los marcadores tienen una zona de 44 px. La posición numérica
permite editar con precisión incluso paradas coincidentes.

Los controles HEX/RGB/HSL, saturación/brillo, tono y alfa editan la parada
seleccionada. La entrada pendiente se confirma antes de cambiar tipo o parada.
Lineal y angular muestran el campo numérico de ángulo a la izquierda, con
cuatro presets debajo: horizontal (0°), vertical (90°), diagonal 1 (45°) y
diagonal 2 (135°). Un dial a la derecha ocupa la misma anchura que el grupo
Añadir/Eliminar de la fila de posición: 80 px en escritorio, 88 px en móvil.
Cada preset indica su dirección y resalta cuando coincide con el ángulo.
Circular y angular permiten centro X/Y; circular añade radio de 1–200%.
Los valores numéricos quedan a la izquierda y las barras deslizantes, con
thumb compacto, a la derecha. Las filas tienen 8 px de separación; dentro de
los campos de centro y radio se dejan 12 px entre valor, etiqueta y porcentaje.
Los presets dejan 6 px entre botones. La rueda sobre una barra ajusta su valor.
Los presets, el dial y las barras confirman la entrada pendiente antes de
actualizar la preview. El menú HEX/RGB/HSL muestra texto sin iconos.
La muestra previa y la muestra del inspector muestran el relleno real. Cambiar
de tipo conserva las paradas mientras el panel está abierto.
Reabrir recupera el gradiente persistido. Volver a sólido lo elimina al aplicar;
cancelar restaura el gradiente original con todas sus propiedades.

La opacidad del inspector afecta al objeto completo; el alfa del selector sólo
a la parada seleccionada. Convertir sólido conserva su transparencia inicial.
La [biblioteca de colores y gradientes](fill-library.md) guarda rellenos completos
en carpetas compartidas entre proyectos, con persistencia separada.

Las pruebas de interacción, formato, historial y persistencia y las
compilaciones se registran en el [devlog](../devlog/README.md). No sustituyen
validación táctil, accesibilidad con lector ni mediciones de FPS en hardware.

La disposición usa la [base compartida de controles y menús](editor-controls.md):
filas de propiedad, tamaño de acciones, separación de etiquetas/unidades, presets
y barras numéricas. Las medidas se resuelven en los componentes comunes.

## Reutilización en Bordes

El panel de [Bordes](borders.md) reutiliza el selector completo y su biblioteca,
con relleno atómico y muestra compartida de alfa/gradiente. Color se edita
con los mismos controles y espacios que Relleno; la subedición puede cancelarse
sin perder las otras opciones del borde.
