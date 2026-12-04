# Panel flotante de Bordes

Fecha: 2026-10-05. Usa los [controles compartidos](editor-controls.md) y el
contrato del [ADR 0010](../adr/0010-stacked-borders-and-text-outlines.md).

Bordes en Estilo muestra una fila por contorno con muestra, estilo y X individual.
El + junto al título añade otro borde y abre su panel numerado. El primero nace
interior, sólido, de 1 unidad y color 222222; los siguientes nacen exteriores.
Cada panel edita solamente su entrada. La altura se adapta al espacio disponible;
el cuerpo desplaza en ventanas pequeñas y con teclado, manteniendo el cierre accesible.

En texto, Destino ofrece Letras o Cuadro. Un borde nuevo comienza en Letras y
sigue los contornos de los glifos, incluidos sus huecos. Letras usa grosor
uniforme; Cuadro permite uniforme o cuatro lados. Las formas conservan su
contorno habitual. Cambiar a Letras normaliza el grosor usando el superior.

Color reutiliza el selector de relleno completo: sólido, lineal, radial, angular,
HEX/RGB/HSL, alfa, paradas, geometría y biblioteca de colores/gradientes debajo.
La muestra compartida representa el relleno real. Cerrar el selector mantiene
la edición; Escape/volver atrás restaura solamente su color/gradiente previo.
La sesión del borde sigue abierta y conserva una sola acción de historial.

Grosor coloca el valor a la izquierda y los controles uniforme/por lado a la
derecha. En modo por lado, Superior, Derecho, Inferior e Izquierdo mantienen sus
etiquetas separadas de los valores. El valor común muestra Mixto; escribir en él
actualiza todos los lados. Cero oculta el lado. Elipse, triángulo, estrella y Letras
requieren ancho uniforme.

Posición usa tres iconos compactos con tooltip: Interior, Centro y Exterior.
Interior permanece dentro de la figura original. Exterior parte del exterior
acumulado de los bordes anteriores; Centro se centra en ese exterior y lo amplía
medio grosor. Los interiores no amplían la referencia exterior. Letras y Cuadro
mantienen referencias distintas.
En rectángulos con esquinas redondeadas, el radio del contorno interior
se reduce progresivamente al aumentar el grosor y conserva su curva
mientras quede un hueco interior.

Estilo ofrece Sólido, Discontinuo y Punteado. Los patrones reparten un número
entero de repeticiones para cerrar sin un último tramo cortado. Discontinuo y
Punteado muestran Densidad y extremos rectos/redondeados (puntos cuadrados o
circulares). Discontinuo añade Tramo y Espacio, en múltiplos del grosor.
Los campos inválidos restauran su valor; los pendientes se confirman antes de
cambiar modo, estilo, posición, destino, abrir color o cerrar.

Las opciones se previsualizan automáticamente: no hay botón Aplicar en Bordes.
X, clic fuera o su misma fila terminan la sesión en un único comando.
Cancelar, Escape fuera de un campo o volver atrás restauran el snapshot completo,
incluida la ausencia del borde recién creado. Escape dentro de un campo descarta
primero su entrada. Cambiar de borde termina la sesión anterior; eliminar uno
conserva los demás. Deshacer restaura la lista y su orden. Guardar, exportar,
cerrar y deshacer/rehacer terminan la sesión antes de continuar.

Se mantienen selección, bloqueo/visibilidad heredada, cámara y sesiones de
pestañas. El contorno exterior puede superar la caja geométrica; ésta conserva
su función de tamaño, selección y snapping.

El formato v7 persiste hasta 32 bordes y migra el borde v6 sin cambiar su destino
Cuadro. PNG y SVG comparten la geometría; angular requiere PNG. Texto en Letras
conserva su aspecto vectorial en SVG. La fuente actual es Inter y una línea;
esto no introduce selección de fuentes ni shaping completo RTL/fallback/emoji.

Pruebas de interacción en escritorio/móvil, historial, codec y exportación,
capturas y builds se registran en el [devlog](../devlog/README.md). La validación
de gestos, accesibilidad y rendimiento en dispositivos físicos sigue pendiente.
