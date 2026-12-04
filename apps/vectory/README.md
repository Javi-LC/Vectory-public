# Aplicación Vectory

Scaffold de producción para Android y Windows. No depende del código de
`benchmarks/`: los prototipos siguen siendo instrumentos de medida.

## Límites actuales

```text
lib/src/core/
  model/         Documento y primitivas Dart puras
  commands/      Mutaciones reversibles e historial
  persistence/   Codec JSON versionado y validado
lib/src/application/
  editor_controller.dart  Sesión, selección y gesto efímero
  snapping/              Motor geométrico puro y sesión por gesto
  transform_handle.dart  Tipos de tirador independientes de Flutter
lib/src/infrastructure/
  persistence/    Archivos locales y directorio de plataforma
lib/src/presentation/
  ...            Adaptadores Flutter de UI, entrada y pintura
```

El núcleo no importa Flutter ni `dart:ui`. La selección y el gesto activo son
estado de sesión: no se serializan. Durante un drag, el documento visible usa
una previsualización sin incrementar revisión; al terminar se registra un único
`MoveNodeCommand` reversible.

El primer incremento trasladado del UI Lab conecta el snapping al movimiento
de objetos reales. Al empezar un arrastre se indexan los demás objetos de la
mesa activa; durante el gesto se ajustan posición y guías en coordenadas del
documento con umbrales expresados en píxeles de pantalla. Incluye alineación,
espaciado, punto medio y relaciones diagonales. Las guías y la selección son
solo una superposición de interfaz: no se guardan ni aparecen en la exportación.
El siguiente incremento conecta ocho tiradores de tamaño, uno de rotación y
cuatro de radio para rectángulos. Se pueden transformar objetos reales; el
borde opuesto permanece fijo al redimensionar un objeto girado. Tamaño,
rotación y radios se ajustan al contexto con el mismo motor. Los tiradores
conservan tamaño visual con el zoom y se simplifican en objetos pequeños para
dejar una zona central desde la que moverlos. Cada gesto genera un solo comando
reversible. En PC, mantener `Alt` durante cualquier gesto evita temporalmente
el snapping; en táctil no se requiere teclado.

El código del Lab sigue siendo independiente: esta aplicación contiene su
propio módulo de snapping y pruebas, sin importar rutas ni widgets del Lab.
Las propiedades persistentes siguen en el modelo y el estado de tiradores y
guías sigue en la sesión. Los checkpoints futuros requerirán una política
separada de almacenamiento y no dependen de estos gestos.

El tercer incremento traslada la estructura responsive del editor: el panel
izquierdo de capas se oculta y se redimensiona entre 248 y 360 px (doble clic
para volver a 288 px; flechas izquierda/derecha al enfocarlo), mientras el
inspector derecho se abre por secciones Mover, Tamaño, Estilo y Vector. Pulsar
la sección activa la oculta y recupera espacio de lienzo sin cambiar el
documento ni entrar en un modo de edición. El dock inferior de PC crea
rectángulos, texto y grupos con comandos reales, además de deseleccionar. En
móvil, las herramientas inferiores abren un panel contextual sobre el lienzo y
las capas aparecen en un cajón lateral; el lienzo permanece visible. Los
colores, tamaños y tiempos de transición de esta estructura están agrupados en
`editor_shell_style.dart`, con movimiento reducido respetado desde el sistema.
El media picker sigue pendiente; el selector de formas se conecta en el séptimo
incremento descrito abajo.

El cuarto incremento sustituye la cabecera y la banda de estados heredadas
por una franja compacta con una única pestaña real: muestra el nombre de la
mesa activa y un punto sólo mientras hay cambios sin guardar. Abrir, guardar
y exportar siguen usando los servicios existentes, ahora agrupados en un menú
oscuro de aparición suave; `Ctrl+O` y `Ctrl+S` ofrecen acceso directo en PC.
Los mensajes de operación se muestran al producirse, sin ocupar una fila
permanente sobre el lienzo. En Windows, la ventana usa una barra dibujada por
Flutter, controles discretos sólo en ancho de escritorio y un borde nativo
redimensionable. En Android no se muestran controles de ventana. La pestaña
no ofrece un cierre ni un botón de añadir ficticios: múltiples documentos y
el home del Lab siguen pendientes de una implementación real. El menú y las
transiciones respetan la preferencia de movimiento reducido.

El quinto incremento adapta las filas de capas y el inspector al diseño del
Lab: nombres e iconos Lucide 2D, selección y grupos animados, campos compactos
sin marcos Material y acciones contextuales compartidas. El inspector ofrece
alineación al lienzo (incluye objetos girados), movimiento en ocho direcciones,
proporción opcional al cambiar tamaño, opacidad y radios independientes. Cada
edición usa el historial real. Sus campos mantienen la entrada y el caret
durante actualizaciones externas. `EditorPanelColors` agrupa los roles del tema;
`VectoryApp` recibe esa paleta y el acento sin modificar colores del documento.
El detalle de componentes, interacciones y pendientes se mantiene en
[capas e inspector](../../docs/ux/editor-panels.md).

El sexto incremento corrige la fidelidad del panel de capas: medidas, tipografía
Inter, iconos, sangría y selección sólida del árbol aprobado en el Lab. Los
botones de bloqueo y visibilidad aparecen en cada fila y modifican el documento
mediante comandos reversibles. Los grupos restringen a sus descendientes sin
sobrescribir sus ajustes individuales; el bloqueo protege edición/borrado/orden,
y la visibilidad afecta lienzo, hit-testing, snapping y exportación. Se mantienen
la lista lazy, las animaciones interrumpibles y los menús compartidos.

El séptimo incremento corrige la reinterpretación del inspector: Posición usa
el selector «Respecto a», la fila de alineaciones, Flechas/Pad y X/Y debajo,
con las medidas e iconos del Lab. Tamaño conserva W/H y rotación; Estilo vuelve
a sus filas compactas. Móvil usa directamente el panel visual de cuatro modos
del Lab, adaptado a valores reales y menús de edición sin diálogos nativos.
El Pad y el slider de opacidad consolidan un gesto en un solo comando.

La cámara es estado propio de cada sesión, no un `fit` en cada layout. Los
paneles se superponen sobre un viewport estable; abrirlos, cerrarlos o cambiar
su anchura no transforma el contenido. La franja de zoom, Ctrl+rueda, rueda,
Espacio+arrastre, botón central y pellizco modifican sólo esa cámara.

Las pestañas siguen las dimensiones y el hover del Lab, con sesiones reales,
animaciones locales, cierre, duplicación y flechas de overflow. Cerrar una
pestaña conserva el proyecto en Inicio durante la sesión, incluso sin guardar;
cerrar la app comprueba todos los proyectos sucios. El [Home](../../docs/ux/home-explorer.md)
traslada la presentación del Lab: rail y árbol, recientes, breadcrumb/buscador,
carpetas con previews, proyectos en grid/list, filtro/orden y creación dentro del
desplegable. Renombrar, mover, duplicar y papelera operan sobre proyectos reales.
La organización se guarda separada en `workspace.catalog.json` (versión 1).
Plantillas/componentes muestran bibliotecas vacías hasta implementar sus modelos;
la importación actual acepta JSON privado pegado, no un selector de archivos.
Los proyectos nuevos se guardan en archivos independientes y se descubren al
reiniciar. El catálogo y el guardado comparten una cola de I/O para no abrir una
copia temporal mientras Windows la está reemplazando.

El formato JSON interno tiene `formatVersion=8`: conserva elipses, triángulos y
estrellas vectoriales; conserva visibilidad y bloqueo por nodo, ángulo y cuatro
radios por rectángulo, gradientes y listas de bordes. Lee documentos v1–v7; v1/v2 se tratan como visibles
y desbloqueados; v1 recibe rotación cero y radio uniforme.
Versiones anteriores del ejecutable no pueden abrir v4. No existe todavía un
formato público estable.
El adaptador local escribe primero una copia temporal con `flush`, conserva la
versión principal anterior como respaldo y renombra dentro del mismo directorio.
Al abrir valida principal, temporal y respaldo, y recupera la revisión válida
más reciente. Las entradas se limitan actualmente a 16 MiB antes de decodificar.
Todavía no es el contenedor nativo público ni promete
compatibilidad estable.

El noveno incremento conecta el selector sólido del Lab: pulsar la muestra de
Relleno abre un panel flotante a la izquierda del inspector con tono,
saturación/brillo, HEX/RGB/HSL y alfa sobre formas y texto reales. El canvas
sigue activo; pulsar fuera aplica y continúa con ese clic. La previsualización
se confirma como un único comando o se cancela con Escape/volver,
conservando el documento anterior. El hexadecimal directo mantiene el alfa
existente. [Contrato del selector](../../docs/ux/color-picker.md).

## Validación

Desde PowerShell:

```powershell
cd apps/vectory
flutter analyze
flutter test
flutter build windows --release
flutter build apk --release --target-platform android-arm64
```

La aplicación permite seleccionar y arrastrar los nodos del documento de
muestra, crear formas, texto y grupos, y seleccionar desde un árbol de capas
anidable. En escritorio el panel se sitúa a la izquierda y puede ocultarse; en
pantallas estrechas se abre como cajón lateral. Una pulsación prolongada permite
arrastrar una capa sobre otra para reordenarla o sobre un grupo para anidarla;
los grupos se expanden y contraen y pueden volver a sacar sus hijos al nivel
principal. Posición, dimensiones, rotación, color, radio
de esquina, contenido y tamaño de texto se confirman al terminar la edición y
crean un único comando reversible. Los valores inválidos no alteran el
documento. Crear, mover, reordenar, anidar, editar y eliminar pasan por el mismo historial. También
permite guardar y abrir la copia privada local; si existe trabajo sin guardar
exige confirmación antes de reemplazarlo.

La mesa activa se puede exportar a PNG a resolución lógica o a un subconjunto
SVG que conserva fondo, orden, grupos, rectángulos, elipses, triángulos, estrellas, radios individuales,
rotación, colores, opacidad y texto.
Ambos formatos se escriben de forma temporal y se renombran al completar. En
Windows el destino preferido es `Descargas/Vectory`; Android ofrece un área
externa específica de la aplicación. Si la plataforma rechaza el destino se usa
el directorio de documentos de la aplicación y la interfaz comunica la
ubicación efectiva. El SVG todavía no promete layout tipográfico idéntico entre
visores.

Imágenes, múltiples artboards y una acción Android para compartir/guardar
mediante el sistema pertenecen a incrementos posteriores.

El décimo incremento activa lineal, circular y angular en el panel flotante,
con paradas y geometría editables. Los documentos se guardan como JSON v5 y
se siguen leyendo v1–v4. Canvas/PNG representan los tres tipos; SVG soporta
lineal/circular y muestra un error que recomienda PNG cuando contiene angular.
El contrato de relleno y opacidad está en
[ADR 0007](../../docs/adr/0007-gradient-fills.md).

El undécimo incremento conecta la [biblioteca de rellenos](../../docs/ux/fill-library.md)
del Lab: guardado completo, carpetas, recientes y aplicación a otros proyectos.
La biblioteca local usa un archivo v1 separado y deshacer propio; al incorporar
este incremento el documento continuaba en JSON v5.

El inspector de Estilo conecta Bordes: color, ancho uniforme/por lado, sólido,
discontinuo o punteado y posición interior/centrada/exterior. Edita el cuadro
en texto y el contorno uniforme en primitivas. Preview cancelable, un paso
de historial, JSON v6 compatible con v1–v5 y exportación PNG y SVG vectorial.
Véase [panel de bordes](../../docs/ux/borders.md).

## Bordes apilados y texto (2026-10-05)

Hasta 32 bordes por nodo, Letras/Cuadro, selector completo de color/gradientes y
biblioteca compartida. Edición automática cancelable, posición por iconos y
patrones con densidad, tramo/espacio y extremos. JSON v7 migra v6; PNG y SVG
usan geometría vectorial común. Angular requiere PNG. Véanse
[ADR 0010](../../docs/adr/0010-stacked-borders-and-text-outlines.md) y
[fuente de contornos](assets/fonts/README.md).

## Estabilización F0 (2026-11-11)

El arranque carga el archivo local antes de mostrar el editor; una lectura fallida
bloquea la escritura en esa sesión y muestra un aviso para proteger las copias.
El cierre Windows, incluido Alt+F4, pide guardar/descartar y revalida cambios
aparecidos durante el guardado. JSON v8 conserva cristal experimental ya guardado
sin habilitar un panel nuevo de creación; [ADR 0019](../../docs/adr/0019-experimental-glass-document-compatibility.md).
[Comprobaciones y límites](../../docs/devlog/f0-stabilization-2026-11-11.md).

## Borrador automático F1 (2026-11-11)

Cada proyecto protege contenido confirmado en un journal separado: dos segundos
de quietud y hasta diez durante edición continua cuando puede persistir. No
guarda previews ni modifica el último guardado manual. El arranque/Home recuperan
borradores y el indicador ofrece estado y reintento. Cerrar sin guardar descarta
el journal; cancelar conserva la sesión. Es recuperación local, no un formato
público ni historial de versiones.
[Contrato](../../docs/adr/0020-local-document-recovery-journal.md),
[pruebas y medición](../../docs/devlog/f1-autosave-2026-11-11.md).
