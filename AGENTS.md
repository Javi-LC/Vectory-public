# AGENTS.md

Guía de entrada para personas y agentes de IA que trabajen en Vectory. Se aplica a todo el repositorio salvo que una carpeta incluya instrucciones más específicas.

## Primero: contexto mínimo obligatorio

Lee, en este orden:

1. [README.md](README.md)
2. [Visión de producto](docs/product/vision.md)
3. [Principios](docs/product/principles.md)
4. [Arquitectura](docs/architecture/overview.md)
5. [Presupuesto de rendimiento](docs/performance/performance-budget.md)
6. [Índice de ADR](docs/adr/README.md)

Para cambios de UX, lee también `docs/ux/`. Para tecnología o renderizado, lee `docs/architecture/`, `docs/performance/` y `docs/research/` completos.

## Invariantes del proyecto

- Vectory es **vector-first**; no debe degradarse silenciosamente a un editor de bitmaps.
- Android y Windows son las plataformas iniciales de igual importancia estratégica.
- El objetivo es 120 FPS cuando sea posible y 60 FPS estables en los escenarios soportados.
- La interacción activa tiene prioridad sobre trabajo no visible o diferible.
- El glassmorphism es contenido y funcional: nunca puede perjudicar legibilidad o rendimiento.
- Flutter está seleccionado para la aplicación y el renderizador inicial por el
  ADR 0006; el documento, los comandos y el formato no dependen del framework.
- El documento debe ser portable, versionable y desacoplado del framework de UI.
- Las operaciones del usuario deben ser reversibles y deterministas siempre que sea razonable.

## Clasificación de afirmaciones

Usa estas etiquetas cuando una distinción no sea evidente:

- **Decisión:** aceptada mediante ADR.
- **Hipótesis:** debe validarse con investigación o prototipo.
- **Propuesta:** opción aún no evaluada.
- **Hallazgo:** evidencia observada y reproducible.

No presentes una hipótesis como hecho ni una propuesta como arquitectura aprobada.

## Flujo para cambios importantes

1. Describe el problema y el impacto en producto.
2. Identifica los presupuestos afectados: tiempo de frame, memoria, tamaño, batería o latencia.
3. Compara alternativas y registra evidencia.
4. Crea o actualiza un ADR si la decisión es duradera, transversal o costosa de revertir.
5. Implementa la porción mínima verificable.
6. Mide en Android y Windows cuando el cambio toque renderizado, entrada, texto o persistencia.
7. Actualiza roadmap y devlog si cambia el estado del proyecto.

## Reglas de documentación

- Enlaces relativos y nombres de archivo estables.
- Fechas ISO `AAAA-MM-DD`.
- Métricas con dispositivo, sistema, compilación, escena y procedimiento.
- Mantén documentos pequeños y enlazados; evita duplicar una fuente de verdad.
- Los ADR aceptados no se reescriben para ocultar su historia: se sustituyen con un ADR nuevo.
- No declares una tarea terminada sin criterio de aceptación y evidencia correspondiente.

## Reglas para código futuro

- Mantén separados modelo de documento, comandos, motor de renderizado, UI de aplicación y adaptadores de plataforma.
- Evita que tipos específicos del framework se filtren al formato de archivo o al núcleo de dominio.
- No introduzcas asignaciones, I/O, serialización o trabajo pesado por frame sin medición.
- Toda optimización debe conservar una referencia de corrección y una medición antes/después.
- Añade pruebas del modelo, historial y serialización antes de optimizar sus implementaciones.

## Qué no hacer todavía

- Introducir Rust/Vello, Unity u otro motor en producción sin un límite
  reproducible y un ADR que revise la decisión tecnológica vigente.
- Crear una arquitectura distribuida o de plugins antes de validar el núcleo del editor.
- Prometer compatibilidad total con formatos complejos sin definir un subconjunto verificable.
- Diseñar el roadmap por número de funciones en lugar de por riesgos y flujos completos.

## Definición documental de terminado

Un cambio relevante está documentado cuando la fuente de verdad adecuada está actualizada, los enlaces siguen funcionando, las hipótesis pendientes son explícitas y el devlog permite reconstruir qué cambió y por qué.
