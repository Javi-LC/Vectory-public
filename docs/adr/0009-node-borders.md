# ADR 0009 — Bordes vectoriales de nodo y JSON v6

Fecha: 2026-10-05  
Estado: Sustituido por [ADR 0010](0010-stacked-borders-and-text-outlines.md).
El texto siguiente conserva la decisión histórica de v6.

## Contexto

El usuario pide conectar Bordes desde una referencia de panel flotante con color,
grosor uniforme/por lado y estilo. El contorno debe sobrevivir a guardar, deshacer
y exportar y consumir la base común de presentación.

## Decisión

Rectángulos, primitivas y texto admiten un `NodeBorder` opcional e inmutable,
Dart puro: color ARGB, cuatro grosores en unidades de documento (0–1024), estilo
sólido/discontinuo/punteado y alineación interior/centrada/exterior. Ausente
significa sin borde; cero conserva un lado sin pintarlo. Elipse, triángulo y
estrella requieren grosor uniforme. En texto se bordea el cuadro, no los glifos.
Grupos no tienen borde propio. Cambiar de modo a uniforme toma el grosor superior;
el modo de edición de cuatro valores iguales es estado de presentación.

JSON v6 conserva relleno, geometría y capas. Lee v1–v5 sin añadir bordes; guardar
escribe v6. Los lectores anteriores rechazan v6 explícitamente. Se rechazan
colores, enums, grosores y combinaciones no admitidos; no se convierten bordes
esenciales a otro estilo. El alfa del borde se multiplica por el alfa base que
actualmente representa Opacidad en el inspector (ADR 0007). No se introduce una
capa de composición global ni se cambia el contrato de rellenos.

La edición usa la transacción de propiedades: preview sin revisión, un único
reemplazo al aplicar, cancelación del snapshot exacto. Borde y relleno tienen
sesiones distintas. Guardar/exportar/atajos terminan la sesión; clic exterior
confirma y continúa su acción. Geometría, bloqueo y visibilidad retienen el borde.

## Geometría y exportación

- Rectángulos/cuadros: anillo entre contornos exterior e interior, con radios
  elípticos derivados de cada grosor. Un hueco colapsado se elimina, sin tamaños
  negativos. Las esquinas inicialmente cuadradas siguen cuadradas. Relleno y
  borde usan el mismo límite de radios al redimensionar el rectángulo.
- Primitivas: trazo uniforme con unión redondeada. Interior/exterior recortan
  un trazo de doble grosor con el contorno original o su complemento. En punteado
  esa alineación recorta también los círculos del contorno.
- Discontinuo: tramo de tres grosores y hueco de dos. Por lado, cada lado comienza
  su patrón y recorta su región del anillo. Los trazos cubren toda su banda.
- Punteado: centros derivados de líneas/arcos analíticos y separados dos grosores.
  SVG emite círculos explícitos para conservar los mismos centros que PNG.
  Las longitudes de arco para colocar centros se estiman con 32 cuerdas por arco;
  las curvas y los círculos pintados siguen siendo vectores.
- La densidad máxima es 4096 repeticiones por contorno/lado. Sólo cuando el período
  nominal excedería esa densidad se amplía proporcionalmente, en ambos adaptadores.
  Es una regla del patrón vectorial, nunca una rasterización o preview distinta.

Los comandos de geometría son compartidos por Canvas/PNG y SVG. Rotación aplica
al relleno y al borde. PNG recorta al artboard; SVG conserva el viewBox. Las cajas
de selección y tamaño siguen midiendo la geometría original. La exportación SVG
angular conserva la restricción explícita del ADR 0007 aunque el nodo tenga borde.

## Alternativas y costes

Estado sólo visual pierde guardado/historial. Un stroke SVG centrado no conserva
alineación o lados diferentes. Máscaras bitmap/saveLayer añaden coste y pierden
estructura vectorial: se usan paths, clips y círculos. Los bordes discontinuos
requieren derivar subtrazos; su coste de registro CPU se mide antes de introducir
reutilización. Una caché LRU de presentación, indexada por identidad de nodo inmutable, retiene
paths/clips/subtrazos y centros. Se limita a 256 entradas y 32768 partes; un nodo
nuevo deriva su pintura de nuevo y el historial conserva la fuente lógica. La
ruta sin caché permite verificar píxeles exactos; no usa bitmaps ni saveLayer.
No se modifica el renderer experimental ni el Lab.

## Evidencia y seguimiento

[Panel de bordes](../ux/borders.md) fija la interacción y
[devlog](../devlog/README.md) registra pruebas, capturas, medición y builds.
La fidelidad se verifica con un decodificador SVG independiente además de PNG.
La rasterización de círculos a resolución pequeña puede diferir en antialiasing;
la comparación geométrica se realiza también a 4x. FPS, IME y lectores requieren
campañas adicionales en dispositivos físicos.
