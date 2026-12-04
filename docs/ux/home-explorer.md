# Home de producción: explorador y catálogo

Fecha: 2026-10-02. Octavo incremento del traspaso del UI Lab, limitado al Home.

## Contrato visual

La referencia es `Vectory-UI-Lab/lib/home_page.dart`, no una reinterpretación.
Se conservan sus medidas, iconos SVG Lucide, tarjetas, filas, menús y disposición:

- Cabecera constante «Espacio de trabajo» y creación con acento. El formulario
  de nombre/resolución, los presets y la importación sustituyen el contenido del
  desplegable; no abren una ventana de diálogo adicional.
- Recientes siempre presentes, fuera de una caja, con tarjetas de 240 px,
  desplazamiento táctil/ratón y flechas de escritorio. El extremo derecho usa
  máscara alfa `dstIn` sobre toda la fila, no una capa del color de fondo.
  El recorte final de 3 px evita el borde residual en la zona transparente.
- Explorador superior alineado, breadcrumb con casa y «Todos los proyectos»,
  ancestros secundarios y elipsis en rutas largas. En estrecho, los controles
  y buscador quedan debajo y fuera de la superficie del breadcrumb, alineados
  en el extremo derecho.
- Carpetas con tres previews, o cuatro cuando hay contenido y espacio;
  número gris sin badge, contraer/expandir y «Ver más/menos» junto al título.
  Escritorio muestra inicialmente una fila; estrecho, filas completas hasta
  cubrir aproximadamente tres tarjetas. En ancho se conserva su tamaño normal.
- Proyectos en cuadrícula o lista; la lista también se aplica a carpetas e
  incluye resolución, última edición y creación. Los proyectos caben de dos
  en dos desde 320 px disponibles; por debajo o con un único proyecto, una
  columna. Las medidas proceden del ancho del explorador, no del dispositivo.
- Barra lateral de 52 px y árbol de 276 px; proyectos, plantillas, componentes,
  papelera encima de ajustes. En estrecho, cajón animado con `panel-left-open`
  y `panel-left-close`; al ensanchar se limpia su estado transitorio.
- «Crear carpeta» usa `plus`; sigue al contenido cuando cabe y sólo se fija
  abajo cuando no cabe, con transición degradada sobre el árbol. La nueva
  carpeta se lleva a la vista y su texto queda seleccionado para escribir.
- Doble pulsación sobre el nombre renombra sin cambiar fuente o peso; Enter
  confirma, Escape cancela. Menús contextuales con padding de 22 px e icono.
  No se añaden scrollbars; se conserva desplazamiento y teclado de los campos.

## Límites de componentes

`EditorWorkspaceHome(workspace:, onOpenSettings:)` es la entrada de presentación.
El controlador entrega `HomeProject` y `HomeFolder`, vistas de sólo lectura;
las miniaturas usan el artboard real y el renderizador compartido. No se copian
fixtures, fechas ni ilustraciones del Lab a los proyectos del usuario.

| Componente | Responsabilidad |
|---|---|
| `presentation/editor_workspace_home.dart` | Sesión de navegación y enlace de acciones a aplicación. |
| `presentation/home/home_sidebar.dart` | Rail, árbol, selección y cajón responsive. |
| `home_navigation.dart` | Breadcrumb, controles y buscador. |
| `home_collections.dart` | Recientes, carpetas, grid/list, filtro y orden. |
| `home_creation.dart`, `home_import.dart` | Creación/importación dentro del desplegable. |
| `home_cards.dart` | Tarjetas, filas, edición inline y formulario mediante valores/callbacks. |
| `home_content.dart` | Cabecera fija, composición y recuperación desde papelera. |
| `home_style.dart`, `home_outline_icon.dart` | Roles semánticos, duraciones e iconografía. |
| `application/workspace_home_controller.dart` | Operaciones del catálogo, fechas y cola de persistencia. |
| `core/workspace/workspace_catalog.dart` | Datos inmutables y codec Dart puro, sin Flutter. |
| `AtomicFileDocumentStore` | Adaptador local y recuperación de escrituras interrumpidas. |

Los archivos de presentación son partes de una misma biblioteca Dart: pueden
compartir el estado privado sin exponerlo a otros paneles. Las tarjetas/formularios
son widgets definidos con valores y callbacks; si otro panel los necesita,
pueden extraerse sin cambiar el catálogo ni las operaciones de documento.
Un rediseño modifica presentación/tokens, no la persistencia ni el historial.

## Acciones y persistencia

Crear abre una sesión nueva; duplicar copia contenido real con ID e historial
independientes. Renombrar un proyecto modifica su nombre de catálogo y pestaña,
no el nombre de su artboard. Mover una carpeta rechaza ciclos. La papelera
cierra pestañas y oculta elementos, pero no borra sus documentos, su historial
en sesión ni sus archivos. Recuperar un proyecto cuyo padre sigue eliminado
lo devuelve a la raíz. Recuperar una carpeta recupera su árbol; proyectos
eliminados individualmente permanecen en papelera.

La organización se guarda en `workspace.catalog.json`, `workspaceVersion=1`,
con `.tmp`/`.bak`, revisión y cola de I/O compartida con los documentos. El
lector limita el catálogo a 1 MiB y 10 000 registros y valida nombres, IDs,
padres, ciclos, fechas y flags. Si todas las copias son inválidas, comunica el
error y no reemplaza el archivo con un catálogo vacío. «Reintentar» vuelve a
leer o guardar según el fallo.

El guardado de metadatos se agrupa durante 350 ms y se fuerza al cerrar la
ventana o pasar a segundo plano. Un gesto activo o una notificación sin cambio
de revisión sale antes de recorrer/copiar/serializar el catálogo. No cambia
`formatVersion=4` del documento ni se mezclan organización y comandos del lienzo.
Las fechas de archivos antiguos desconocidas se muestran como no disponibles;
no se inventan fechas históricas.

**Límite importante:** el catálogo no es un autosave del contenido. Los proyectos
no guardados conservan su sesión al cerrar una pestaña, pero necesitan guardar
su documento para sobrevivir al cierre de la aplicación. La confirmación de
cierre de la app continúa comprobando todos los documentos con cambios.

Carpeta, búsqueda, orden, expansión y grid/list se conservan al ir al editor y
volver dentro de la misma sesión. Son preferencias efímeras separadas, no datos
de documento ni preferencias durables de usuario.

## Alcance y extensiones pendientes

- La importación actual acepta el JSON privado v1–v4 pegado/escrito en el
  desplegable (máximo 16 MiB). Asigna un nuevo ID sin sustituir proyectos abiertos.
  Un selector de archivos nativo puede entregar contenido al mismo controlador;
  no está implementado ni se promete compatibilidad con formatos externos.
- Plantillas/componentes conservan sus accesos y muestran una biblioteca vacía:
  crear/importar esos tipos necesita su propio modelo y comandos posteriores.
  Ajustes se desactiva mientras no se suministre su callback. No son funciones
  simuladas con datos de ejemplo.
- Checkpoints, temas instalables y plugins no están implementados. Sus formatos
  y permisos requerirán un incremento/ADR propio; el catálogo separado no los
  bloquea ni pretende sustituir un historial de versiones.
- Los roles del Home leen `EditorPanelColors` y `ColorScheme`; animaciones
  respetan `disableAnimations`. Un tema claro completo y accesibilidad ampliada
  todavía requieren pruebas de contraste, teclado, texto grande y lector.
- Las pruebas verifican estructura, acciones y responsive. Compilar en Windows
  y Android no mide frame pacing, coste de grandes catálogos ni comportamiento
  táctil en hardware. Esos ensayos siguen pendientes antes de declarar el
  traspaso completo del producto o un objetivo de FPS cumplido.

Relacionado: [traspaso del Lab](ui-lab-handoff.md),
[personalización](../architecture/ui-customization-extensions.md),
[modelo de documento](../architecture/document-model.md).
