# Vectory UI Lab

Prototipo Flutter independiente para validar componentes de Vectory en Windows y
en anchuras móviles. No es la aplicación de producción y sus interacciones de
documento son demostraciones locales.

## Abrir y revisar

En Windows, desde `labs/vectory_ui_lab` dentro del repositorio Vectory:

```powershell
flutter run -d windows
```

El Lab abre en Inicio. La barra estrecha de la izquierda elige Proyectos,
Plantillas o Componentes; el panel contiguo muestra únicamente el título y el
árbol de la sección activa, con una transición breve al cambiar. Ajustes está
anclado al pie de la barra. «Inicio» en las migas muestra juntos proyectos,
plantillas y componentes. En móvil la barra va dentro del panel lateral
desplegable para no restar espacio al lienzo.
Plantillas y Componentes tienen datos de ejemplo; todavía no se pueden importar
ni guardar. El buscador y las migas están encima del contenido; el lateral no
tiene buscador ni cabecera de marca. En anchura móvil, los iconos «panel left
open/close» abren y cierran la columna con un deslizamiento suave y un fondo
que se desvanece. «Reducir movimiento» elimina la transición y, al ensanchar
la ventana, el panel móvil se cierra. «Crear proyecto» abre las opciones de
crear nuevo, elegir un preset o importar. El mismo desplegable cambia de
contenido para mostrar el formulario de nombre y tamaño, la lista de presets
o el aviso de importación;
no abre un diálogo modal y permite volver a las opciones. Los presets crean un
proyecto de demostración directamente; nada se guarda en disco al cerrar el Lab.

Pulsa la **V** de la barra superior para abrir «Personalización». El acento
inicial es azul; se puede elegir entre las muestras o escribir como HEX de seis dígitos y pulsar
Intro. «Reducir movimiento» usa también la preferencia del sistema. Estos
ajustes se conservan durante la sesión; el Lab aún no los guarda al cerrarse.

```powershell
flutter analyze
flutter test
flutter build windows --release
```

## Estado de los componentes

- Inicio con barra de actividad extensible y árboles de Proyectos, Plantillas y
  Componentes, botón «Crear
  proyecto», carrusel horizontal de recientes de ejemplo sin contenedor exterior
  y catálogo en cuadrícula o lista. El filtro de carpetas tiene búsqueda propia,
  muestra tres filas antes de desplazarse, indica la ruta de las subcarpetas y
  permite eliminar el filtro; pulsar de nuevo una carpeta también lo quita.
  El catálogo se ordena por tamaño, antigüedad o nombre, ascendente o
  descendente. En el Lab la antigüedad usa el orden de creación de los datos de
  ejemplo, no fechas persistidas. El buscador filtra la vista actual y las migas
  permiten volver a Inicio o a una carpeta superior. Sólo los proyectos se pueden abrir;
  los otros árboles son muestras visuales. «Nueva carpeta» se retiró de la barra
  lateral hasta definir su ubicación definitiva.
- Pestañas compactas con aparición/desaparición localizada y controles de
  ventana integrados sólo en Windows ancho. Un punto discreto ocupa el hueco de
  cerrar cuando hay cambios pendientes y se transforma en X sólo al pasar el
  puntero por ese hueco; el hover sobre el título no lo cambia. Clic derecho
  (pulsación larga en móvil) abre el menú sin iconos para duplicar, cerrar una,
  las demás, las de la derecha o todas. En PC ancho muestra atajos funcionales:
  `Ctrl+Shift+D`, `Ctrl+W`, `Ctrl+Alt+W`, `Alt+Shift+W` y `Ctrl+Shift+W`,
  respectivamente. Al desbordarse, dos flechas
  desplazan la lista. «Brand board» empieza marcado como ejemplo; añadir o
  modificar capas marca el documento activo. Todavía no hay guardado real en el
  Lab ni confirmación al cerrar con cambios pendientes.
- Capas anidables, selección múltiple y acciones de visibilidad/bloqueo. En
  escritorio el panel empieza en 288 px; el borde derecho se arrastra entre
  248 y 360 px, con límite adicional para dejar espacio al lienzo. Doble clic
  restaura la anchura inicial; las flechas izquierda/derecha ajustan 8 px.
- Menús de acciones y desplegables con el patrón visual del menú contextual de
  carpetas: superficie oscura, icono, filas espaciadas y separadores sutiles.
  Se muestran completos desde el primer fotograma y aparecen con un fundido
  breve; no se despliegan verticalmente.
- El cambio entre Inicio y documentos, entre pestañas y entre secciones del
  inspector usa un fundido corto sin desplazar el lienzo. Los paneles móviles
  entran y salen suavemente. Duraciones y curvas están centralizadas en
  `lib/design/ui_lab_design.dart`; el menú animado reutilizable está en
  `lib/design/ui_lab_menu.dart`. «Reducir movimiento» desactiva estas
  transiciones.
- Dirección de UX: los flujos nuevos deben ampliar o transformar su panel
  contextual en lugar de abrir diálogos modales. El flujo «Crear proyecto» ya
  sigue este patrón; algunos controles antiguos aún usan diálogos y están
  pendientes de migración.
- Tooltips compactos y oscuros, con una breve espera al pasar el puntero. El
  borde de redimensionado de capas no muestra tooltip ni realce de acento.
- Herramienta móvil de posición con pad, flechas, reglas y alineación relativa.
- Inspector de estilo y biblioteca de colores con carpetas.
- Dock de creación de escritorio; la forma elegida se refleja en el botón.
- Lienzo de demostración con figura seleccionable y caja de transformación:
  giro desde el tirador superior, escala desde esquinas y centros de borde,
  y cuatro radios de esquina independientes en figuras compatibles. Tocar el
  fondo oculta la selección y tocar la figura la recupera. Está aislado en
  `lib/canvas_selection_demo.dart`; aún no modifica documentos reales.
- Snapping con un [motor Dart independiente](docs/snapping-engine.md): centro,
  bordes, alineación diagonal, espaciado igual, punto medio entre figuras y
  coincidencia de tamaños, giro y radios de esquina (iguales o concéntricos),
  con guías temporales e histéresis. En el Lab puede
  desactivarse durante el arrastre manteniendo Alt. Los límites de la
  demostración y la medición local están documentados en esa ficha.

Las decisiones de UX, el estado de integración y los criterios de aceptación
están en la [ficha de traspaso](../../docs/ux/ui-lab-handoff.md). El Lab se
preserva como proyecto Flutter independiente dentro del repositorio; consultar
el [traspaso de UI Lab](../../docs/ux/ui-lab-handoff.md).

## Personalización y extensión

- `lib/design/ui_lab_design.dart`: preferencias inmutables, catálogo de temas
  con IDs propios y colores semánticos mediante `ThemeExtension`.
- `lib/design/ui_lab_settings_dialog.dart`: secciones de ajustes registradas por
  ID; el diálogo muestra las secciones disponibles.
- `lib/main.dart`: conecta preferencias con el tema, el menú de la V y el árbol
  de widgets.

Los colores de documento, incluidos los de la biblioteca, son datos del usuario
y no se recolorean al cambiar el acento de la interfaz. El tema oscuro es el
único tema completo de este prototipo. Quedan colores neutros literales en
widgets antiguos: deben migrarse a tokens antes de ofrecer tema claro o aceptar
packs externos en producción. Tampoco hay instalador de temas ni plugins.

Las ideas de extensión y sus límites están en la
[estrategia de personalización](../../docs/architecture/ui-customization-extensions.md).
