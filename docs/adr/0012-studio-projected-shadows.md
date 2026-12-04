# ADR 0012 — Sombras proyectadas de estudio en Effects Lab

Fecha: 2026-10-08  
Estado: Aceptado para Effects Lab y sus módulos compartidos. No activa sombras
en el documento, inspector ni exportadores de producción.

## Contexto

La sombra exterior tradicional del [ADR 0011](0011-effects-lab.md) desplaza una
silueta y aplica un desenfoque uniforme. El usuario solicita una sombra de
estudio con contacto concentrado, laterales progresivos y penumbra suave, sin
ray tracing, escena 3D ni sustitución del renderizador Flutter vigente.

El Lab ya consume geometría, modelo y controles compartidos con Vectory. La
integración debe conservar texto editable, curvas, huecos, transparencia,
cancelación e historial de sesión. Los presupuestos afectados son raster/GPU,
memoria de superficies temporales, preparación CPU y latencia de interacción.
La [investigación](../research/studio-projected-shadows-2026-10-08.md) compara
las alternativas y sus límites.

## Decisión

Se añade `ShadowKind.studio` junto a `traditional` en el modelo Dart puro
`OuterShadow`, con `ShadowProjection`: alcance, dirección y altura. El tipo
predeterminado sigue siendo tradicional. No se añade ninguna dependencia ni
tipo Flutter al dominio.

El renderer compartido interpreta la silueta como un recorte erguido sobre un
plano receptor. Su base es el borde inferior de los bounds del contorno ya
rotado. La dirección de Estudio se expresa en el lienzo; la rotación cambia
la silueta y su apoyo, pero no gira la luz. Tradicional conserva sus offsets y
rotación locales anteriores. Este es un efecto individual, sin oclusión entre
objetos ni luz global.

Una homografía de perspectiva fija `p=0,18` transforma directamente el `Path`.
Para altura de contorno `h`, base `b`, centro horizontal `c`, alcance `L`,
altura `e`, ángulo `a` y `t=(b-y)/h`, la intención es:

```text
d = (1-p) * t / (1-p*t)
x' = c + (x-c) / (1-p*t) + L*tan(a)*d
y' = b + e + L*d
```

La base converge en el contacto y el extremo lejano se amplía moderadamente.
La matriz conserva los contornos de origen, incluidos los huecos de letras;
no ejecuta offsets Clipper ni convierte el objeto fuente en una imagen.

La máscara se divide en tres contribuciones cercanas, medias y lejanas:

1. Pesos con transición coseno suave y suma uno antes del desenfoque, salvo
   cuantización del alfa, muestreados en 33 paradas sobre la profundidad proyectada.
2. Atenuación continua `1/(1+1,8*d)^1,35`, aplicada a la máscara antes del blur.
   Es una aproximación perceptual inspirada en luz finita, no irradiancia
   calibrada ni una afirmación de exactitud física.
3. Atenuación lateral centrada en la base de la proyección. Se aproxima con
   `1/(1+(r/H)^2)^1,5`, donde `H=max(ancho*0,75, alcance*1,4)` y `r` es distancia
   al centro de luz. La forma procede de la irradiancia relativa de una luz
   puntual sobre un plano; aquí modula perceptualmente la máscara de oclusión
   de un emisor de estudio finito, sin resolver iluminación ni visibilidad 3D.
   Se multiplica antes del filtrado, sin añadir otra capa ni pintar una mancha
   radial sobre el documento.
4. `ImageFilter.blur` anisótropo, con sigma creciente según profundidad,
   suavidad y altura. Se usa `TileMode.decal` para conservar bordes transparentes.
5. Acumulación `BlendMode.plus` dentro de una capa local. El tinte sólido o
   gradiente de sombra se aplica una sola vez con `srcIn`, para que el número
   de contribuciones no determine su opacidad.

Cada banda dibuja el alfa del relleno fuente, incluido el gradiente, bajo la
transformación compuesta de rotación y proyección. El color fuente se neutraliza
con blanco `srcIn`; el alfa general del objeto modula la opacidad final de la
sombra una sola vez. `ImageFilter` difumina el alfa espacial ya pintado, a
diferencia de una máscara de cobertura con tinte independiente.

La composición tiene tres capas de banda y una de acumulación, acotadas al
contorno proyectado y un margen de cuatro sigmas más dos unidades. El renderer
retiene comandos vectoriales en `ui.Picture`, nunca una textura de resolución
fija creada por el Lab. Conserva hasta 128 dibujos y 128 siluetas; expulsa el
dibujo menos recientemente usado y libera su `Picture`, también al cerrar.
La referencia sin retención permanece disponible para comprobar corrección.

Los controles comparten el panel existente. Estudio muestra Alcance, Dirección,
Altura y Suavidad; Tradicional conserva X/Y, Desenfoque y Expansión. Color,
gradientes, visibilidad y Letras/Cuadro siguen comunes. El detalle de interacción
y límites numéricos vive en [Sombras](../ux/shadows.md).

Copiar/Pegar usa `effectsLabVersion=2`, con tipo y parámetros de proyección.
El lector mantiene v1 como sombras tradicionales; valida v2 antes de mutar y
rechaza tipos, números, versiones y campos no admitidos. Esto no cambia JSON v7
ni constituye un formato público de proyecto.

## Consecuencias y límites

La función es utilizable en el Lab y en su exportación PNG mediante el mismo
renderer. El objeto y la intención del efecto permanecen vectoriales y no
destructivos; el backend puede usar superficies raster temporales para blur.
Zoom y PNG vuelven a evaluar los comandos a su escala, sin ampliar una captura
raster retenida por la aplicación.

El resultado aproxima una sombra de recorte sobre suelo. No deduce volumen,
material, iluminación ni contacto de una escena real. No calcula luz global,
sombras entre objetos, transmisión coloreada o rebotes. Los bordes apilados no
amplían la silueta. El Lab expone las primitivas y texto actualmente soportados;
no introduce imágenes, grupos con máscara ni herramientas nuevas de paths.

Suavidad cero mantiene un mínimo de suavidad de borde en Estudio. X/Y y Expansión
no se aplican a ese tipo, aunque se conservan al alternar a Tradicional. El
recorte de la mesa sigue siendo intencional, incluso con alcances laterales
grandes. La transparencia espacial fuente se resuelve en Estudio; Tradicional
conserva su comportamiento anterior.

Retener `Picture` reduce preparación y asignaciones, pero no elimina el coste
raster/GPU de blur ni las capas temporales. Sus bytes aproximados no miden
texturas GPU. Más de 128 efectos visibles diferentes pueden provocar expulsión
continua. Antes de una integración de producción se necesitan presupuesto por
área, culling, invalidación y límites de escena medidos.

## Alternativas consideradas

Se descartan por ahora SDF/JFA, raymarch y un motor nuevo por su preparación,
cachés y complejidad para geometrías arbitrarias. Muestrear luces de área con
pocas siluetas produce repeticiones visibles; aumentar muestras multiplica
pintura/composición. `Canvas.drawShadow` ofrece una sombra de elevación Material
con controles insuficientes. Shaders de imagen permitirían blur variable, pero
`ImageFilter.shader` exige Impeller y una textura propia añade invalidación,
resolución y subida GPU. Véanse fuentes y comparación en la investigación.

## Evidencia y seguimiento

La aceptación funcional requiere compatibilidad v1/v2, preview cancelable y
undo/redo; pruebas de píxeles con formas, huecos, giro y alfa fuente; equivalencia
de pintura retenida/referencia, y exportación PNG sin overlays. La aceptación
visual requiere contacto concentrado, penumbra creciente sin bandas y diferencia
clara frente a Tradicional, inspeccionadas sobre fondos claro, oscuro y alfa.

Los resultados, capturas, entorno y compilaciones se registran en el
[devlog](../devlog/README.md). Los objetivos de
[60/120 FPS](../performance/performance-budget.md) conservan sus puertas propias:
analizar, probar o compilar no acredita cadencia. Deben medirse Windows y Android
profile/release con superficies y escenas comparables; Android físico permanece
pendiente mientras no haya un dispositivo conectado. La decisión no promete FPS
ni declara cerrada la integración de sombras en producción.

## Revisión posterior de retención

El [ADR 0013](0013-studio-shadow-screen-cache.md), de 2026-10-08, revisa la
política de retención descrita aquí: el viewport incorpora derivados raster
acotados a su resolución, compartidos por geometría y con fallback a comandos.
La proyección, el modelo y la composición de este ADR permanecen vigentes;
la exportación conserva la ruta de comandos. Este texto mantiene la decisión
inicial para reconstruir la investigación y las mediciones antes/después.
