# ADR 0020 — Borrador automático separado del guardado manual

Fecha: 2026-11-11  
Estado: Aceptado para el primer incremento de F1; formato nativo público pendiente.

## Contexto

El catálogo de Home sólo protege organización. Un cierre inesperado todavía
puede perder el contenido no guardado. Autosalvar sobre el archivo principal
eliminaría la distinción entre confirmar cambios y cerrar sin guardarlos.
Persistir previews grabaría gestos o selectores que el usuario puede cancelar.
Los presupuestos afectados son latencia de entrada, I/O y espacio por proyecto.

## Decisión

Añadir `DocumentRecoveryStore` como capacidad opcional del adaptador, sin añadir
tipos Flutter ni estado de sesión al documento. Cada archivo tiene un journal
hermano `.recovery`, con su temporal y copia anterior. Usa el mismo JSON v8,
validación, límite de 16 MiB por copia y cola de I/O del directorio que el guardado
manual. La copia principal no cambia al guardar un borrador.

Un coordinador por proyecto observa cambios confirmados. Espera dos segundos de
inactividad y hasta diez segundos durante edición continua, siempre que no haya
un gesto u operación que deba finalizar primero. Selección, cámara y previews
no reinician la espera ni se serializan. No se añaden serialización o escrituras
por frame. Nuevos proyectos, duplicados e importaciones tienen borrador propio,
incluso si siguen vacíos; el ejemplo inicial intacto no se autosalva.

Al pasar a segundo plano se intenta vaciar la cola. Si hay un gesto activo se
guarda únicamente la instantánea confirmada anterior. El sistema operativo puede
terminar el proceso antes de completar esa operación: no se promete recuperación
del último evento ni de campos aún sin confirmar.

## Recuperación y confirmación

- El arranque lee principal y journal antes de mostrar el editor. Escoge el
  borrador de mayor revisión y conserva la última revisión guardada manualmente.
  Un borrador recuperado sigue pendiente de Guardar; no se copia automáticamente
  sobre el principal. Home descubre también proyectos que sólo tienen journal.
- Revisión igual con contenido distinto o identidades incompatibles se rechazan.
  Un journal totalmente ilegible no se oculta detrás de un principal legible;
  el arranque conserva los archivos y bloquea escritura en esa sesión.
- Una copia manual ilegible con journal válido permite recuperar el borrador
  conservando el principal. No se supone que una copia ausente/ilegible esté vacía.
- Guardar confirma la instantánea manual y limpia sólo borradores de revisión
  igual o anterior. No elimina copias ilegibles o posteriores como efecto lateral.
  Una escritura de borrador anterior al journal se rechaza explícitamente.
- Cerrar sin guardar pausa los coordinadores, espera escrituras aceptadas y
  elimina el journal tras la elección explícita. El principal permanece intacto.
  Cancelar o un fallo de cierre reanuda la protección. Tras aceptar el cierre
  nativo, el worker no vuelve a crear un borrador descartado.
- Abrir copia local aplica la decisión de descarte al journal y conserva cualquier
  edición aparecida durante la lectura. Cerrar una pestaña mantiene su proyecto
  en Home y no equivale a descartar contenido.

## Estado y errores

El indicador distingue guardando, borrador protegido, recuperado y error. El punto
de cambios sin guardar sigue refiriéndose a la copia manual. Un error no inicia
un bucle de reintentos: se reintenta al editar de nuevo, al vaciar explícitamente
o al pulsar el indicador. La sesión sigue siendo editable.

## Retención y límites

Se conserva el borrador más reciente y la copia anterior; el temporal puede
recuperar una escritura interrumpida. No es historial de versiones/checkpoints.
No hay poda por antigüedad ni eliminación automática de proyectos del usuario.
El máximo nominal de seis copias de 16 MiB es 96 MiB por proyecto, excluyendo
catálogo, biblioteca y futuras imágenes. No se altera el formato del documento.

Se conserva `flush`/rename del almacenamiento actual. No se promete fsync de
directorio, resistencia a un corte eléctrico real, coordinación entre varias
instancias ni portabilidad de un contenedor con recursos todavía inexistente.

## Alternativas

- Guardar siempre sobre el principal: simple, pero hace ambiguo descartar cambios.
- Serializar cada evento: trabajo redundante y guarda previews no confirmadas.
- Versionar cada edición: mayor espacio, retención y UX antes de validar el flujo.
- Journal acotado independiente: reutiliza garantías y preserva Guardar/Descartar.

## Evidencia y seguimiento

[Implementación, pruebas y medición exploratoria](../devlog/f1-autosave-2026-11-11.md).
F1 continúa con apertura/guardado mediante el sistema, contenedor con recursos y
transferencia Android/Windows. Las mediciones físicas de ambas plataformas y
frame pacing siguen pendientes; el probe de almacenamiento no mide FPS.
