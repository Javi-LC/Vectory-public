# Snapping en el UI Lab

Estado: prototipo interactivo de 2026-09-30. No es aún el motor integrado en
el documento de producción de Vectory.

## Contrato y separación

`lib/snapping/snap_engine.dart` es Dart puro, sin Flutter ni mutación de
documentos. Una sesión se abre una vez por gesto con el rectángulo del lienzo,
los objetivos visibles, los IDs seleccionados, el zoom en píxeles de pantalla
por unidad de documento y `SnapOptions`. `move` y `resize` reciben la geometría
propuesta por el puntero y devuelven geometría resuelta, guías y contadores.
`rotate` recibe el ángulo crudo y la distancia del tirador al centro en píxeles;
`cornerRadius` recibe el radio crudo, la esquina activa, los otros radios y
la caja de la figura. `matchSize` compara ancho y alto locales durante el
resize rotado; `SnapTarget.localSize` permite dar las dimensiones originales
de una referencia rotada, cuya caja envolvente sería engañosa. Estas llamadas
devuelven el valor ajustado sin mutar el modelo.
`clear` libera la histéresis al terminar/cancelar el gesto. Para selección
múltiple, `SnapRect.enclosing` calcula la caja conjunta y `selectedIds` evita
que los miembros se enganchen entre sí.

```text
índice espacial por gesto → candidatos cercanos → puntuación por eje/valor
                       → histéresis → geometría + guías temporales
```

El adaptador visual `lib/canvas_selection_demo.dart` conserva por separado la
geometría cruda bajo el puntero y la geometría con snap: el imán nunca cambia
el origen de la siguiente actualización. Las guías desaparecen al soltar y no
se serializan. El color procede del acento del tema. Alt izquierdo/derecho
desactiva el snap temporalmente en el Lab; la tecla es provisional y está
centralizada en `SnappingInputPolicy`.

## Capacidades verificadas

- Centro y cuatro bordes del lienzo; bordes, centros y esquinas de otros
  objetos mediante ejes X/Y independientes.
- Guías de alineación que abarcan los elementos relacionados, incluso con
  espacio entre ellos, y se limitan a un contexto visual cercano.
- Separación igual horizontal y vertical, entre dos objetos y como
  continuación de filas/columnas; puede combinarse con alineación del otro eje.
- Diagonales de ±45° desde el centro de un objeto. Si dos objetos forman una
  diagonal, se detectan también su punto medio y la continuación con la misma
  distancia entre centros. Estas relaciones desplazan ambos ejes juntos; una
  alineación ortogonal ya bloqueada conserva prioridad para evitar saltos.
- Centrado geométrico entre dos objetos alineados en fila o columna, separado
  de la igualdad entre huecos de borde. Cuando ambas coinciden, se prioriza la
  guía numérica de separación. Una pareja de objetos también puede formar una
  columna/fila si sus proyecciones laterales se solapan aunque sus centros no
  coincidan; eso permite centrar en ambos ejes en la disposición de la captura.
- Resize contra bordes/centros y coincidencia independiente de ancho/alto.
  En una figura girada también coincide el tamaño local, manteniendo fijo el
  borde opuesto al tirador; se dibuja una medida temporal sobre el eje girado.
- Giro a pasos configurables de 45° por defecto, y al ángulo de figuras
  cercanas. El umbral se mide como desplazamiento del tirador en píxeles, no
  como un ángulo fijo: un tirador más alejado permite mayor precisión.
- Radio de una esquina igual al de las otras tres de la misma figura o al de
  una figura cercana. Si dos esquinas correspondientes están colocadas de modo
  que sus centros de curvatura pueden coincidir, se ajusta al radio concéntrico
  y se dibuja un anillo temporal en dicho centro. La guía indica el radio.
- Histéresis por candidato y umbrales en pantalla: 6 px de captura, 10 px de
  liberación. El zoom no altera la sensación del imán.
- Opciones independientes para objetos, lienzo, guías inteligentes, espaciado,
  coincidencia de tamaño, giro, igualdad de radios, concentricidad y uso de
  objetos bloqueados como objetivos. Ocultos y seleccionados no son objetivos.
- Índice espacial construido al inicio del gesto, con un máximo configurable
  de 96 objetivos cercanos evaluados por movimiento. `SnapMetrics` informa
  cuántos objetivos y candidatos se consideraron.

## Límites honestos del prototipo

- La escena del Lab tiene una figura manipulable y tres referencias visuales;
  aún no hay selección múltiple interactiva conectada al documento real. El
  contrato del motor y las pruebas sí ejercitan la caja conjunta.
- El motor resuelve alineaciones de posición con cajas paralelas a los ejes.
  El adaptador usa la caja envolvente al **mover** una figura rotada y su tamaño
  local al **redimensionarla**: coincide ancho/alto, pero aún no engancha su
  borde girado a bordes/centros de otros objetos. El giro y la igualdad de
  radios sí funcionan con figuras rotadas, pero la concentricidad se desactiva
  en ese caso: calcularla necesita la geometría de las curvas transformadas,
  no la caja alineada a los ejes.
- En el Lab el zoom es 1; pruebas del motor verifican 25 %, 100 % y 400 %.
- No hay todavía grids, guías manuales, safe areas ni guías persistentes.
- El límite de 96 vecinos protege el tiempo por actualización, pero podría
  omitir un objetivo en escenas extremadamente densas. Ese compromiso requiere
  evaluación con documentos reales y un índice más preciso si aparece.

## Verificación de rendimiento

`dart run tool/snap_engine_benchmark.dart` prepara 2.000 rectángulos y ejecuta
2.000 actualizaciones de calentamiento y 10.000 medidas. Tras añadir la
detección diagonal y la validación de parejas con proyecciones solapadas, la
repetición del 2026-09-30 en el Windows de desarrollo, con Dart VM/JIT,
produjo p50 111 µs, p95 179 µs, p99 238 µs y máximo 847 µs en `resolve`;
como máximo examinó 96 objetivos y 65 candidatos. Son mediciones del recorrido
de movimiento, no de los ajustes escalares de giro/radio ni del renderizado.
Son tiempos del algoritmo aislado, no frame times. Antes de portar a
`apps/vectory/`, medir entrada, evaluación, pintura y overlays juntos en
Windows y Android, con los escenarios S1/S2 y compilaciones profile/release.
