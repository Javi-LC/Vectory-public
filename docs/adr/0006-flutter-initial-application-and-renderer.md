# ADR 0006 — Flutter para la aplicación y el renderizador inicial

Fecha: 2026-09-21
Estado: Aceptado
Sustituye: [ADR 0003](0003-technology-after-benchmark.md)

## Contexto

Vectory necesita una pila común para Android y Windows sin renunciar al suelo
de 60 Hz ni al objetivo de 120 Hz en dispositivos capaces. El ADR 0003 aplazó
la elección hasta medir una escena S2, texto, imágenes, efectos e interacción,
y comparar el riesgo dominante con una referencia especializada.

Las campañas reproducibles aportan evidencia suficiente para iniciar el
producto, aunque no eliminan todos los riesgos:

- En Realme 5 Pro a 60 Hz, la ruta híbrida con efectos obtuvo pipeline p95 de
  13,534 ms y p99 de 14,524 ms, sin intervalos visibles de dos periodos. El
  guion completo obtuvo p95 de 13,463 ms y máximo visible de 16,951 ms. Cumple
  la cadencia visible, pero no conserva siempre el objetivo interno habitual de
  13 ms.
- En POCO X6 Pro a 120 Hz, el mismo guion obtuvo pipeline p95 de 5,856 ms y p99
  de 6,714 ms. Los percentiles tienen margen frente a 8,33 ms, pero existen
  hitches aislados de dos y tres periodos.
- La ruta Android de entrada recibió y emparejó 248 eventos de tres gestos; su
  aproximación callback→siguiente raster obtuvo p95 de 6,843 ms. No equivale a
  una medida física dedo→fotón.
- Flutter y Rust/Vello sostuvieron 60 Hz en las comparaciones Windows. Vello no
  mostró una ventaja de extremo a extremo que compense ahora un segundo motor,
  y en Intel UHD presentó más picos visibles en el fixture comparable.
- El riesgo de texto en el hardware suelo tuvo una mitigación verificable:
  atlas derivado, texto vivo durante edición y reconstrucción diferida. La
  fuente de verdad continúa siendo vectorial.
- El proxy energético del POCO fue inconcluso por la granularidad del contador.
  No se interpreta como evidencia favorable ni adversa para Flutter.

## Decisión

Vectory usará **Flutter estable y Dart para la aplicación inicial de Android y
Windows**, incluida la primera implementación del canvas del editor.

La decisión tiene estos límites obligatorios:

1. El modelo de documento, comandos, historial y formato permanecen
   independientes de Flutter conforme al [ADR 0005](0005-framework-independent-document.md).
   Sus contratos no exponen `Widget`, `BuildContext`, `Canvas`, `Path` ni tipos
   equivalentes del framework.
2. Evaluación de escena y renderizado se separan mediante un puerto propio. La
   primera implementación usa las primitivas de Flutter/Impeller, pero no posee
   la semántica del documento.
3. Texto, imágenes y grupos pueden tener representaciones raster derivadas,
   paginadas e invalidables. Durante interacción se prioriza texto vivo o
   calidad adaptativa y se difiere cualquier reconstrucción capaz de introducir
   un salto visible.
4. Las integraciones de archivos, fuentes, ventana, GPU, portapapeles, compartir
   y lápiz se encapsulan en adaptadores de plataforma pequeños.
5. Rust/Vello se conserva como benchmark y posible renderizador especializado,
   pero no entra en la pila de producción sin un nuevo ADR y evidencia sobre el
   mismo caso que Flutter no pueda resolver.
6. El benchmark no se convierte en el scaffold del producto. Solo se reutilizan
   contratos, fixtures, instrumentación y técnicas que superen revisión.

## Consecuencias

### Positivas

- Se puede iniciar el flujo vertical con una UI compartida y una única base de
  interacción para las dos plataformas prioritarias.
- La elección ya tiene evidencia en Windows, Android a 60/120 Hz, dos backends
  Impeller y una referencia Rust/Vello.
- La estrategia de escape permite sustituir el renderizador o mover trabajo
  acotado detrás de FFI sin migrar documento, historial y producto completo.
- Las mitigaciones de texto, calidad e invalidación forman parte del contrato
  de rendimiento desde el primer incremento.

### Costes y riesgos aceptados

- 120 FPS no están bloqueados sin excepciones; la cola de frame pacing sigue
  necesitando telemetría y presupuestos de regresión.
- El Realme conserva poco margen en paneo, efectos y edición. Añadir trabajo al
  hilo crítico sin medir puede romper el suelo de 60 Hz.
- IME, shaping complejo, fuentes ausentes, stylus, accesibilidad, S3/S5,
  redimensionado Windows, sesiones largas y energía válida no están cerrados.
- El atlas es una caché de rendimiento, no una arquitectura tipográfica ni una
  representación persistente.
- Flutter pasa a ser una dependencia relevante, aunque el núcleo portable
  limita el coste de una sustitución futura.

## Alternativas consideradas

### Rust/Vello como pila inicial

No aceptada. Es una referencia gráfica valiosa, pero el prototipo no cubre un
shell completo, Android, entrada, IME, accesibilidad ni efectos equivalentes.
Las campañas Windows no demuestran una ventaja de experiencia que justifique
esa complejidad ahora.

### Flutter como shell y renderizador Rust desde el inicio

Diferida. Introduciría FFI, sincronización de recursos y dos toolchains antes
de identificar un límite que lo requiera. Sigue siendo la vía de escape si un
caso reproducible la justifica.

### UI nativa independiente en Android y Windows

No aceptada para la primera versión. Duplica interacción y presentación sin
evidencia de que resuelva el riesgo de canvas mejor que la ruta ya medida.
Los adaptadores nativos concretos siguen permitidos.

### Motor generalista como Unity

No aceptado. No existe evidencia comparable que compense ampliar el runtime y
adaptar una aplicación de edición 2D, texto y UI de productividad al modelo de
un motor de juego. Puede reevaluarse solo ante un requisito nuevo y medible.

## Disparadores de revisión

Un nuevo ADR debe revisar la decisión si ocurre cualquiera de estos casos:

- una escena objetivo incumple de forma repetible 60 Hz en hardware suelo tras
  aplicar culling, invalidación y degradación permitida;
- S3 o una edición localizada obliga a trabajo proporcional al documento y no
  admite una corrección razonable dentro del renderizador Flutter;
- texto, IME, stylus o fidelidad entre plataformas presenta una incompatibilidad
  crítica sin adaptador acotado;
- un fallo de backend/driver afecta de forma sostenida a dispositivos dentro de
  la matriz soportada;
- una referencia especializada resuelve el mismo caso con margen material y
  su coste de integración, memoria, distribución y mantenimiento está medido.

## Evidencia y seguimiento

- [Interacción de editor en Android](../research/flutter-android-editor-interaction-2026-09-20.md)
- [Efectos sobre la ruta híbrida](../research/flutter-android-hybrid-effects-2026-09-20.md)
- [Texto y atlas en hardware suelo](../research/flutter-android-realme-text-atlas-2026-09-20.md)
- [POCO X6 Pro a 120 Hz](../research/flutter-android-poco-x6-pro-120hz-2026-09-19.md)
- [Comparación Flutter/Vello en Intel UHD](../research/flutter-rust-integrated-gpu-60hz-2026-09-18.md)
- [Comparación Flutter/Vello en GTX](../research/flutter-rust-60hz-comparison-2026-09-18.md)
- [Proxy energético inconcluso](../research/flutter-android-energy-proxy-2026-09-21.md)

El primer incremento posterior debe crear el scaffold de producción y validar
un flujo vertical pequeño: documento framework-independent, comando reversible,
viewport Flutter y round-trip probado. Las campañas existentes pasan a ser
baseline de regresión, no una tarea que deba prolongarse antes de construir.
