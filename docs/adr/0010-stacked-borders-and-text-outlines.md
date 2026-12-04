# ADR 0010 — Bordes apilados, rellenos compartidos y contornos de texto

Fecha: 2026-10-05  
Estado: Aceptado. Sustituye el contrato de borde único/color sólido/cuadro de
texto del [ADR 0009](0009-node-borders.md).

## Contexto

El usuario pide elegir letras o cuadro, usar el mismo selector de rellenos con
biblioteca/gradientes, añadir varios bordes, ajustar patrones cerrados y editar
sin botón Aplicar. Cada borde necesita identidad por su posición en una lista
ordenada y una referencia exterior coherente.

## Decisión

JSON v7 guarda `borders[]` en cada nodo hoja, con hasta 32 bordes. Cada entrada
conserva color/alfa, gradiente opcional, cuatro grosores, estilo, alineación,
destino de texto, densidad, longitud/espacio y extremos rectos/redondeados. La
lista es inmutable y participa en igualdad, movimiento, historial y guardado.
V1–v5 siguen sin bordes; v6 migra su único `border` manteniendo el cuadro de
texto y el patrón histórico. Lectores anteriores rechazan v7 explícitamente.

Las formas siguen usando su contorno. Al añadir sobre texto se selecciona Letras;
el usuario puede cambiar cada borde a Cuadro. Letras requiere grosor uniforme;
Cuadro mantiene los cuatro lados. La edición modifica sólo la entrada elegida,
incluye la creación/eliminación en la transacción y conserva las demás.

Interior siempre usa la figura original: banda de cero hacia dentro. Exterior
usa el exterior acumulado de los bordes anteriores como límite interior. Centro
se centra en ese límite y añade medio grosor al exterior acumulado. Interior no
amplía ese límite. Para rectángulos se calcula por lado; en texto, letras/cuadro
mantienen exteriores separados porque son contornos distintos. Cambiar o quitar
una entrada recalcula las siguientes a partir del modelo, sin offsets persistidos.

Color usa `EditorColorPicker` completo, biblioteca y `SavedFill` atómico; la
muestra compartida representa transparencia y gradientes. El borde conserva su
alfa y multiplica la Opacidad existente del objeto como en ADR 0009. Lineal,
radial y angular se pintan en Canvas/PNG; SVG conserva la restricción explícita
del angular. Los cambios son visibles en el momento, sin botón Aplicar; X/clic
fuera terminan un único comando. Escape/Cancelar restauran el snapshot.

## Contornos y patrones

- Las letras usan la instancia Inter 700 del editor. `glyph_path` 2.0.1 parsea
  el asset licenciado en Dart puro; curvas, kerning, ligaduras y acentos compuestos
  forman un path compartido por relleno, borde y SVG. Se mantiene el contrato
  actual de una línea. El modelo conserva texto editable, nunca un bitmap.
- `clipper2` 0.0.3 resuelve offsets y diferencias de contornos complejos,
  incluyendo los huecos de letras y estrellas. Su entrada aproxima las curvas
  a polilíneas con tolerancia de 0,005 unidades (límite de subdivisión 12; arcos
  hasta 2048 piezas) y precisión de offset de 0,001. Los rellenos de las letras
  mantienen Béziers originales; los bordes derivados siguen siendo vectores.
- Cada contorno cerrado elige un número entero de repeticiones del período
  solicitado. Los puntos se reparten a lo largo del contorno; discontinuo sitúa medio
  hueco antes del primer tramo y después del último. Canvas y SVG consumen los
  mismos fragmentos explícitos, evitando que cada motor cierre el patrón por
  separado. Lados de distinto ancho mantienen patrones individuales, ajustados también a
  un número entero para no terminar con un tramo parcial.
- Densidad: 25–400%. Tramo/espacio: 0,25–20 veces el grosor. Extremos rectos o
  redondeados; en punteado controla puntos cuadrados/circulares. El límite portátil
  de 4096 repeticiones se distribuye entre bordes y, para letras/primitivas, entre
  sus contornos; los cuatro lados independientes del rectángulo se reparten el presupuesto
  por borde. No se degrada a imágenes para exportar.

## Coste y límites

El adaptador carga la fuente antes de iniciar la aplicación. Las llamadas al
parser reciben bloques de hasta 512 unidades UTF-16 y geometría escalada desde
una unidad tipográfica. Los outlines tienen LRU de 128 nodos/32768 comandos;
el parser limita sus cachés de glifos y shaping. La pintura nativa mantiene
256 entradas/131072 comandos, fragmentos y puntos, ahora contando también la
complejidad de los paths. Una referencia sin caché verifica píxeles idénticos.
La medición de 12 textos con dos bordes mostró expulsiones con 32768 partes;
131072 retiene esa escena sin recalcular sus offsets en cada repintado. La
construcción fría sigue siendo costosa y requiere perfilado en release/hardware.

Inter es la fuente actual; esto no introduce selección de familias ni un motor
completo de shaping RTL/fallback/emoji. El contorno disponible lo determina esa
fuente. SVG de texto con borde en Letras exporta los paths y conserva su aspecto
sin exigir Inter al visor; el SVG de texto corriente mantiene el contrato previo.
Cambiar a Cuadro conserva la misma fuente y layout del texto en el editor.

Pruebas de codec/migración, historial, patrones, PNG/SVG y escritorio/móvil,
capturas, registros CPU y builds se registran en el [devlog](../devlog/README.md).
No acreditan FPS o accesibilidad con hardware físico.

## Fuentes técnicas y licencias

- [glyph_path](https://pub.dev/packages/glyph_path): BSD-3-Clause, parser/layout
  Dart; no sustituye HarfBuzz en todos los scripts.
- [clipper2](https://pub.dev/packages/clipper2): BSL-1.0, offsets y booleanas Dart.
- [fontTools instancer](https://fonttools.readthedocs.io/en/latest/varLib/instancer.html):
  preparación reproducible de la instancia estática; sólo herramienta de desarrollo.
- `assets/fonts/LICENSE-Inter.txt`: SIL OFL; no se incorpora otra fuente externa.
