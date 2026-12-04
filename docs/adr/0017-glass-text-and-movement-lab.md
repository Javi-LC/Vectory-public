# ADR 0017 — Cristal en letras y movimiento reversible en el Lab

Fecha: 2026-10-08  
Estado: Aceptado para Effects Lab; superficie óptica de letras experimental.

## Contexto

El usuario acepta visualmente el primer cristal y pide probarlo con texto y mover
el objeto. El SDF analítico del [ADR 0016](0016-glass-material-lab.md) admite sólo
formas redondeadas; recortar esa forma a las letras dejaría reflejos y lente del
cuadro, en vez de los contornos interiores/exteriores de cada glifo.
Los presupuestos afectados son preparación inicial, memoria raster, muestreo del
shader y latencia de drag. El documento de producción permanece independiente.

## Decisión

El Lab añade Texto, una línea editable hasta 24 unidades UTF-16, usando los
contornos Inter Bold existentes del editor. Se centra la geometría y se encaja
hasta 760×220 unidades, sin agrandar sobre tamaño 180. El contorno vectorial
recorta la pintura y sirve al hit-test: conserva huecos, kerning y acentos según
el subconjunto tipográfico compartido. No añade otra librería/fuente.

Se retiene una máscara óptica del path: alfa gaussiano sigma 4, escala 2 por
unidad documental, soporte de cuatro sigmas más dos. El gradiente del alfa da
la normal; invertir la cobertura de un semiplano gaussiano aproxima profundidad
para el bisel. Se añade esa entrada al mismo shader de material, manteniendo
la ruta analítica para Tarjeta/Cápsula/Círculo. No se recalculan contornos o
máscara al mover el objeto, modificar el material o cambiar luz/zoom.

La máscara tiene máximo 2048 por lado y 4 MiB. El presupuesto conjunto de 48 MiB
cuenta fondo retenido, máscara anterior/nueva durante reemplazo y ambos fondos
al reemplazarlos. Buffers temporales/driver siguen fuera de esta contabilidad.
La fuente y el contorno continúan vectoriales; la máscara es sólo un derivado
óptico. No se rebaja resolución del fondo ni de la exportación silenciosamente.

El fondo se captura en su espacio original según bounds del objeto menos la
traslación del fondo. Los uniforms corrigen posición local para muestrear el
lugar recién ocupado. El material sigue reemplazando el prefijo con alfa
premultiplicado: los huecos no contienen un segundo fondo ni una placa rectangular.

Un reconocedor interior de pan acepta sólo punteros que empiezan en el relleno
del objeto. Arrastrar fuera conserva pan/zoom de cámara. El movimiento respeta
el lienzo y mantiene el punto de agarre, sin mover la cámara ni regenerar
geometría. Es una previsualización de sesión; soltar confirma una acción,
cancelar/Escape restaura. Texto, posición y material comparten snapshot de undo.
Ajustes `glassLabVersion=2` incluyen texto/posición y leen v1 como cambio sólo
de material. Un pegado inválido conserva estado, sesión e historial.

## Alternativas y consecuencias

- Sólo recortar el shader de tarjeta: sencillo, pero normales/bisel pertenecen
  al cuadro, sin seguir los huecos de las letras.
- SDF por distancia exacta en CPU: referencia interesante, pero exige procesar
  contornos o leer la GPU y gestionar trabajo asíncrono adicional. Se difiere.
- Distancia por segmentos en cada fragmento: trabajo proporcional al número
  de curvas por píxel/frame, inadecuado para este incremento.
- Máscara gaussiana retenida: usa filtro nativo sin readback ni cálculo pesado
  por frame; permite comprobar una aproximación propia rápidamente.

**Hipótesis:** la aproximación de profundidad es adecuada para esta revisión
perceptual. En curvas cerradas, trazos finos y huecos próximos la cobertura no
es un semiplano: no equivale a distancia exacta ni óptica física. La normal y la
profundidad son aproximadas; el contorno y sus huecos se recortan vectorialmente.
Formas arbitrarias, varias fuentes/líneas y grupos siguen pendientes.

## Evidencia y seguimiento

Pruebas de alfa/huecos, lente visible, fondo tras movimiento, reutilización de
máscara, drag vs pan, texto/posición en historial y ajustes v1/v2.
[Registro y medidas](../devlog/glass-text-and-movement-2026-10-08.md).
[Uso](../ux/glass.md). Falta validación física Android, memoria sostenida y
campaña de varios objetos antes de integración en producción.
