# Sombra de estudio sobre pared

Fecha: 2026-10-08. Estado: implementada en Effects Lab; revisión visual y
validación de rendimiento propias pendientes. No activa efectos de producción.

## Cambio de dirección

El usuario revisa la sombra sobre suelo y la conserva como otra opción. Busca
principalmente una sombra detrás de un objeto separado de una pared, sutil
debajo y más intensa en el centro. Aclara que prima el acabado realista frente
a interpretar literalmente sus indicaciones como simulación física.

La primera vista de Pared no tenía suficiente dispersión para el usuario.
Solicita ampliarla; se suaviza el núcleo y se extiende la penumbra sin cambiar
la proyección ni añadir más controles. El acabado revisado sigue pendiente
de su aceptación.

## Implementación

- Tipo Pared con Separación, Dirección, Suavidad y color/alfa comunes. Suelo
  conserva el tipo y proyección anteriores; Tradicional conserva compatibilidad.
- Proyección afín paralela sin invertir la orientación. Cobertura con alfa
  fuente atenuada antes de una mezcla normalizada de tres filtros nativos,
  formando núcleo tenue y penumbra amplia. Tras la revisión se usan sigmas
  `separación*(suavidad/24)*[0,32; 0,90; 1,80]` y pesos `[26; 140; 89]/255`.
  Sin dependencias ni motor nuevo.
- Comandos y derivados de pantalla, culling, sesión activa sin imágenes
  desechables, exportación PNG desde comandos y objetos editables.
- Escena inicial Pared: tarjeta, texto, círculo y estrella. Ajustes Lab v3
  validados antes de mutar, con lectura v1/v2 y sesión reversible.
- [ADR 0014](../adr/0014-wall-studio-shadows.md), [uso](../ux/shadows.md) y
  [Lab](../../labs/vectory_effects_lab/README.md). Sin selector técnico extra de calidad.

## Evidencia actual

Windows 11, Flutter 3.47.6 / Dart 3.13.5. Rama `feature/object-color-picker`,
base `a141ac9781886b6438464f203b26f36dedcd72b7`; cambios locales sin commit.
48 pruebas completas del Lab pasadas con la dispersión revisada. Incluyen
límites/copia del modelo, sesiones/undo/cancelación, importación v3 y lectura
v1/v2, controles en 1440×960, 390×844 y 320×400; renderizado de orientación y
centro inferior, separación cero/colas, huecos/concavidad, alfa de gradiente
rotado, opacidad fuente aplicada una sola vez, retención/derivado y PNG.
Las diferencias del derivado se comparan sobre píxeles con contenido, sin
diluir el error entre todo el fondo vacío. Log local: `wall-lab-tests.txt`.
Análisis final sin incidencias en Lab, 5,5 s (`wall-lab-analyze.txt`), y
aplicación, 26,2 s (`wall-app-analyze.txt`). Los logs viven en
`build/shadow-evidence/` del Lab. Esto no sustituye nuevas pruebas completas de
la aplicación: las 287 de regresión anteriores pertenecen al estado previo.

Capturas generadas por el renderer real, dentro de
`labs/vectory_effects_lab/build/shadow-evidence/wall-visual-1791477252528/`:

- `wall-circle.png`: detalle del círculo para revisar la dispersión.
- `wall-scene.png`: escena inicial, 960×640.
- `wall-comparison.png`: rectángulo, texto, círculo y estrella en los tres
  tipos, 1440×1280.

Estas capturas pertenecen al ajuste de mayor dispersión y no se sobrescriben
al generar otra iteración. Con la dispersión revisada se compilan correctamente
la entrada normal del Lab para Windows x64 release (25,6 s) y el APK Android
ARM64 release (39,3 s, 18,1 MB). Logs: `wall-windows-build.txt` y
`wall-android-build.txt` en el mismo directorio de evidencia.

Paquete nuevo, sin sobrescribir artefactos previos, en
`labs/vectory_effects_lab/build/releases/2026-10-08-wall-diffuse/`:

- `windows/Release/`: 93 archivos, con `vectory_effects_lab.exe`, DLLs y datos.
  Es la aplicación normal; el paquete completo debe permanecer junto al EXE.
- `android/vectory-effects-lab-wall-arm64.apk`.
- Manifiesto SHA256 de artefactos y fuentes para identificar esta revisión.

Estas imágenes y pruebas no acreditan aceptación estética ni 60/120 FPS.

## Pendiente

Confirmar el acabado con el usuario antes de optimizar o añadir controles.
Medir Pared en profile/release, incluyendo edición, zoom y presión de memoria;
las campañas de 2–3 ms anteriores midieron Suelo y no se extrapolan a Pared.
El [traspaso anterior](studio-shadows-continuation-2026-10-08.md) conserva los
informes de Suelo y sus pendientes de memoria/zoom. Android físico no está
disponible, confirmado por el usuario; un APK compilado no sustituye esa prueba.
La integración con documentos, historial y exportadores reales permanece
fuera de este incremento del Lab.

## Referencia blanca — revisión posterior del 2026-10-08

El usuario aporta una captura 1024×768 con tarjeta blanca y sombra lateral
tenue que se prolonga debajo. La reproducción del ajuste anterior sobre la
misma geometría muestra una cola demasiado corta y más halo arriba. Se revisa
la distribución en el [ADR 0015](../adr/0015-wall-reference-penumbra.md),
conservando el modelo y la política de caché. La escena inicial pasa a
«Pared · referencia», con tarjeta de 302×302, radios 64 y Fondo blanco.
La escena Pared de varios objetos permanece accesible.

La penumbra más suave se desplaza más; el perfil de intensidad se lleva hacia
la base y el preset reduce el negro a alfa `0x48` (28,24 %), manteniendo
Separación 12, Dirección 0° y Suavidad 24. A suavidad cero coinciden las tres
contribuciones para conservar una silueta dura con sus huecos. Los bounds de
culling/caché incluyen la unión de las tres contribuciones trasladadas.

### Evidencia de esta revisión

Windows 11, Flutter 3.47.6 (`5fc346839b`), Dart 3.13.5;
`feature/object-color-picker`, base `a141ac9781886b6438464f203b26f36dedcd72b7`,
cambios locales sin commit. **50 pruebas completas del Lab pasadas**, con
distribución de referencia, simetría/dirección, huecos a suavidad cero, alfa
rotado, opacidad aplicada una vez, derivados/retención/PNG y controles en
1440×960, 390×844 y 320×400. Análisis sin incidencias en Lab (1,3 s) y app
(1,2 s). No se ha repetido toda la suite de la app; las sombras siguen aisladas
en el Lab y sus módulos compartidos.

Captura del renderer real en
`labs/vectory_effects_lab/build/shadow-evidence/wall-reference-1791479473497/wall-reference.png`.
La captura anterior comparable permanece en `wall-reference-1791479228280/`.
Oscuridad medida como `255-rojo`, sobre blanco, con centro en `(512,384)` y
base de la tarjeta en `y=535`:

| Muestra | Anterior | Revisión |
|---|---:|---:|
| Arriba `(512,225)` | 11 | 2 |
| Lateral izquierdo `(354,384)` | 12 | 12 |
| Lateral derecho `(670,384)` | 11 | 12 |
| Bajo la base `(512,542)` | 44 | 52 |
| Cola a 40 unidades `(512,575)` | 2 | 20 |
| Cola a 80 unidades `(512,615)` | 0 | 4 |
| Cola a 120 unidades `(512,655)` | 0 | 1 |

Son muestras de nuestras capturas, no de los bytes de la imagen del chat.
La comparación con esa imagen es visual; no se acredita igualdad exacta
píxel a píxel ni aceptación estética del usuario.

Windows x64 release compila en 34,4 s; APK Android ARM64 release en 79,6 s
(18,1 MB). El ejecutable aislado se abre, responde y se captura en ventana de
1782×1153 píxeles, después se cierra sólo ese proceso de comprobación. No hay
dispositivos en `adb devices`: Android físico, gestos y FPS siguen pendientes.
La penumbra mayor aumenta el área de filtros; no se extrapolan las cifras de
Suelo ni se declara aprobado el presupuesto de rendimiento.

Logs en `build/shadow-evidence/` del Lab:
`wall-reference-lab-tests.txt`, `wall-reference-lab-analyze.txt`,
`wall-reference-app-analyze.txt`, `wall-reference-windows-build.txt` y
`wall-reference-android-build.txt`.

Paquete independiente en `build/releases/2026-10-08-wall-reference/`:

- `windows/Release/vectory_effects_lab.exe`, junto a sus DLLs y datos.
- `android/vectory-effects-lab-wall-reference-arm64.apk`.
- `preview/wall-reference.png`, `profile.txt` y captura del ejecutable real
  `wall-reference-windows.png`.
- `SHA256SUMS.txt`, `SOURCE_SHA256SUMS.txt` y `build-info.json`, con procedencia
  de fuentes, artefactos, SDK, rama y estado local.

Los paquetes anteriores y las capturas previas se conservan. La aceptación
visual, perfilado/memoria/zoom propios e integración con producción permanecen
pendientes.
