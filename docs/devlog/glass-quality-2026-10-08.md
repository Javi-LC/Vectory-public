# 2026-10-08 — Calidad del cristal y exportación PNG

## Problema y cambio

El usuario detecta dientes de sierra al ampliar la A. **Hallazgo:** los samplers
usaban nearest por defecto; exportar reutilizaba el renderer de viewport a demanda
1, sin supersampling. Ahora los tres samplers son bilineales. PNG permite
960×640/1920×1280 con render a doble resolución por eje, derivados/máscara a la
misma escala, y reducción bilineal antes de codificar. La exportación captura una
escena inmutable y tiene caché propia; cámara y recursos interactivos no cambian.
[ADR 0018](../adr/0018-glass-sampling-and-export.md), [uso](../ux/glass.md).

## Validación y entrega

76 pruebas del Lab pasan. Las seis nuevas prueban dimensiones reales a ambos
tamaños, blur/refracción máximos y texto de 24 caracteres, huecos/transparencia,
posición, cobertura antialias, caché de viewport intacta, recuperación tras fallo
y galería real A/GLASS/OBO. Los controles de tamaño se prueban a 1440×960,
390×844 y 320×400. Análisis del Lab y aplicación sin incidencias.
Windows release normal y APK ARM64 compilados con Flutter 3.47.6/Dart 3.13.5.
El proceso Windows real exporta ambos tamaños desde la UI; se archivan los PNG
y la captura. Se cierra sólo el proceso propio. `adb devices` está vacío:
no se acredita render ni comportamiento en Android físico.

Paquete local: `labs/vectory_effects_lab/build/releases/2026-10-08-glass-quality/`.
Incluye Windows completo, APK, PNG de pruebas y exportación nativa, comparación
de diagonal ampliada, logs, mediciones crudas, SHA256 y procedencia. Rama
`feature/object-color-picker`, HEAD `a141ac9781886b6438464f203b26f36dedcd72b7`,
con trabajo local sin commit. No se publica ni integra la rama de migración.

La comparación `preview/diagonal-comparison.png` muestra la misma zona de GLASS:
anterior 960, nuevo 960 y nuevo 1920, ampliados con nearest para inspeccionar
píxeles sin otro suavizado. Se aprecia menor escalonado, sobre todo a 1920.
**Hipótesis:** el acabado satisface al usuario, pendiente de su prueba.
El PNG conserva píxeles; la profundidad óptica sigue siendo aproximada y alfa
8 bits. Esta iteración no promete suavidad infinita ni identidad con Apple.

## Rendimiento y pendientes

La interpolación afecta al coste del shader. El harness release usa Inter Bold
GLASS y cinco fases: luz, fondo, blur, zoom y objeto; 2 s de warm-up + 5 s medidos
por fase, ventana 1782×1153, DPR 1.25 y pantalla 144 Hz. Equipo Intel i7-12650H,
Intel UHD + RTX 4060 Laptop enumeradas, GPU elegida sin verificar. Runtime Windows
10 Pro build 26300; host recuperado Windows 11. Tiempo raster del motor no es
GPU físico, presentación ni latencia de entrada.

Se conserva la referencia histórica del incremento anterior. La primera corrida
nueva coincidió con compilación y se excluye; la segunda es exploratoria. Para
comparar en el entorno actual se ejecutan consecutivamente el runner histórico
nearest (`baseline-current.json`) y el nuevo bilineal (`run-3.json`), sin compilar
ni abrir otra escena de pruebas durante sus fases. Datos/tablas debajo.

La exportación admite una caché temporal mayor (128 MiB) y buffers finales hasta
46.875 MiB, independientes del viewport. No se interpreta ese cálculo como RSS
ni se incluye scratch/driver. Pruebas de admisión no equivalen a memoria sostenida.
Pendientes: aceptación visual, Android físico, memoria/energía/temperatura,
latencia real de input, varias capas y cristal en documento/exportadores de
producción. El zoom exige seguimiento propio antes de cerrar 120 FPS.

### Muestras en el entorno actual

| Fase | Nearest frames | Nearest raster p95/p99 ms | Bilineal frames | Bilineal raster p95/p99 ms | Bilineal >8.333 / >16.667 ms |
|---|---:|---|---:|---|---|
| light | 378 | 9.195 / 11.918 | 726 | 1.599 / 2.990 | 0 / 0 |
| background-pan | 345 | 10.687 / 12.481 | 735 | 1.190 / 2.205 | 0 / 0 |
| blur-edit | 311 | 6.684 / 11.662 | 281 | 9.068 / 12.107 | 18 / 0 |
| zoom | 278 | 35.608 / 49.773 | 727 | 4.699 / 6.379 | 0 / 0 |
| object-drag | 331 | 11.619 / 14.763 | 726 | 1.178 / 1.550 | 0 / 0 |

RSS pico muestreado: nearest 174.18 MiB; bilineal 196.09 MiB. Máscara retenida: una generación por fase; caché de luz/fondo una preparación. Sin errores de render en las cinco fases.

**Hallazgo:** el entorno varía mucho. Nearest hoy difiere ampliamente de su registro anterior; también bilineal cambia entre run-2 y run-3. La fase blur del último run es más lenta mientras las otras mejoran. Estas muestras no aíslan una ganancia ni una regresión causal por filtrado y no cierran un presupuesto de FPS. El estado de energía, temperatura, carga externa y GPU seleccionada no se controla en esta sesión. Se conserva toda la evidencia; hacen falta campañas controladas antes de decidir una optimización de pantalla.
