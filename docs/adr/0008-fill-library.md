# ADR 0008 — Biblioteca local de rellenos separada del documento

Fecha: 2026-10-05  
Estado: Aceptado

## Contexto

El usuario confirma que los gradientes funcionan y solicita la biblioteca del
Lab para guardar, organizar y reutilizar colores y gradientes entre proyectos.
La organización no debe cambiar revisión ni historial de un documento.

## Decisión

`SavedFill` contiene ARGB y gradiente opcional inmutable, con toda su geometría
y transparencia. `FillLibrary` contiene carpetas planas ordenadas, entradas,
recientes, revisión e identificador monotónico; su formato JSON propio es v1.
El documento permanece en v5. No se guarda una referencia mutable desde los
objetos a la biblioteca: aplicar copia el valor y editar luego el objeto no
modifica muestras ya guardadas.

Un controlador compartido por la pantalla/sesiones del editor es dueño de la
biblioteca local. Los componentes del Lab se adaptan a snapshots del modelo;
sus fixtures no llegan a producción. La carga es asíncrona y el disco no
participa en la pintura ni en cada preview de color.

Las escrituras se agrupan, serializan y reemplazan con `.tmp`/`.bak` siguiendo
el patrón ya empleado por documentos/catálogo. Se conserva la copia válida con
mayor revisión; una carga fallida no habilita una nueva biblioteca vacía que
pueda sobrescribir datos existentes. Los fallos se muestran y permiten reintentar.

La biblioteca mantiene hasta 20 snapshots para deshacer dentro de la sesión;
recientes no consumen este historial. El historial del documento sólo registra
la aplicación confirmada del relleno, mediante la transacción existente.

## Consecuencias

La biblioteca se comparte en una instalación, sin introducir sincronización o
recursos enlazados en los proyectos. Sus cambios sobreviven al reinicio, pero
el deshacer de biblioteca es temporal. Los límites de archivo/entradas y el
contrato visual se documentan en [biblioteca](../ux/fill-library.md).

## Alternativas consideradas

- Estado sólo dentro del selector: pierde la biblioteca al cerrar el panel.
- Paletas dentro de cada documento: no comparte entre proyectos y mezcla
  organización con el historial del contenido.
- Guardar sólo la parada activa de un gradiente: no permite reutilizar el relleno.
- Recurso enlazado: cambia todos los objetos al editar una muestra y requiere
  otro contrato de recursos; queda fuera del flujo solicitado.

## Evidencia y seguimiento

Pruebas y compilaciones en [devlog](../devlog/README.md). Quedan por medir
hardware y accesibilidad física; sincronización/importación de bibliotecas no
forma parte de este incremento.
