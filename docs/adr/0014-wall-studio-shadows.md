# ADR 0014 — Sombra de estudio sobre pared en Effects Lab

Fecha: 2026-10-08  
Estado: Aceptado para Effects Lab. Amplía los tipos de sombra y reutiliza la
política del [ADR 0013](0013-studio-shadow-screen-cache.md). No activa sombras
en documentos, inspector ni exportadores de producción.

## Contexto

La revisión visual del usuario distingue dos resultados: la proyección sobre
suelo del [ADR 0012](0012-studio-projected-shadows.md) sirve como otra opción,
pero busca principalmente un objeto separado de una pared, iluminado desde
delante y algo arriba. La sombra visible debe quedar sutilmente debajo, con
mayor intensidad central y extremos progresivos. Se prioriza una apariencia
convincente; esa descripción no exige simular literalmente una escena física.
La primera vista de Pared resultó demasiado concentrada; el usuario pidió
«más dispersión». Se amplía la penumbra y se reduce el peso del núcleo antes
de cerrar esta decisión, manteniendo la geometría y los controles.

Los presupuestos afectados siguen siendo raster/GPU, superficies temporales,
memoria de cachés y latencia al editar. El trabajo anterior de retención y
culling puede reutilizarse sin fijar la apariencia del nuevo efecto.

## Decisión

Se conserva `ShadowKind.studio`, presentado ahora como **Suelo**, y se añade
`ShadowKind.wall`, presentado como **Pared**. Tradicional conserva sus reglas.
`ShadowWallProjection` es Dart puro: separación de 0 a 64 unidades y dirección
de −75° a 75°. La luz mantiene su dirección en el lienzo al girar el objeto.

El módulo compartido `wall_shadow.dart` proyecta la silueta rotada sobre un
plano paralelo detrás de ella. Conserva orientación, huecos y alfa del relleno
fuente, incluidos gradientes. Para separación `g`, bounds de fuente de ancho
`w`, alto `h`, centro `c` y dirección `a`, se usa:

```text
D = max(256, 3 * max(w, h))
m = D / (D - g)
delta = 0,85 * g * m * (sin(a), cos(a))
Q = c + m * (P - c) + delta
```

La ampliación y el desplazamiento proceden de la proyección afín entre planos
paralelos bajo una luz frontal. La distancia y la inclinación se eligen desde
los bounds para mantener un resultado útil al editar; no son magnitudes
físicas calibradas ni parámetros de una escena global.

La cobertura proyectada se multiplica antes del filtrado por un perfil
elíptico continuo `E(r)=(1+r²)^−1,5`. Su centro está un 15 % de la altura por
encima del centro proyectado; semiejes `max(8, 0,43*w)` y
`max(8, max(0,95*h, 0,25*w))`. Se aproxima con 33 paradas. Esta elección
perceptual concentra la oscuridad central sin añadir una mancha al fondo.
La relación inversa con distancia se inspira en [PBRT: Point Lights](https://pbr-book.org/4ed/Light_Sources/Point_Lights);
aplicarla al alfa de una sombra y elegir una huella elíptica son aproximaciones
de Vectory, no una evaluación del transporte de luz.

Tres convoluciones gaussianas mezclan un núcleo tenue y una penumbra amplia.
Con suavidad `s=blur/24`, sus sigmas son `g*s*[0,32; 0,90; 1,80]` y sus pesos
`[26; 140; 89]/255`. Los pesos suman uno: no son tres sombras que acumulen
opacidad. Se usa [ImageFilter.blur](https://api.flutter.dev/flutter/dart-ui/ImageFilter/ImageFilter.blur.html)
con exterior transparente, suma aislada `plus` y tinte final único `srcIn`.
[Contrato de composición Flutter](https://api.flutter.dev/flutter/dart-ui/BlendMode.html).
El emisor finito de [PBRT: Area Lights](https://pbr-book.org/4ed/Light_Sources/Area_Lights)
motiva la suavidad, pero esta mezcla no integra muestras físicas del emisor.

Cada capa tiene clip explícito y bounds de cuatro sigmas más dos unidades.
El efecto conserva comandos `Picture`; utiliza los derivados de pantalla,
límites de admisión, propietarios visibles y fallback a comandos del ADR 0013.
Durante la sesión activa usa directamente los filtros nativos. PNG evalúa
los comandos a resolución final, conservando objetos y texto editables.

El panel muestra Separación, Dirección y Suavidad, además de Color y alfa.
No añade controles de sigma, emisor ni un selector técnico de calidad.
La calidad de pantalla sigue la escala/DPR y la exportación usa la referencia
completa. La necesidad de otro control de calidad queda sujeta a revisión
visual y medición del nuevo tipo.

Copiar ajustes usa `effectsLabVersion=3`, con campo `wall`. El lector valida
v3 atómicamente y sigue aceptando v1/v2; v2 no acepta el nuevo tipo. No cambia
el formato de proyectos de producción.

## Alternativas y consecuencias

Una sombra tradicional desenfocada conserva demasiada uniformidad lateral.
Reutilizar la homografía de Suelo alteraría la orientación que se quiere
preservar en Pared. Muestrear muchas luces de área añadiría composición y
coste; SDF, ray tracing o un motor nuevo exigirían infraestructura sin necesidad
demostrada. La ruta seleccionada añade un módulo acotado sin dependencias.

Pared representa un recorte plano, no volumen, material, rebotes ni oclusión
entre objetos. La distribución de intensidad es una aproximación estética;
debe revisarse con el usuario. Separación cero no produce halo externo sobre
un objeto opaco; suavidad cero permite un borde duro. Los bordes apilados no
amplían la máscara. Permanecen los límites de formas y texto del Lab.

## Evidencia y seguimiento

Las pruebas de Pared verifican orientación y mayor intensidad inferior
central, separación cero y crecimiento de colas suaves, huecos/concavidades,
gradiente con alfa rotado, opacidad fuente aplicada una sola vez, pintura
retenida frente a referencia y exportación PNG. La galería se genera con el
renderer real en carpetas nuevas por ejecución: `wall-circle.png`,
`wall-scene.png` y `wall-comparison.png` dentro de
`build/shadow-evidence/wall-visual-<timestamp>/` del Lab.
Resultados completos: [devlog de Pared](../devlog/wall-shadows-2026-10-08.md).

Las campañas Windows anteriores midieron Suelo; no acreditan rendimiento de
Pared. Quedan revisión perceptual, perfilado propio y estabilidad de memoria/
zoom. Android físico no está disponible, confirmado por el usuario; compilar
APK no valida apariencia, gestos ni 60/120 FPS en móvil. Los pendientes previos
de memoria y zoom se conservan en el [traspaso de Suelo](../devlog/studio-shadows-continuation-2026-10-08.md).
