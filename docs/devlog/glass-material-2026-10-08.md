# 2026-10-08 — Primer material de cristal en Effects Lab

## Problema y resultado

Tras revisar la sombra Pared, el usuario pide avanzar a glassmorphism con Apple
como referencia. Se añade una ruta Cristal en el Lab: desenfoque del fondo,
refracción limitada al bisel y reflejo direccional, con Regular/Clear y tinte.
El documento editable conserva sus vectores; el raster es un derivado local
para componer el efecto. [ADR 0016](../adr/0016-glass-material-lab.md).

Modelo, picker y renderer viven en Vectory; escena, cámara, historial de sesión
y benchmark viven en el Lab. Mantiene las sombras al volver. Preview/cancel/
undo/redo, JSON de ajustes validado y PNG usan los controles/render compartidos.
Se comprueba escritorio, 390×844 y 320×400. El panel se sitúa arriba del inspector
y la cámara encaja según ambas dimensiones; los botones respetan zoom 0,15–4.

## Evidencia local

Rama `feature/object-color-picker`, HEAD
`a141ac9781886b6438464f203b26f36dedcd72b7`, cambios locales sin commit.
Flutter 3.47.6, framework `5fc346839b`, Dart 3.13.5. Paquete conservado aparte:
`labs/vectory_effects_lab/build/releases/2026-10-08-glass-first/`.

- Windows release normal: `windows/Release/vectory_effects_lab.exe`, con DLL/data.
- APK release ARM64: `android/vectory-effects-lab-glass-arm64.apk`.
- Galería shader real: `preview/glass-regular.png`, `glass-clear.png`,
  `glass-text.png`, `glass-dark.png`; captura nativa: `glass-windows.png`.
- `evidence/` guarda pruebas, análisis, builds y JSON crudo del benchmark.
- `build-info.json`, `sources.sha256`, `artifacts.sha256` identifican procedencia.

63 pruebas del Lab pasan (50 previas y 13 nuevas). Ambos análisis sin incidencias.
Las pruebas de píxeles verifican alfa sin composición duplicada, ausencia de
negro opaco en fondo vacío, pérdida de contraste al desenfocar y desplazamiento
sólo en el bisel. Caché: revisión, blur, demanda por zoom y soporte invalidan;
reemplazo rechazado conserva imágenes anteriores. Se verifican ajustes inválidos
sin perder preview, cancelación exacta y retorno a sombras. El script de campaña
adicional supera el parser PowerShell; la medición registrada se ejecutó con
runner aislado mediante script local de evidencia.

Windows compiló la entrada normal y un proceso propio confirmó apertura,
shader/blur y navegación desde sombras; la captura usa PrintWindow. Se cerró
únicamente ese proceso. Android ARM64 compiló; `adb devices` sigue vacío.
Las builds y tests no prueban rendimiento o calidad física en móvil.

## Coste y límites

[Investigación](../research/glass-material-2026-10-08.md) conserva procedimiento,
hardware, tablas y límites de la muestra Windows release. Un objeto, cuatro
fases de 2 s de warm-up y 5 s de medida. Luz/fondo tienen una preparación; blur
invalida por cambio efectivo. En zoom, raster p95 7,200 ms, p99 9,883 ms:
18/714 frames superan 8,333 ms. Ninguna fase superó 16,667 ms en esta muestra.
Estos datos no acreditan 120 FPS ni la puerta 60 FPS del editor completo.

El presupuesto 48 MiB cuenta derivados nuevos y anteriores al reemplazar;
no cubre scratch de filtros o memoria GPU completa. RSS máximo 165,35 MiB
en la ejecución corta; faltan diez minutos, energía/temperatura y varios objetos.
La rasterización se difiere al engine: tiempos bajos de preparar comandos no
se interpretan como coste GPU de generar imágenes.

## Pendientes explícitos

Aceptación visual del usuario; Android físico y campañas Windows ampliadas;
composición multicapa/grupos y contenido frontal; modelo/codec/historial y
exportadores del documento; formas arbitrarias/culling y contraste adaptativo.
El acabado es una aproximación propia inspirada en Liquid Glass, sin identidad
exacta, comportamiento nativo Apple ni óptica física certificada. La iteración
mantiene una referencia de corrección antes de añadir optimizaciones de calidad.
