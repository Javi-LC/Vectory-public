# Cristal: referencia y experimento inicial

Fecha: 2026-10-08. [ADR 0016](../adr/0016-glass-material-lab.md).

## Referencias y alcance

Apple describe Liquid Glass con refracción y reflejos que responden al contenido,
además de variantes Regular/Clear. Su uso nativo se orienta a controles y
navegación. Aquí se ensaya su apariencia como efecto de un objeto del documento;
no se afirma equivalencia con el material del sistema ni se cambia la UI global.
Fuentes primarias consultadas:
[Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/),
[Materials](https://developer.apple.com/design/human-interface-guidelines/materials),
[Flutter fragment shaders](https://docs.flutter.dev/ui/design/graphics/fragment-shaders),
[BackdropFilter](https://api.flutter.dev/flutter/widgets/BackdropFilter-class.html).

**Hipótesis:** separar un fondo explícito en imágenes nítida/desenfocada y aplicar
una lente de borde permite evaluar el acabado con coste acotado. Su validez
perceptual aún requiere revisión del usuario y móvil real. **Hallazgo:** las
pruebas con shader real conservan alfa, reducen contraste al activar blur,
cambian sólo el bisel al activar refracción y reutilizan texturas en 60 pinturas
con luz/fondo desplazados.

## Medición Windows inicial

Un proceso release, Flutter 3.47.6 (`5fc346839b`), Dart 3.13.5; rama
`feature/object-color-picker`, HEAD `a141ac9781886b6438464f203b26f36dedcd72b7`,
cambios locales. Windows build 26300; el runtime identifica el SO como
`Windows 10 Pro`, etiqueta que no establece por sí sola la edición comercial.
Intel i7-12650H; adaptadores enumerados Intel UHD y RTX 4060 Laptop, sin
atribución comprobada del adaptador que ejecuta cada frame.
Ventana 1782×1153 físicos, DPR 1,25, pantalla reportada 144 Hz. Una tarjeta
360×300, radio 56, sobre lienzo vectorial 960×640 con texto, retícula y ocho
elipses. Cuatro fases, 2 s de calentamiento y 5 s de medida por fase.
Luz giratoria, traslación del fondo ±18/16 unidades, sigma animado 4–20 y zoom
0,5–1,9. La escala de textura incorpora DPR y buckets sqrt(2).

| Fase | Frames | Raster p95 / p99 ms | Pintura CPU p95 ms | Preparaciones / reutilizaciones | Frames >8,33 ms |
|---|---:|---:|---:|---:|---:|
| Luz | 721 | 1,267 / 2,527 | 0,043 | 1 / 1002 | 0 |
| Fondo | 724 | 2,091 / 3,411 | 0,061 | 1 / 1012 | 0 |
| Blur | 722 | 1,002 / 1,260 | 0,093 | 1011 / 0 | 0 |
| Zoom | 714 | 7,200 / 9,883 | 0,054 | 10 / 992 | 18 |

El indicador de ventana usa max(build,raster), no la suma. Ninguno superó
16,667 ms en esta muestra; el zoom tuvo 18/714 frames sobre 8,333 ms y máximo
15,256 ms. Los derivados finales ocuparon 4,02/4,02/3,15/8,05 MiB por fase.
RSS máximo global reportado: 165,35 MiB; recursos muestreados cada 250 ms.
El número de preparaciones/reutilizaciones incluye calentamiento.

Datos crudos locales:
`labs/vectory_effects_lab/build/shadow-evidence/glass-benchmark/run-1.json`;
el paquete `build/releases/2026-10-08-glass-first/evidence/` conserva una copia.
Procedimiento reproducible: [Lab](../../labs/vectory_effects_lab/README.md).

## Límites y siguiente paso

FrameTiming raster es trabajo del engine, no tiempo GPU por hardware ni
presentación física. Una ejecución corta de un objeto no valida escenas S2/S4,
latencia del puntero, estabilidad térmica/energía, diez minutos de edición ni
múltiples cristales. Temperatura y trazas GPU no se midieron. Android no tiene
dispositivo conectado; el APK compilado no sustituye medidas físicas.

**Hallazgo:** luz y movimiento pequeño evitan regeneración; cambiar blur fuerza
la invalidación esperada. **Hipótesis:** el zoom merece perfilar coste de área,
resolución y filtros antes de ampliar escenas. Se preserva el prototipo como
referencia de corrección; no se incorpora una reducción de calidad automática.
La siguiente iteración parte de revisión visual Regular/Clear y medidas de
varios objetos en ambos sistemas.
