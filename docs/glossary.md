# Glosario

## A

**ADR:** registro de una decisión arquitectónica duradera, su contexto y consecuencias.

**Artboard / mesa de trabajo:** región finita del documento destinada normalmente a exportación.

## B

**Backend gráfico:** implementación que transforma comandos de dibujo en trabajo para CPU/GPU.

**Bounds:** límites geométricos o visuales de un objeto, usados para selección, culling e invalidación.

## C

**Caché descartable:** dato derivado que puede reconstruirse y nunca es la fuente de verdad.

**Culling:** exclusión del trabajo de objetos que no pueden contribuir al viewport o salida actual.

## D

**Documento:** intención persistente del usuario: nodos, propiedades, relaciones, recursos y metadatos.

**DPI/escala de pantalla:** relación usada por el sistema para convertir unidades lógicas en píxeles físicos; no equivale al zoom del documento.

## E

**Escena evaluada:** representación derivada con transformaciones, geometría y estilos resueltos para renderizado e interacción.

## F

**Frame pacing:** regularidad con la que los frames llegan a pantalla; un promedio alto puede ocultar tirones.

**Fixture:** documento/entrada fija y versionada usada para reproducir pruebas y benchmarks.

## G

**Gesto:** secuencia continua de entradas interpretada como una acción, por ejemplo zoom o transformación.

**Glassmorphism contenido:** translucidez y desenfoque limitados a superficies que aportan jerarquía, con fallback y presupuesto.

## H

**Hit-testing:** proceso de determinar qué objeto o controlador corresponde a una posición de entrada.

## I

**Invalidación incremental:** recálculo y repintado sólo de datos afectados por un cambio.

## L

**Latencia de entrada:** tiempo desde que el sistema recibe una entrada hasta que su efecto visual se presenta.

## N

**Nodo:** elemento identificable del documento, como grupo, forma, texto o imagen.

**No destructivo:** operación que conserva la fuente y permite revisar o retirar el efecto sin pérdida innecesaria.

## P

**Percentil p99:** valor por debajo del cual cae el 99% de las muestras; útil para detectar cola de frames lentos.

**Presupuesto de frame:** tiempo máximo disponible para producir un frame antes de perder la cadencia objetivo.

## R

**Raster:** imagen representada por píxeles.

**Round-trip:** guardar/convertir y volver a abrir conservando los datos y apariencia comprometidos.

## S

**Snapping:** ajuste temporal de posición o geometría a guías, objetos o intervalos.

**Snapshot:** vista coherente del estado en un instante; no implica que todo el historial use copias completas.

## V

**Vector-first:** modelo en el que la estructura vectorial y la editabilidad son fuente de verdad, aunque use raster internamente.

**Viewport:** cámara y región visible del espacio de documento.

## W

**Warm-up:** periodo inicial descartado para estabilizar compilación, cachés y recursos antes de medir.

