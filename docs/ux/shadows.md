# Sombras en Effects Lab

Fecha: 2026-10-08. Función utilizable en el
[Effects Lab](../../labs/vectory_effects_lab/README.md), con modelo, renderer y
panel compartidos con Vectory. El inspector y el documento de producción aún
no activan sombras. Contratos técnicos: [Suelo](../adr/0012-studio-projected-shadows.md)
y [Pared](../adr/0015-wall-reference-penumbra.md).

## Uso

El Lab abre «Pared · referencia»: tarjeta blanca de 302×302, esquinas de 64
y Fondo blanco, para comparar laterales suaves y caída inferior con la captura
del usuario. Pared conserva la escena con tarjeta, texto, círculo y estrella. Suelo
conserva la proyección inferior anterior; las otras escenas mantienen sombras
tradicionales. Seleccionar
un objeto muestra su lista de efectos; cada entrada puede editarse, ocultarse
o eliminarse. Añadir crea una sombra tradicional y abre su panel. Se permiten
hasta 16 sombras por objeto; pueden combinarse los tres tipos.

La fila Tipo ofrece Tradicional, Suelo y Pared. Cambiarla conserva las propiedades
del otro modo para poder volver a él. Sólo se muestran los controles que
afectan al tipo activo; no se exponen capas, sigma, perspectiva ni parámetros
del renderer en el flujo común.

Suelo representa una silueta apoyada sobre un plano inferior: su contacto es
más definido y la proyección se suaviza conforme se aleja. La luz mantiene su
dirección en el lienzo cuando gira el objeto. En Tradicional, sombra y offsets
giran junto al objeto como en el comportamiento anterior.

Pared conserva la orientación del objeto y proyecta detrás con una separación
ficticia. La luz frontal algo elevada produce una franja suave visible debajo,
más intensa en el centro y más tenue hacia los extremos. Separación cambia
desplazamiento, ampliación y dispersión; Suavidad ajusta el borde sin modificar
esa separación. Es una aproximación visual de iluminación de estudio, sin
necesidad de configurar una escena 3D. Su dirección también permanece en el
lienzo al girar la fuente.

## Controles

| Control | Resultado y límites |
|---|---|
| Color | Selector completo de sólido/gradientes, alfa, HEX/RGB/HSL y biblioteca de sesión. Alfa controla intensidad sin añadir otro slider. |
| Alcance, Suelo | Longitud vertical de la proyección, de 1 a 400 unidades de documento. |
| Dirección, Suelo/Pared | De −75° a 75° respecto a la vertical hacia abajo; positivo desplaza la sombra a la derecha. |
| Altura, Suelo | Separación del contacto y suavidad asociada, de 0 a 64 unidades. |
| Suavidad, Suelo | De 0 a 128; conserva contacto relativamente definido y suaviza más la zona lejana. Cero mantiene un mínimo de suavidad de borde. |
| Separación, Pared | Distancia visual a la pared, de 0 a 64 unidades. Cero elimina el halo exterior bajo una fuente opaca. |
| Suavidad, Pared | De 0 a 128; ajusta la dispersión de la penumbra amplia y su núcleo tenue. Cero permite un borde duro. |
| Posición X/Y, Tradicional | Offsets locales de −200 a 200 unidades. |
| Desenfoque, Tradicional | Radio de 0 a 128; cero permite una sombra dura. |
| Expansión, Tradicional | De −64 a 128; reduce o amplía su silueta. |
| Contorno, texto | Letras sigue glifos y huecos; Cuadro usa su caja. |
| Visible | Activa/oculta sólo esta entrada, conservando sus valores. |

Los campos muestran la unidad `px` por la convención actual de los controles,
pero los valores pertenecen al documento: el zoom no cambia su intención.
Altura y Separación son ajustes visuales, sin calibración física. X/Y y
Expansión se conservan al alternar tipos y sólo afectan a Tradicional.

El preset Suelo restaura proyección frontal, alcance 96, altura 2, suavidad
32 y negro con alfa `0x90`. Pared restaura separación 12, dirección 0°,
suavidad 24 y negro con alfa `0x48` (28,24 %). Ambos eliminan el gradiente de sombra.
Tradicional
conserva Suave, Dura y Elevada. Los controles usan las
[filas, sliders y campos compartidos](editor-controls.md), con entrada numérica
y acceso por teclado además del arrastre.

## Sesión y comparación

Los cambios se previsualizan automáticamente en el lienzo. Cerrar el panel o
continuar a otra edición confirma una sola acción de sesión; Cancelar restaura
el estado anterior completo, incluida la ausencia de una sombra recién creada.
Escape cancela la herramienta fuera de una entrada pendiente; dentro del campo
descarta primero esa entrada. La subedición Color puede cancelarse sin perder
el resto de la sombra. Abrir/cerrar sin cambios no crea una acción.

Deshacer/Rehacer restaura tipo, valores, color y lista. El historial pertenece
al Lab y no abre ni modifica proyectos reales. Mostrar el panel conserva la
cámara; pan/zoom y Encajar siguen disponibles. El panel desplaza su contenido
cuando la ventana o el teclado reducen el espacio.

Sin efectos permite comparar el resultado. Fondo blanco, claro, oscuro y transparente
ayudan a revisar contacto y alfa; el checkerboard es una ayuda del viewport,
no contenido exportado. La animación opcional comienza desactivada. Las métricas
del Lab son diagnósticos del entorno observado, sin promesa automática de FPS.

Copiar/Pegar guarda ajustes `effectsLabVersion=3`; v1 sigue leyéndose como
Tradicional y v2 conserva Tradicional/Suelo. Los ajustes se validan antes de reemplazar la sesión. No hay
autosave ni formato de proyecto para estas sombras: copiar permite conservar
el experimento fuera del proceso.

Exportar PNG utiliza el mismo renderer, sin paneles ni overlays. Fondo
transparente conserva alfa. La mesa de 960×640 recorta todo contenido exterior,
también proyecciones largas o inclinadas. La exportación del Lab no incorpora
sombras en el PNG/SVG del editor de producción.

La pantalla reutiliza derivados del efecto preparados para su escala y la
densidad del dispositivo. Al acercar se regenera una resolución suficiente;
si excede el presupuesto de caché, se vuelve a dibujar el efecto desde sus
comandos vectoriales. La apariencia conserva la intención del ajuste y puede
tener pequeñas diferencias de muestreo de pantalla. Exportar PNG siempre
evalúa esos comandos a la resolución final. El objeto y el texto permanecen
editables; estos detalles de caché no añaden controles al panel.
[Política técnica](../adr/0013-studio-shadow-screen-cache.md).

## Alcance y revisión visual

Suelo y Pared respetan la silueta fuente y su transparencia, incluida la variación de
alfa de un gradiente. Las sombras tradicionales conservan su tratamiento
anterior de alfa global. Los bordes no amplían la silueta que proyecta el efecto.
El efecto conserva el texto y sus contornos como fuente, sin convertir el nodo
en una imagen; no se añaden imágenes, fuentes nuevas ni shaping complejo.

La calidad se revisa en tarjeta redondeada, círculo, estrella, texto con huecos,
giro y rellenos transparentes, a varios zooms y sobre los tres fondos. Se espera
contacto concentrado y cola progresivamente suave en Suelo; en Pared, orientación
conservada, penumbra inferior central y transición tenue hacia los lados.
Ambos deben evitar cortes, bandas y siluetas duplicadas. Comparar los tres tipos y con el PNG
del mismo estado. La [investigación](../research/studio-projected-shadows-2026-10-08.md)
define los criterios técnicos y de coste; el [devlog](../devlog/README.md)
conserva capturas y resultados, distinguiendo pruebas de hardware pendientes.

No hay un selector de calidad adicional: el efecto usa la calidad completa y
la pantalla prepara sus derivados a resolución suficiente. Se revisará su
necesidad después de confirmar el acabado visual; las medidas previas de Suelo
no validan el coste ni la percepción de Pared.

La revisión inicial de Pared llevó a ampliar la dispersión y reducir el núcleo
a petición del usuario. El preset conserva Separación 12 y Suavidad 24; ese
ajuste produce ahora una transición más extendida. Las capturas de cada
iteración se conservan por separado para comparar el cambio.

La referencia posterior concreta ese acabado: la cola se prolonga debajo sin
aumentar en la misma proporción el halo superior. Las contribuciones suaves
se desplazan más y el preset reduce la intensidad. Suavidad cero conserva una
sola silueta dura. La comparación visual con el usuario sigue pendiente; las
pruebas de distribución no acreditan identidad píxel a píxel con la captura.
