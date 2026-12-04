# Cristal en Effects Lab

Fecha: 2026-10-08. Estado: prototipo perceptual, [ADR 0016](../adr/0016-glass-material-lab.md).

Entrar con **Cristal** desde la barra de sombras. Volver conserva la sesión de
sombras. El cristal usa una sesión propia de ajustes, sin modificar proyectos.
Tarjeta, Cápsula, Círculo y Texto; fondos Colores, Texto, Oscuro y Transparente. Estos
fondos originales son vectores/texto, no imágenes de Apple.

**Editar cristal** abre controles compartidos: Desenfoque 0–32, Refracción 0–24,
Grosor 4–40, Reflejo 0–100% y Tinte con alfa. Las medidas representan unidades
del lienzo, aunque el control comparta el sufijo px del editor. El grosor define
el ancho del bisel, no una medida física. Regular/Clear son puntos de partida.
El tinte abre el selector existente; cancelar ahí restaura sólo ese subcambio.

Cerrar confirma una única acción; Cancelar/Escape restaura la instantánea.
Ctrl+Z y Ctrl+Shift+Z deshacen/rehacen. Copiar, pegar, exportar, volver o cambiar
forma/fondo finalizan la edición. Entradas inválidas se rechazan; un pegado
inválido conserva la previsualización activa. JSON `glassLabVersion=2` guarda material, texto y posición; lee v1 como cambio
sólo de material y no se ofrece como archivo de proyecto.

**Texto** aplica el material a las letras. El campo Texto confirma al pulsar
Enter o perder foco y permite hasta 24 unidades UTF-16 en una línea Inter Bold;
el texto se centra y encaja. Entradas vacías/multilínea se rechazan. El texto
mantiene los huecos vectoriales y se puede deshacer.

Arrastrar sobre el objeto mueve la pieza dentro del lienzo; conserva el punto
de agarre. Cada drag es una acción de undo; Escape o cancelar el puntero restaura
la posición. Arrastrar fuera mueve la cámara. Un hueco vacío de letra permite
paneo, porque no pertenece al relleno. Mostrar/cerrar controles no reencaja la
cámara. El cursor cambia la dirección de luz; **Animar fondo** mueve el fondo bajo una
forma fija. La animación se inicia explícitamente, nunca por defecto. El ojo
permite comparar con el fondo sin efecto; zoom/paneo y encajar mantienen el
panel fuera de la composición. En móvil el inspector va debajo y se desplaza.

**PNG** permite elegir 960×640 o 1920×1280 en el inspector. Exportar aplica
alta calidad automáticamente: renderiza vectores y derivados a doble resolución
por eje y reduce antes de codificar. El zoom no cambia la salida. Captura la
escena al pulsar y usa una caché propia; el botón muestra progreso y evita
exportaciones duplicadas. Conserva transparencia y huecos, sin controles ni
fondo de transparencia de la UI. Se guarda en temporal y copia la ruta.
Un límite de resolución rechaza la exportación; no se sustituye el material.
El medidor corresponde al viewport, no a los buffers temporales de PNG.
[Presupuestos y alcance](../adr/0018-glass-sampling-and-export.md).

Pendientes: revisión visual, reflejos por gesto táctil, contenido frontal/grupos,
varias capas de cristal, otras fuentes/multilínea, formas arbitrarias, contraste adaptativo y validación
física Android/Windows. El efecto no añade glass a menús o paneles de producción.

[ADR 0017: letras y movimiento](../adr/0017-glass-text-and-movement-lab.md).
