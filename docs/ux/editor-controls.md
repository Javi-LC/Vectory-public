# Controles y menús compartidos

Fecha: 2026-10-05. Base de presentación de la aplicación; conserva colores,
jerarquía y comportamiento del editor trasladado del Lab.

## Fuente de verdad

Las medidas viven en `EditorControlStyle` y `EditorMenuStyle`, en
`apps/vectory/lib/src/presentation/editor_shell_style.dart`. Los componentes
consumen esas medidas; las herramientas sólo suministran valores y callbacks.
Los colores siguen siendo roles de `EditorPanelColors` y el acento del tema.

| Elemento | Regla compartida | Componente |
|---|---|---|
| Etiqueta externa | Columna de 80 px y separación de 12 px; texto puede crecer en altura | `EditorPropertyRow` |
| Filas de propiedades | Valor a la izquierda, control a la derecha, separación de 8 px | `EditorControlRow` |
| Campo numérico | Etiqueta/unidad separadas por 12 px; min. 29 px compacto, 42 px en línea, 44 px normal | `EditorValueField` |
| Acciones | 40 px en escritorio, 44 px en estrecho; grupos por número de botones | `EditorControlStyle`, `EditorPanelIconButton` |
| Presets | Reparto del ancho, 6 px entre botones; altura táctil de 44 px | `EditorPresetRow`, `EditorPresetButton` |
| Barra numérica | Track de 3 px y thumb de 6 px; teclado y rueda | `EditorControlSlider` |
| Menú de acciones | Filas de 44 px, margen lateral de 12 px, vertical de 6 px | `EditorMenuItem`, `showEditorMenu` |
| Superficie de menú | Radio de 14 px, ancho habitual 252 px o compacto 205 px | `EditorMenuStyle`, `EditorMenuButton` |

## Uso en herramientas

- Componer una propiedad con `EditorControlRow`, sin calcular el ancho del campo.
  Sin `controlSlots`, campo y control comparten el ancho; con `controlSlots: 2`,
  el control ocupa el mismo espacio que dos botones. Dial y Añadir/Eliminar
  de gradientes comparten ese patrón.
- Los campos reciben nombre semántico completo y pueden mostrar una abreviatura
  para X/Y. Una etiqueta vacía se omite para no dejar dos márgenes junto a la unidad.
  No reducir la separación de etiqueta/porcentaje para encajar otra herramienta.
- Usar `EditorPresetRow` para las alternativas y `EditorControlSlider` para
  propiedades numéricas. La herramienta conserva validación, preview y comando.
- Construir acciones con `EditorMenuItem`; su altura y padding no se repiten en
  cada pantalla. Entradas de formulario o ayuda pueden tener mayor altura.
- Abrir los menús mediante `EditorMenuButton` o `showEditorMenu`. La superficie
  limita ancho/alto a la ventana y área segura; texto largo o ampliado desplaza
  el contenido. Los formularios pueden pedir un ancho específico.

## Adopción y verificación

Los menús del editor, pestañas, capas, herramientas, selector, biblioteca y Home
usan la fila compartida. Campos e iconos de panel usan las medidas comunes;
los gradientes usan también la fila de propiedad, presets y barra comunes.
El núcleo, documentos, biblioteca, comandos e historial permanecen separados
de estos componentes de presentación.

Las pruebas verifican interacciones reales de las pantallas y menús largos a
320×260 con texto ampliado al 160%. La evidencia de análisis, capturas y builds
se registra en el [devlog](../devlog/README.md). No equivale a validación de
rendimiento o accesibilidad con hardware físico.

Bordes consume también `EditorPropertyRow`, el encabezado común, los botones
por número de slots, campos, presets y menús. Los iconos fijan tamaño y área
de interacción de 40/44 px para que Material no añada su mínimo de 48 px
al formar un grupo.

Texto usa estos mismos controles en **Formato y caja** y **Buscar**. En
escritorio el panel se abre a la izquierda del inspector. En móvil queda
dentro del área disponible y ajusta su altura al abrir el teclado. La
búsqueda permite elegir el bloque activo o las capas visibles y
desbloqueadas de la mesa activa.

Al seleccionar un bloque editable, Texto muestra tamaño, peso, interlineado,
tracking y alineación directamente en el inspector. La barra contextual usa
la posición del bloque en pantalla y se oculta durante una transformación o
si queda fuera del área visible. Comparte el selector de estilos iniciales
con el inspector. En escritorio el tamaño de la barra se edita numéricamente
y en móvil el menú ofrece tamaños rápidos. El campo del inspector conserva
la edición precisa en ambas plataformas.

Los editores flotantes tienen su propio `FocusScope`: terminar de escribir o
descartar un campo conserva Escape dentro de la herramienta. En una subedición
(como color del borde), Escape/volver atrás restaura primero esa subedición.

## Reutilización en Bordes

El panel de [Bordes](borders.md) reutiliza el selector completo y su biblioteca,
con relleno atómico y muestra compartida de alfa/gradiente. Color se edita
con los mismos controles y espacios que Relleno; la subedición puede cancelarse
sin perder las otras opciones del borde.

## Effects Lab

Sombras experimentales reutiliza campos, sliders, filas, presets, muestra y
selector completo. El Lab suministra la sesión y callbacks; no mantiene una
segunda implementación de los controles.
[Lab](../../labs/vectory_effects_lab/README.md).
