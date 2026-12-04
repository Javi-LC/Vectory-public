# 2026-10-08 — Cristal en texto y movimiento del objeto

## Cambio y validación

El usuario acepta visualmente el primer cristal y solicita aplicarlo a texto y
poder mover la pieza. El Lab añade Texto editable Inter Bold; el material sigue
las letras y sus huecos. La posición se modifica por drag dentro del lienzo,
sin alterar la cámara; fuera del relleno sigue el pan del viewport.
Texto/material/posición comparten snapshots de historial: una acción por drag
o edición confirmada, cancelación exacta y redo conservado al cancelar.
Ajustes v2 incluyen texto/posición y leen v1 como sólo material.
[ADR 0017](../adr/0017-glass-text-and-movement-lab.md), [uso](../ux/glass.md).

70 pruebas del Lab pasan, con tests de movimiento por mouse en escritorio y
por touch en ancho móvil (390×844), cámara estable al mover objeto, pan fuera,
texto deshecho sin perder posición, huecos/alfa, lente visible y recaptura del
fondo en la posición ocupada. Ambos análisis sin incidencias. Windows release
normal y APK ARM64 compilados. El harness Windows release ejecuta cinco fases
en un runner aislado; el script adicional de campaña se valida sintácticamente,
y la medición concreta usa el script local archivado con sus argumentos.
Android físico sigue pendiente: `adb devices` no tiene dispositivos.

Paquete: `labs/vectory_effects_lab/build/releases/2026-10-08-glass-text-move/`.
Conserva Windows completo, APK, galería real, captura nativa, logs y JSON crudo
`evidence/run-1.json`, junto a manifiestos SHA256 y `build-info.json`.
La sesión propia de captura se cierra sin afectar procesos del usuario.
El paquete anterior `2026-10-08-glass-first` se conserva íntegro.
Rama `feature/object-color-picker`, HEAD
`a141ac9781886b6438464f203b26f36dedcd72b7`, cambios locales sin commit/publicación.

## Medición propia de letras

Flutter 3.47.6 (`5fc346839b`), Dart 3.13.5, Windows build 26300 (el runtime
etiqueta el SO `Windows 10 Pro`). Mismo equipo i7-12650H con Intel UHD y
RTX 4060 Laptop enumeradas; sin atribución comprobada del adaptador de render.
Ventana 1782×1153, DPR 1,25, pantalla reportada 144 Hz. Una palabra GLASS,
contornos Inter Bold 180 encajados/centrados, sobre lienzo 960×640 de vectores,
texto y retícula. Un proceso release, harness v2 con `--text`, cinco fases:
2 s de warm-up y 5 s de medida por fase. Mismo sigma 4 de máscara óptica,
Regular, blur animado 4–20, zoom 0,5–1,9, luz giratoria, traslación del fondo
±18/16 y objeto ±100/65 unidades. No se arrastra un puntero real en el harness.

| Fase | Frames | Raster p95 / p99 ms | Pintura CPU p95 ms | Fondo preparaciones / hits | Máscara preparaciones |
|---|---:|---:|---:|---:|---:|
| Luz | 722 | 1,049 / 1,315 | 0,038 | 1 / 1011 | 1 |
| Fondo | 725 | 1,030 / 1,154 | 0,034 | 1 / 1013 | 1 |
| Blur | 716 | 1,061 / 1,268 | 0,073 | 1005 / 0 | 1 |
| Zoom | 722 | 5,596 / 8,720 | 0,051 | 10 / 1001 | 1 |
| Mover objeto | 734 | 1,321 / 1,602 | 0,048 | 17 / 1009 | 1 |

Se reutiliza la máscara en las cinco interacciones; mover fuera del overscan
recaptura fondo, conservando la geometría. Contadores incluyen warm-up.
El indicador max(build,raster) supera 8,333 ms en 9/722 frames de zoom, máximo
11,977 ms; no supera 16,667 ms en esta muestra. No son tiempos GPU físicos ni
frames presentados; el intervalo vsync máximo de blur alcanza 20,846 ms.
No se afirma cumplimiento de 60/120 FPS del editor. No se compara como
optimización frente a la tarjeta: es otra geometría/campaña.

Máscara: 1,648 MiB. Derivados finales fondo+máscara por fase:
5,426 / 5,426 / 4,503 / 9,203 / 5,431 MiB. RSS máximo global 209,80 MiB.
El límite nominal conjunto 48 MiB no cuenta buffers transitorios del filtro,
cuadros retenidos por engine/driver ni toda memoria GPU. Los tiempos CPU de
preparar comandos no incluyen la generación raster diferida.

## Límites

La profundidad del bisel proviene de una aproximación de cobertura gaussiana,
no de un SDF exacto. Curvas y trazos finos pueden variar el perfil óptico; el
recorte/hit-test sigue siendo vectorial y los huecos permanecen vacíos.
Subconjunto tipográfico existente: Inter Bold, una línea y máximo 24 unidades
UTF-16; no se valida shaping complejo, varias fuentes/líneas o escritura CJK.
Una captura local y cinco fases cortas no miden latencia de entrada, escritura
sostenida, energía/temperatura, diez minutos de memoria o varios cristales.
Faltan Android físico y campañas ampliadas antes de integrar en producción.
