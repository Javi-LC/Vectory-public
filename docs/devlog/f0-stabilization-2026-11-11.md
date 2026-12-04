# F0 — Integridad de sesión y base verificable

Fecha: 2026-11-11. Estado: **incremento implementado y validado automáticamente**;
F0 continúa abierta por la validación física Android y las campañas de hardware.

## Problema y alcance

La [revisión inicial](state-review-2026-11-10.md) detectó una prueba de versión
desactualizada y cristal parcial. La implementación encontró además que el
arranque no leía el archivo principal antes de exponer el ejemplo editable y que
el cierre podía descartar ediciones aparecidas durante un guardado asíncrono.
Los presupuestos afectados son integridad del documento, latencia de I/O,
memoria de derivados y buffers PNG. No se implementa todavía autosave.

## Cambios

- `bootstrapDocument` carga antes de mostrar el editor. Si no hay archivo permite
  el primer guardado; si la lectura falla conserva las copias y entrega una sesión
  sin almacenamiento con aviso persistente. La exportación sigue disponible si
  su adaptador funciona. La recuperación válida conserva el estado de procedencia.
- Una lectura inicial fallida deshabilita también catálogo/familia de proyectos
  hasta reiniciar. Es un aislamiento deliberado para no escribir sobre datos que
  no se pudieron leer; no se presenta como recuperación completa de la aplicación.
- Guardado, apertura, reparación y exportación no adoptan resultados ni notifican
  un controlador que ya se ha liberado.
- Cierre Windows: botón, Alt+F4 y petición nativa comparten confirmación y no
  duplican menús. Después de esperar escrituras se revalidan los proyectos; si
  aparecen cambios nuevos, la app permanece abierta y avisa. Se intercepta
  `WM_CLOSE` y sólo se autoriza el cierre tras la decisión de Dart, conforme al
  [contrato Win32](https://learn.microsoft.com/en-us/windows/win32/winmsg/wm-close).
- El viewport ahora posee y libera su renderer de cristal y transmite DPR/zoom.
  Se mantienen documentos v8 sin habilitar un panel nuevo de creación.
- Se libera la caché al quitar/ocultar el último material. El culling del artboard
  evita reservar superficies invisibles; PNG tiene caché aislada, admisión previa,
  supersampling y error explícito. No se sustituye material ni se rebaja a v7.
- La demanda del fondo se cuantiza una vez. Se elimina también un factor adicional
  innecesario en la superficie óptica de exportación. Las referencias verifican
  composición, alfa, huecos, orden de capas y reutilización de derivados.

Contrato y alternativas: [ADR 0019](../adr/0019-experimental-glass-document-compatibility.md).
Los ADR históricos del Lab conservan su alcance original.

## Entorno y procedimiento

Windows 11 Pro, versión 10.0.26300, compilación 26300. Flutter Windows 3.47.6,
framework `5fc346839b`, Dart 3.13.5. Se utiliza el SDK instalado sin actualizarlo;
difiere del entorno histórico 3.47.4 del rescate. Gradle usa el JBR configurado.
Los comandos se ejecutan mediante `cmd.exe /d /c` desde WSL, sin compartir un SDK
Linux ni regenerar runners. La traza de arranque registra Impeller OpenGLESSDF;
la GPU física y los presupuestos de frame no se verifican aquí.

Se conservan logs, capturas y un manifiesto SHA-256 de fuentes en
`apps/vectory/build/f0-validation-2026-11-11/`.
El manifiesto de artefactos incluye APK y todo el bundle Windows (no sólo EXE).
Son artefactos locales ignorados por Git; al limpiar builds desaparecen y deben
regenerarse. No se publican datos privados ni se integra la rama.

## Resultados finales observados

| Comprobación | Resultado |
|---|---|
| `flutter analyze --no-pub` | Sin incidencias; código 0 |
| `flutter test --no-pub --reporter expanded` en editor | **373 aprobadas**; código 0 |
| Mismo comando en Effects Lab | **76 aprobadas**; código 0 |
| `flutter build windows --release --no-pub` | Correcto; código 0 |
| `flutter build apk --release --no-pub --target-platform android-arm64` | Correcto, APK 19,3 MB mostrado por Flutter; código 0 |
| `adb devices -l` | Sin dispositivos conectados; no se instala ni se borra nada |

La suite añade 86 casos respecto a las 287 pruebas iniciales. Incluye lectura
inicial pendiente/corrupta/recuperable, cambios durante guardado, cierre nativo,
finalización tras `dispose`, v1–v8, rechazo de valores/grupos, undo/redo/cancelación,
PNG/SVG, prefijos multicapa, alfa/huecos, límites, caché y apertura del cristal en
widgets de ancho/estrecho con DPR 2. El caso de versión no soportada usa ahora
`currentFormatVersion + 1`.

El build Android emite avisos de acceso nativo Java y versiones XML del SDK,
pero termina correctamente. No se aceptan licencias ni se cambian toolchains
para ocultar avisos. Un build correcto no demuestra comportamiento físico.

## Referencia de la corrección de escala

Un probe Dart 3.13.5 reproduce la implementación anterior:
para demanda 1,5 o 2, la primera cuantización da `2.0000000000000004` y la segunda
`2.8284271247461907`: **factor de área 2**. Después, el renderer pasa la demanda
original a `GlassBackdrop`, que realiza una sola cuantización. La prueba compara
bytes admitidos con un fondo preparado una vez más su superficie independiente,
comprueba reutilización entre demanda 1,5 y 2 e invalidación al pasar a 3.

Es evidencia numérica y de contadores de asignación, no una medida de FPS, RSS,
GPU o duración. Los derivados no cuentan pictures, scratch, codec ni driver.

## Prueba con el ejecutable Windows

Se inicia el Release real, con copia local previa de los datos de soporte,
sin editar ni guardar proyectos del usuario. Se capturan ancho de escritorio y
ventana estrecha. Al redimensionar, el lienzo conserva cámara, por lo que puede
quedar parcialmente fuera del área visible: no se fuerza un nuevo encaje.

Una petición `WM_CLOSE` mantiene el proceso abierto y muestra Guardar y cerrar,
Cerrar sin guardar y Cancelar. La cancelación permite continuar con la sesión. Finalmente se elige Cerrar sin
guardar en el proceso creado para el smoke y se comprueba que termina; no se
matan instancias del usuario.
Las capturas `windows-startup.png`, `windows-native-close.png` y
`windows-narrow.png` se inspeccionan como evidencia visual local. La suite
automatizada verifica también cierre aprobado y nuevas ediciones durante la
espera; la captura de una ventana no sustituye el flujo completo de composición.

## Pendientes y siguiente incremento

F0 **no se declara cerrada**: faltan smoke físico Android y campaña de entrada,
memoria sostenida y frame pacing en hardware Android/Windows. No se acreditan
60/120 FPS, energía ni accesibilidad completa. Cristal sigue experimental, con
compilación síncrona de escena y sin culling por viewport.

F1 mantiene como siguiente porción proyectos seguros/portables y autosave de
contenido. El arranque seguro evita que ese futuro autosave sobrescriba un
archivo aún no leído. Apertura mediante el sistema, contenedor con recursos,
política de recuperación y retención requieren su incremento y ADR propios.
