# Revisión de estado y ruta a una versión útil

Fecha: 2026-11-10. Alcance: inspección local, análisis estático y pruebas del editor;
planificación documental. No se cambia código de aplicación, ni se integra/publica.

## Hallazgos reproducibles

- Rama consultada: `feature/object-color-picker`. El checkout conserva numerosos
  cambios previos y archivos sin seguimiento; algunos diffs desaparecen al ignorar
  finales de línea, pero hay cambios semánticos importantes. No es una base limpia.
- Se inspeccionó el worktree desde WSL con la ruta Git de Windows resuelta.
- Core, comandos, codec, persistencia, UI y adaptadores están separados en
  `apps/vectory/lib/src/`; hay suite de modelo, historial, guardado, exportación y UI.
- Home y pestañas reales, cámara independiente, primitivas, grupos/capas,
  transformación/snapping, rellenos/biblioteca y bordes están presentes en código.
  Su presencia no sustituye validación manual del flujo de producto.
- `TextNode` persiste contenido, color/relleno, caja, giro y tamaño de fuente;
  no ofrece aún el contrato de familia/peso, párrafo e interletrado de producto.
- El controlador conserva una única selección (`_selectedNodeId`); multiselección
  sigue pendiente. No se encontró un tipo de nodo imagen en el modelo actual.
- El temporizador de Home persiste el catálogo; no demuestra autosave del contenido.
  El guardado atómico recuperable no implica recuperar ediciones aún no guardadas.
- El codec y modelo ya usan v8 y `GlassMaterial`. Hay controlador, renderer de
  documento y PNG con cristal; el inspector no presenta una entrada conectada
  para cristal y muestra Sombras como no disponible. Los paneles/módulos de efectos
  existentes no prueban su integración en el flujo real.
- Búsqueda de `glass` en tests del editor: sólo configuración global de shader;
  no se encontraron pruebas específicas de comportamiento documental de cristal.
- El encoder PNG admite escala, pero `DocumentExportService.export` sólo recibe
  documento y formato. Falta completar la experiencia de tamaño/destino/compartir.

## Comprobaciones ejecutadas

Desde `apps/vectory`, usando Flutter Windows disponible en
`flutter.bat`, invocado por `cmd.exe /d /c`:

| Comando | Resultado observado |
|---|---|
| `flutter analyze --no-pub` | Código 1; una incidencia informativa `curly_braces_in_flow_control_structures`, `document_glass_renderer.dart:250` |
| `flutter test --no-pub --reporter compact` | Código 1; 286 aprobadas, 1 fallida |
| `flutter test --no-pub test/core/document_codec_test.dart --reporter expanded` | Código 1; 6 aprobadas, 1 fallida; reproduce el fallo del codec |

El test `rejects unsupported format versions` asigna literalmente versión 8 y
espera `FormatException`, aunque la versión actual admitida ya es 8. Es una
expectativa desactualizada respecto al incremento del formato; no prueba por sí
sola un fallo del decodificador. La próxima implementación debe probar una versión
superior a la soportada y añadir cobertura v8 real, sin limitarse a poner verde
la suite. La incidencia de análisis es de estilo, no un error de compilación Dart.

No se ejecutaron builds release, instalación, prueba visual, campaña Android
física ni medición de FPS/memoria. No se validó la versión del SDK instalada;
la versión de reproducción histórica sigue documentada en migración. Las cifras
históricas del Lab y benchmarks no se presentan como métricas actuales del editor.

## Propuesta de prioridad

[Roadmap actualizado](../roadmap/README.md): F0 base verificable → F1 proyecto
seguro/portable → F2 imágenes → F3 texto/composición → F4 acabado/entrega →
F5 validación de versión útil → F6 beta distribuible. Cada fase declara
presupuestos, dependencias y criterios de salida; sin estimaciones de calendario
hasta reproducir la base y dimensionar recursos/persistencia.

Se conserva íntegro el [roadmap anterior](../roadmap/history-through-2026-10-08.md)
como historia. Esta revisión propone prioridades; no acepta una nueva arquitectura
ni modifica ADR históricos. La activación de cristal, contenedor con recursos y
cambios tipográficos/formato requieren sus decisiones y validaciones propias.
