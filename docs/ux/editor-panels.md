# Capas e inspector de producción

Fecha: 2026-10-05

Estado: noveno incremento: selector de color sólido flotante junto al inspector,
pestañas y cámara estable del séptimo, y el Home del octavo.

## Presentación compartida

Los paneles de PC y móvil usan los mismos componentes, adaptados al espacio:

| Pieza | Responsabilidad | Fuente |
|---|---|---|
| Árbol de capas | Filas compactas, selección, grupos y drag | `editor_sidebar.dart` |
| Inspector | Cabecera de selección y panel independiente por herramienta | `editor_inspector.dart` |
| Color sólido | Selector del Lab y conversiones HEX/RGB/HSL | `editor_color_picker.dart`, `editor_color_values.dart` |
| Controles de panel | Cabecera, títulos, campos y estados vacíos | `editor_panel_controls.dart` |
| Acciones de capa | Eliminar y sacar del grupo desde el árbol o inspector | `editor_node_actions.dart` |
| Iconografía | Vectores locales, tamaños y tintado semántico | `editor_icons.dart` |
| Tema y movimiento | `EditorPanelColors` y tiempos compartidos | `editor_shell_style.dart` |
| Herramientas | Identidad, etiqueta e icono de cada sección | `editor_tool.dart` |
| Pad y modos móviles | Diseño del Lab con adaptadores de comandos reales | `editor_movement_controls.dart`, `editor_mobile_move_panel.dart` |
| Cámara | Zoom/pan independiente del layout y por sesión | `editor_camera.dart` |
| Pestañas | Sesiones, cierre/hover, menú y animaciones locales | `editor_document_tabs.dart`, `application/editor_workspace.dart` |

Estas fuentes viven en `apps/vectory/lib/src/presentation/`. Los controles
reciben valores y callbacks; las mutaciones usan `EditorController` y sus
comandos reversibles. El Lab sigue siendo independiente.

## Capas

- El árbol reproduce las medidas del Lab: filas de 43 px, 3 px entre filas,
  sangría de 21 px, radio de 12 px y texto Inter 13,5 con los mismos pesos.
  La selección usa el acento sólido con texto contrastado; los grupos muestran
  carpeta y chevron animado. No se añaden contadores ni puntos dentro de la fila.
  Con texto muy ampliado la altura crece; en árboles muy profundos se limita la
  sangría para conservar nombre y acciones en un panel estrecho.
- Los grupos nuevos/abiertos empiezan expandidos como en el Lab. Contraerlos
  conserva su estado al editar propiedades; la cabecera permite expandir o
  contraer todos sin alterar el documento.
- Bloquear y ocultar aparecen al pasar el ratón o seleccionar, y permanecen
  visibles en capas restringidas. Actúan sobre su propia capa sin cambiar la
  selección. Los estados heredados muestran por qué un hijo está restringido.
- El clic derecho abre el menú compartido con el inspector y selecciona la
  capa objetivo. Incluye visibilidad, bloqueo, extracción y eliminación.
  Eliminar afecta a esa capa;
  deshacer la restaura con su posición en el árbol.
- Ocultar un grupo omite su subárbol en lienzo, selección por coordenadas,
  snapping y exportación PNG/SVG. Bloquear impide transformación, edición,
  borrado y reordenación; sigue siendo una referencia válida para snapping y
  se exporta. Las restricciones del padre no sobrescriben flags de los hijos.
  El inspector explica los estados restringidos. Desde el árbol o su menú se
  pueden recuperar; cada cambio se guarda y se deshace por separado.
- La pulsación prolongada permite reordenar o anidar. El destino para sacar
  una capa del grupo aparece sólo durante ese arrastre; la misma acción está
  disponible en el menú contextual de una capa anidada.
- Ctrl + clic añade o quita capas de la selección. La cabecera permite agrupar
  las capas seleccionadas si comparten padre y están desbloqueadas. Agrupar
  crea una acción reversible.
- El desplegable de objetos del lienzo y el menú de creación de Capas
  ofrecen Imagen junto a los demás objetos.
- La lista construye filas visibles bajo demanda. Al expandir o contraer un
  grupo se animan las filas añadidas/eliminadas; una actualización de selección
  o propiedad conserva las filas existentes.
- El `+` de la cabecera abre el menú de creación de rectángulo, texto y grupo
  tanto en PC como en móvil. PC conserva también el dock del lienzo.

## Inspector

- La cabecera muestra el tipo, el nombre editable y las acciones del objeto.
  La barra cambia entre Posición, Tamaño, Apariencia y Geometría. Texto
  aparece al seleccionar un bloque individual. Volver a pulsar la herramienta
  activa oculta su panel. El desplazamiento se conserva por herramienta y
  documento. En escritorio, `Alt+1` a `Alt+5` eligen las mismas herramientas.
- Posición reúne X/Y, la referencia, la alineación, la distribución y el
  movimiento de precisión. Tamaño agrupa W/H, rotación y proporciones.
  Arrastrar una etiqueta previsualiza y confirma un solo comando.
  Enter confirma, Escape cancela y la rueda ajusta el campo enfocado.
  Shift acelera el ajuste y Alt lo vuelve más fino.
- La alineación usa como referencia el lienzo, el padre o los límites de la
  selección. Tres o más objetos se pueden distribuir por sus límites visibles
  en un solo comando. Los valores diferentes de una selección múltiple
  aparecen como un guion en la cuadrícula.
- Geometría reúne los radios. El editor visual de esquinas muestra
  un esquema proporcional, cuatro campos en cuadrícula, enlace, deslizador
  y restablecimiento. La esquina activa se comparte con el lienzo. El campo
  general queda vacío si hay radios diferentes y aplica un único radio al editarlo.
- Apariencia reúne opacidad, relleno, bordes y efectos. El
  [selector de relleno](color-picker.md) admite color, degradados y texturas.
  [Bordes](borders.md) mantiene su pila de contornos. El efecto Cristal usa
  el editor y la previsualización que ya admite el documento.
- El pad de Posición muestra el vector y los deltas X/Y. La rueda y el deslizador
  ajustan la sensibilidad. Shift restringe el eje y Escape cancela la operación.
  En móvil, las reglas y los controles táctiles se abren desde Posición.
- Texto conserva la edición del contenido y la tipografía. Su barra contextual
  del lienzo sigue disponible con el inspector oculto o en otra herramienta.
- Los indicadores se dibujan sobre el documento en un pintor propio y tienen
  un área interactiva mayor que su tamaño visible. El tamaño de pantalla es
  constante al hacer zoom y el valor aparece junto al tirador durante el arrastre.

## Cámara, pestañas y creación

El viewport tiene tamaño y origen estables bajo los paneles. Su encaje inicial
se calcula una vez para la zona visible; ninguna apertura/cierre, animación,
redimensión de panel o cambio de breakpoint repite ese `fit`. Sólo la acción
explícita de encajar puede recentrarlo. Se conservan zoom y pan al alternar
documentos. La franja superior ofrece zoom; Ctrl+rueda/pellizco hacen zoom al
puntero, rueda y Espacio/botón central permiten panear. Nada entra en historial.

La pestaña mide 136 × 34 px como en el Lab. El punto ocupa el slot de cierre;
pasar por el cuerpo no muestra X en una pestaña sucia: sólo lo hace su slot.
Altas/bajas animan sus propios items, no se sustituye la barra completa. El menú
contextual permite duplicar/cerrar/otras/derecha/todas, con cierre Ctrl+W.
Ctrl+N crea una sesión; Ctrl+Z/Ctrl+Y y Ctrl+Shift+Z operan su historial.
En el lienzo, las flechas mueven la selección 1 px y Mayús + flecha la mueve
10 px. Supr elimina la selección. Ctrl + clic añade o quita objetos. Ctrl+C y
Ctrl+V copian y pegan objetos, grupos y selecciones entre pestañas, con sus
imágenes incrustadas. El clic derecho y la pulsación prolongada táctil abren
las acciones de copiar, pegar y eliminar. Tras seleccionar un objeto,
el menú permite añadir otros a la selección sin teclado.
Los menús contextuales de lienzo, capas, pestañas, Home y colores comparten
la fila y el separador de la biblioteca de colores, con iconos lineales
de 16 px en gris y un rojo suave para las acciones destructivas.

Cerrar la pestaña no elimina el proyecto de Inicio ni su trabajo sin guardar.
Cada proyecto nuevo guarda en su propio archivo y el catálogo los descubre al
reiniciar. La confirmación de cerrar la app considera todas las sesiones sucias
y usa el menú suave compartido. Inicio aún no incorpora todo el home aprobado:
carpetas, plantillas, componentes y ajustes no están conectados.

El dock conserva su presentación anterior aprobada por el usuario. El selector
de forma muestra la última forma y resalta su apertura. Rectángulo/elipse/
triángulo/estrella son nodos reales con historial, PNG y SVG; el JSON v4 conserva
su tipo. Medios sigue pendiente; el botón de grupo existente no se transforma
en un importador de imágenes ficticio.

## Personalización y rendimiento

`VectoryApp` recibe `accentColor` y `panelColors`; la paleta neutra se registra
como `ThemeExtension<EditorPanelColors>`. Paneles, menús, barra superior y docks
leen esos roles. Cambiar apariencia no altera rellenos ni colores del proyecto.
Todavía no existe una pantalla de ajustes ni persistencia de estas preferencias.

Las transiciones son locales, breves y respetan reducción de movimiento. No se
añaden blur, miniaturas ni tareas de archivo durante animaciones. Estas
decisiones limitan el trabajo añadido, pero no sustituyen una medición de frame
pacing en hardware Android/Windows.

## Iconos y atribución

Los SVG Lucide son assets vectoriales locales con extremos redondeados; se
tintan desde el tema, sin peticiones de red en ejecución. Se importa sólo el
subconjunto utilizado mediante `flutter_svg`, ya empleado por el Lab.

Fuente: [Lucide](https://github.com/lucide-icons/lucide/tree/5a92b9ba262de5bf10e864219883267672c05db8/icons).
La [licencia ISC y atribuciones Feather/MIT](https://lucide.dev/license) se
incluyen en `apps/vectory/assets/icons/LICENSE-Lucide.txt`.
Las filas de capas conservan los iconos Material del Lab para forma, texto,
carpeta, bloqueo y visibilidad. Inter se copia del mismo asset del Lab, con su
licencia SIL OFL en `apps/vectory/assets/fonts/LICENSE-Inter.txt`; sólo cambia
tipografía de interfaz, no la del documento del usuario.
Los iconos SVG de herramientas y alineación son los assets personalizados del
propio Lab, copiados sin redibujarlos; no se atribuyen a Lucide.

## Pendientes

Selección múltiple y distribución, captura infinita del Pad, paletas guardadas,
bordes, sombras, medios y controles de paths siguen pendientes.
El Home ya dispone de un catálogo de carpetas y proyectos; sus bibliotecas de
plantillas/componentes siguen pendientes. No se declara terminada la migración
visual completa ni validados FPS o gestos en Android físico.

## 2026-10-05 — Gradientes conectados

El décimo incremento activa los rellenos lineal, circular y angular con paradas
editables, geometría, guardado JSON v5, historial y PNG. SVG soporta
lineal/circular y rechaza angular con aviso explícito. Véase
[selector de color y gradientes](color-picker.md).

## 2026-10-05 — Biblioteca de rellenos conectada

El undécimo incremento conecta guardar colores/gradientes completos, recientes,
carpetas y reutilización entre proyectos, con almacenamiento local independiente
y deshacer de biblioteca. Véase [biblioteca](fill-library.md). Bordes, sombras,
textura de imagen y validación física siguen pendientes.

## 2026-10-05 — Correcciones de superficies

El viewport recorta su pintura al área del lienzo en escritorio y móvil, para
que zoom/pan no invadan las pestañas, cabecera o dock. El tirador de capas
conserva su zona de interacción de 8 px, sin dibujar una segunda línea junto
al borde del panel.

## 2026-10-05 — Base compartida de controles

Campos, acciones y filas de menú usan medidas comunes. Gradientes consume
filas de propiedad, presets y barras reutilizables. Véase
[controles y menús compartidos](editor-controls.md).

## 2026-10-05 — Bordes conectados

Panel flotante basado en la referencia del usuario y los controles comunes:
color, grosor uniforme/por lado, estilo y posición, con preview reversible,
JSON v6, PNG/SVG. Véase [Bordes](borders.md).
