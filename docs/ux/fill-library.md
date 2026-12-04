# Biblioteca de colores y gradientes

Fecha: 2026-10-05. Undécimo incremento del traspaso del Lab.

## Uso

El panel de Relleno incorpora la fila de guardar y la «Biblioteca de colores»
de `labs/vectory_ui_lab/lib/saved_colors_section.dart`: muestra del relleno,
selector de carpeta, guardar, recientes, carpetas con miniaturas y vista interior.
Se conserva el panel flotante, con hasta 520 px para sólido y 660 para gradiente,
limitado a ventana, área segura y teclado; el contenido puede desplazarse.
Mostrar la biblioteca no modifica la cámara ni el documento.

La instalación empieza con «Mis colores» vacía. No se importan colores, carpetas
ni ejemplos del Lab. Guardar confirma antes cualquier HEX/RGB/HSL pendiente y
copia el relleno completo: sólido o tipo, paradas, centro, ángulo, radio y alfa del
gradiente, incluida la opacidad del objeto. La biblioteca pertenece a la
instalación local y se comparte entre proyectos.

Elegir una muestra previsualiza el relleno completo sobre la selección actual;
no lo aplica sólo a una parada. X/clic fuera confirman una sola operación de
historial del documento. Escape/volver cancelan esa aplicación. La biblioteca
conserva lo guardado aunque se cancele la edición del objeto.

## Organización

- Crear carpeta y cambiar nombre usan el menú flotante del editor con texto
  seleccionado, sin un diálogo nativo. Nombres de 1–60 caracteres tras quitar
  espacios exteriores; no se exige que sean únicos.
- Menú contextual de carpeta: mover, renombrar, duplicar y eliminar. «Mover
  carpetas» activa el arrastre y «Listo» lo termina. La última carpeta no se borra.
- Pulsación prolongada de una muestra: reordenar dentro de la carpeta o arrastrar
  a una carpeta de la franja superior. El menú de los puntos o clic derecho
  permite mover a otra carpeta y eliminarla sin arrastrar.
- Deshacer en la cabecera recupera hasta 20 operaciones de biblioteca durante
  la sesión. Es independiente de Ctrl+Z y del historial de cada proyecto.
- Hasta seis recientes reales, sin duplicados de un mismo relleno, al guardarlos,
  seleccionarlos o confirmar su uso. Abrir/cerrar sin cambiar relleno no añade
  historial al documento. Las miniaturas representan también gradientes.

## Persistencia y errores

`FillLibrary`/`SavedFill` son Dart puro e inmutables. La biblioteca v1 reside en
`libraries/fills.library.json` dentro del directorio de soporte de la aplicación,
separada de los documentos JSON v5 y del catálogo de proyectos. No cambia el
formato del documento, ni depende de un nombre o ruta de proyecto.

El controlador agrupa escrituras con 180 ms de espera y las serializa. Se vacía
la cola al pasar a segundo plano y al cerrar Windows. El archivo se escribe con
flush a `.tmp` y se reemplaza conservando `.bak`; la carga elige la copia válida
con mayor revisión. Si todas fallan, se conserva el archivo y se bloquean los
cambios hasta reintentar; no se sustituye por una biblioteca vacía. Si falla el
guardado, se conservan los cambios en memoria y aparece Reintentar. Un fallo de
guardado pendiente impide cerrar por el control de cierre propio de Windows.

Límites: 100 carpetas, 2048 rellenos, seis recientes y 2 MiB por archivo.
No hay sincronización entre dispositivos ni undo persistido entre reinicios.
La estructura, límites y separación están en [ADR 0008](../adr/0008-fill-library.md).

## Evidencia y límites

Las pruebas de modelo, recuperación, errores, historial independiente y uso en
ancho/estrecho y las compilaciones se registran en el [devlog](../devlog/README.md).
No sustituyen validación de FPS ni accesibilidad/táctil en hardware físico.

## Reutilización en Bordes

El panel de [Bordes](borders.md) reutiliza el selector completo y su biblioteca,
con relleno atómico y muestra compartida de alfa/gradiente. Color se edita
con los mismos controles y espacios que Relleno; la subedición puede cancelarse
sin perder las otras opciones del borde.
