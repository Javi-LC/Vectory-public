# ADR 0023 — Formato de bloques de texto

Fecha 2026-11-25. Estado aceptado para el primer incremento F3.

## Decisión

El JSON v11 incorpora `textFormat` en nodos de texto. Guarda propiedades de
composición y tipografía en tipos Dart sin dependencia de Flutter. Cada
edición de formato se aplica como un reemplazo reversible del nodo.

El lienzo y PNG componen la caja con el mismo adaptador de Flutter e Inter
variable. Escribir varios renglones activa la composición si el bloque lo
permite. Los nodos con el contorno vectorial de letras o el cristal siguen
usando la composición que comparten esos efectos.

## Alternativas y límites

El trazador actual ya sirve para el contorno del texto sencillo. Extenderlo
para componer párrafos duplicaría el ajuste de líneas y el posicionamiento
de caracteres del motor de texto. Se usa `TextPainter` para componer
párrafos y se rechaza explícitamente SVG cuando la caja usa este formato.

El ancho y alto se controlan con la geometría del nodo. Los ejes `wght` y
`opsz` y las funciones OpenType dependen de las capacidades de Inter.
El formato se aplica al bloque. La importación de fuentes, las selecciones
de caracteres y la geometría de glifos quedan pendientes.

La escena S5 del presupuesto de rendimiento es el criterio de seguimiento
para layout, repintado, memoria y edición activa en Android y Windows.
