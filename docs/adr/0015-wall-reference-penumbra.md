# ADR 0015 — Penumbra de Pared ajustada a una referencia visual

Fecha: 2026-10-08  
Estado: Aceptado para Effects Lab. Sustituye la distribución visual del
[ADR 0014](0014-wall-studio-shadows.md); conserva sus tipos, modelo, controles,
compatibilidad y límites de integración. La aceptación perceptual de la
referencia sigue pendiente.

## Contexto y alternativas

El usuario aporta una tarjeta blanca sobre blanco: sombra apenas visible en
los lados, casi ausente arriba y prolongada debajo. La comparación con una
tarjeta de igual tamaño revela que el ajuste anterior termina demasiado cerca
de la base: oscuridad 44/255 junto al borde y 2/255 a 40 unidades de él.

Aumentar sólo el blur de una proyección común amplía también el halo superior.
Aumentar sólo Separación desplaza demasiado el núcleo. Se conserva la mezcla
de tres convoluciones, desplazando más las contribuciones suaves y llevando
la intensidad de la máscara hacia la parte inferior. No requiere más capas,
dependencias ni campos persistentes. Es una aproximación estética, no una
simulación calibrada de transporte de luz.

## Decisión

La magnificación `m=D/(D-g)` y distancia `D=max(256,3*max(w,h))` se conservan.
Para dirección `v=(sin(a),cos(a))`, suavidad `s=blur/24` y `t=min(1,s)`:

```text
proyección base: Q = c + m*(P-c) + 0,70*g*m*v
offsets adicionales de las contribuciones: g*m*t*[0; 1,50; 2,80]*v
sigmas: g*s*[0,50; 1,70; 3,50]
pesos: [26; 140; 89]/255
```

Con suavidad cero coinciden las tres proyecciones: se mantiene una sola
silueta dura, incluidos huecos y concavidades. Separación cero conserva
ausencia de halo externo bajo una fuente opaca. La dirección se expresa en
el lienzo; girar la fuente sigue transformando también el alfa de su relleno.

El perfil previo al blur sigue siendo `E(r)=(1+r²)^−1,5`, con 33 paradas.
Su centro está ahora un 20 % de la altura por debajo del centro de la máscara
base. Sus semiejes son `max(8,0,55*w)` y
`max(8,max(0,75*h,0,25*w))`. Cada contribución traslada máscara e iluminación
juntas, dentro de un clip de cuatro sigmas más dos unidades. Los bounds finales
son la unión de los tres bounds trasladados, para conservar la cola en caché
y culling. Se conservan suma aislada, pesos normalizados y tinte final único.

Pared mantiene Separación 12, Dirección 0° y Suavidad 24; preset y escena
inicial usan negro `#48000000` (alfa 28,24 %). Cambiar sólo Tipo continúa
conservando los valores del usuario. El Lab abre «Pared · referencia»: tarjeta
blanca de 302×302 con radios 64, centrada en la mesa de 960×640, sobre el nuevo
Fondo blanco. La escena Pared con varios objetos permanece disponible.

## Presupuestos y consecuencias

No aumenta el número de filtros ni las operaciones por frame estable: sigue
reutilizando comandos y derivados del ADR 0013. La penumbra mayor aumenta el
área de filtros y caché. Para la tarjeta de referencia, el mayor bound pasa
aproximadamente de 483×483 a 646×646 unidades, un 79 % más de área. Es una
estimación geométrica, no una medida de memoria GPU o FPS. Se mantienen los
límites de admisión y fallback; los casos de blur/separación máximos necesitan
perfilado propio. No se atribuyen a Pared las campañas de Suelo.

## Evidencia y aceptación

La captura 1024×768 procede del renderer real, con tarjeta centrada como la
referencia del usuario. Las pruebas miden simetría lateral, halo superior tenue,
intensidad inferior y cola a 40/80/120 unidades; verifican además direcciones
opuestas, huecos a suavidad cero, alfa, retención, caché y PNG. Estos criterios
evitan regresar a una sombra corta o una corona uniforme.

La imagen del chat se inspecciona visualmente; no se dispone de sus bytes como
fixture local para calcular un error píxel a píxel. La evidencia no demuestra
identidad exacta. El [devlog](../devlog/wall-shadows-2026-10-08.md) identifica
capturas, pruebas y builds. Android físico y medidas de frame/memoria siguen
pendientes. No cambia el formato del documento de producción.
