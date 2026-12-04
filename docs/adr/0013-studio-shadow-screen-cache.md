# ADR 0013 — Caché de pantalla para sombras Estudio

Fecha: 2026-10-08  
Estado: Aceptado para Effects Lab. Revisa la política de retención del
[ADR 0012](0012-studio-projected-shadows.md); conserva su modelo, proyección,
composición, alfa y alcance experimental.

## Contexto

**Hallazgo:** retener `ui.Picture` reduce preparación CPU, pero reproduce las
capas de desenfoque cuando el backend vuelve a pintar. Las primeras mediciones
Windows con 64 sombras detectaron coste raster elevado; acotar explícitamente
las capas redujo memoria, sin resolver ese coste. Los informes antes/después
y su entorno se conservan en el [devlog](../devlog/README.md).

La interacción debe reutilizar un efecto sin convertir el documento en bitmap,
ampliar una captura insuficiente durante zoom ni usarla para exportación. Los
presupuestos afectados son raster, generación de derivados, memoria y primer
frame tras cambios de geometría, estilo o escala.

## Decisión

El renderer del Lab conserva comandos vectoriales como referencia de corrección
y añade una imagen derivada por efecto Estudio para el viewport. La fuente y
los parámetros continúan editables y no destructivos. Tradicional conserva su
pintura anterior. La exportación PNG dibuja los comandos a su resolución final
sin consultar la caché raster, incluso después de usarla en pantalla.

La demanda de resolución es `DPR × escala de cámara`. La admisión redondea hacia
arriba a potencias de `√2`; una imagen admitida nunca tiene menos resolución
que la pantalla que debe cubrir. Al aumentar la demanda se reemplaza una imagen
insuficiente. Al reducirla se puede conservar una imagen mayor, hasta dos veces
el bucket solicitado, antes de sustituirla. El muestreo de pantalla es bilineal;
la referencia de comandos permite comprobar sus pequeñas diferencias de píxel.

Se rasteriza únicamente el rectángulo del efecto, con origen local y bounds
redondeados hacia fuera en píxeles. Se usa `Picture.toImageSync`: obtiene el
handle sin lectura de píxeles al host; Flutter rasteriza de forma diferida y,
cuando tiene contexto GPU, mantiene la imagen en GPU. La API también permite
backend CPU. Los fallos de rasterización vuelven a la pintura de comandos.
[Contrato Flutter](https://api.flutter.dev/flutter/dart-ui/Picture/toImageSync.html).

La admisión tiene límites explícitos:

| Recurso | Límite |
|---|---:|
| Payload estimado de imágenes, Windows | 96 MiB |
| Payload estimado de imágenes, Android | 48 MiB |
| Imagen individual | 16 MiB |
| Ancho o alto de imagen | 4096 píxeles |
| Dibujos de efectos y siluetas retenidos | 128 de cada uno |

El payload se estima como `ancho × alto × 4`. Excluye padding, formatos elegidos
por el backend, superficies de blur, handles, compositor y memoria del driver;
es un límite de admisión, no una medición exacta de memoria GPU. Las métricas
separan payload de imágenes, estimación de comandos y RSS del proceso.

Si la siguiente imagen excede esos límites, se dibujan los comandos completos
a la escala actual. No se baja la resolución ni se expulsan otros efectos
activos para intentar admitirla otra vez cada frame. Un working set mayor que
el presupuesto puede perder rendimiento; la imagen mantiene su calidad.

Las sombras Estudio se compilan con fuente en coordenadas locales y se trasladan
al pintar. Pueden compartir dibujo e imagen si coinciden geometría actual,
tamaño, rotación, alfa general, gradiente fuente y todos los parámetros de la
sombra. Rectángulos incluyen radios; formas incluyen tipo; texto incluye texto,
tamaño y fontSize, dentro del contrato tipográfico actual. Posición, identidad,
RGB de un relleno sólido y bordes no cambian su máscara. El gradiente completo
se compara conservadoramente, también cuando dos colores producen el mismo
alfa. Variantes futuras no reconocidas usan el nodo como clave conservadora.

Antes de admitir nuevos derivados se purgan dibujos que dejaron de estar
activos. Una edición conserva el derivado anterior si otro objeto aún lo usa;
libera imágenes obsoletas y sus `Picture` cuando dejan de usarse. El límite de
dibujos conserva expulsión LRU. Cerrar el renderer libera todos sus handles.
[Contrato de liberación de imágenes](https://api.flutter.dev/flutter/dart-ui/Image/dispose.html).

## Consecuencias y alternativas

La implementación añade una caché local del Lab, sin dependencia nueva ni
cambio en documento, codec de producción o motor. Descarta una captura de
escena a resolución fija porque degrada el zoom y amplía la invalidación.
Retener sólo comandos permanece como fallback y referencia, pero no evita
repetir blur. Un atlas, shader nuevo o una tarea de preparación distribuida
añadirían infraestructura que este incremento no necesita.

La primera generación y los cambios de bucket siguen teniendo coste raster.
Compartir geometría evita ese trabajo en objetos equivalentes; no lo elimina
para fuentes únicas. Modificar todos los estilos por frame sigue siendo una
carga adversarial. No se deduce de esta decisión una garantía de 60/120 FPS,
estabilidad de diez minutos ni rendimiento Android sin medir en dispositivo.

## Evidencia y seguimiento

La validación inicial de 32 pruebas del Lab incluyó comparación con comandos, huecos y
alfa espacial a distintas escalas; reemplazo/reutilización durante zoom;
compartición sin colisiones de máscara; edición local, fallback por presupuesto,
exportación vectorial y liberación. Los resultados y las mediciones de hardware
tienen su fuente de verdad en el devlog.

El harness conserva `edit` para comparar la edición adversarial de todos los
objetos, y añade `edit-one` para una sesión de preview de un seleccionado.
Mide CPU del controlador por separado, cachés y recursos por fase, escala
solicitada y tiempos nativos. La [guía del Lab](../../labs/vectory_effects_lab/README.md)
describe las campañas y sus límites; las mediciones completas antes/después
deben acompañar cualquier afirmación de fluidez.

## Ajuste incremental tras medición — 2026-10-08

**Hallazgo parcial:** las primeras campañas distinguen dos costes. Reutilizar
derivados favorece el paneo de una escena con muchos efectos; generar un
derivado desechable en cada preview de una sola sombra amplia puede costar más
que sus filtros nativos. Los resultados preliminares motivan esta revisión;
el devlog conserva informes, entorno, procesos completos y comparación final.
No constituyen por sí solos una aceptación de cadencia o memoria sostenida.

**Decisión:** el efecto identificado por `editingNode` e `editingIndex` dentro
de una sesión abierta dibuja sus comandos `Picture` y filtros nativos, sin
generar imágenes de pantalla durante esa sesión. El resto de efectos estables
sigue reutilizando derivados. Confirmar o cancelar devuelve el efecto a la
política de admisión habitual. Se conserva su resolución y referencia de
corrección; cambia la preparación elegida durante la interacción.

El viewport se calcula en coordenadas de documento mediante la cámara inversa
y se intersecta con la mesa. Antes de una nueva admisión, las imágenes sin
propietarios visibles o usadas exclusivamente por el efecto en edición se
liberan. Un propietario estable visible mantiene su imagen compartida aunque
otro objeto equivalente empiece a editarse.

La pintura del relleno y los bordes se omite fuera de bounds conservadores que
incluyen giro, glifos que exceden la caja declarada y ancho exterior de bordes.
Estudio comprueba por separado los bounds completos de la proyección con su
margen de blur: una sombra puede entrar en el viewport mientras su fuente
permanece fuera. Tradicional conserva el recorte global, porque sus bounds de
path no incluyen toda la penumbra. La animación de paneo ajusta el viewport al
desplazamiento antes de evaluar visibilidad.

La comprobación de esta revisión debe incluir sesión activa frente a comandos,
preservación de propietarios compartidos, fuente exterior con sombra visible,
bordes/glifos exteriores, pan/zoom y exportación. El estado de análisis,
pruebas y campañas completas se registra en el devlog; el resultado inicial
de 32 pruebas anterior no cierra automáticamente esta cobertura adicional.
