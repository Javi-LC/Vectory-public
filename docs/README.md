# Centro de conocimiento de Vectory

Esta carpeta es la fuente de verdad navegable del proyecto. Está organizada por la pregunta que necesita responder un lector, no por el organigrama ni por una tecnología concreta.

## Mapa de navegación

- [`product/`](product/vision.md): visión, público, principios, alcance y criterios de éxito.
- [`ux/`](ux/experience.md): modelo mental, interfaz, interacción, accesibilidad y diseño visual.
  [Capas e inspector de producción](ux/editor-panels.md) describe sus componentes
  compartidos, comportamiento y límites actuales.
  [Controles y menús](ux/editor-controls.md) fija las medidas y patrones reutilizables.
  [Home y catálogo](ux/home-explorer.md) describe el explorador trasladado del Lab,
  sus componentes y persistencia independiente del documento.
  [Selector de color sólido](ux/color-picker.md) describe la previsualización,
  confirmación/cancelación, formatos y base de controles para gradientes.
  [Sombras en Effects Lab](ux/shadows.md) explica Tradicional/Suelo/Pared,
  proyección, controles, sesión reversible y exportación PNG del Lab.
- [`architecture/`](architecture/overview.md): límites del sistema, documento, comandos, renderizado y plataformas.
- [`performance/`](performance/performance-budget.md): presupuestos, medición, degradación y benchmark tecnológico.
- [`roadmap/`](roadmap/README.md): fases, puertas de decisión y criterios de salida.
- [`adr/`](adr/README.md): registro inmutable de decisiones arquitectónicas.
- [`research/`](research/README.md): evidencia, comparativas, preguntas abiertas y experimentos.
- [`devlog/`](devlog/README.md): cronología de avances y decisiones.
- [`glossary.md`](glossary.md): vocabulario compartido.

## Jerarquía de autoridad

Si dos documentos parecen contradecirse, aplica este orden:

1. ADR aceptado más reciente.
2. Presupuestos y contratos explícitos de arquitectura/rendimiento.
3. Visión y principios de producto.
4. Roadmap vigente.
5. Investigación y propuestas.
6. Devlog, que registra contexto histórico pero no sustituye una decisión.

## Estado de la información

| Estado | Significado | Cómo cambia |
|---|---|---|
| Decidido | Compromiso vigente | ADR nuevo que lo sustituya |
| Validado | Confirmado por evidencia | Nueva evidencia reproducible |
| Hipótesis | Supuesto pendiente | Investigación o experimento |
| Propuesta | Alternativa sin compromiso | Discusión y, si procede, ADR |
| Diferido | Fuera del horizonte actual | Revisión del roadmap |

## Mantenimiento

- El responsable de un cambio actualiza también su documentación.
- Cada benchmark conserva configuración, datos crudos y conclusión.
- Cada fase del roadmap debe cerrar con una entrada de devlog.
- Las preguntas sin resolver se centralizan en investigación y se enlazan desde donde afecten.


Biblioteca del selector: [colores y gradientes guardados](ux/fill-library.md).

Panel flotante: [Bordes](ux/borders.md).

Efectos: [Effects Lab independiente](../labs/vectory_effects_lab/README.md),
[ADR 0011](adr/0011-effects-lab.md). Suelo conserva la sombra de estudio con
proyección, alfa fuente y penumbra por profundidad:
[decisión técnica](adr/0012-studio-projected-shadows.md),
[investigación y validación](research/studio-projected-shadows-2026-10-08.md).
Pared añade separación ajustable y penumbra inferior de intensidad central:
[ADR 0014](adr/0014-wall-studio-shadows.md),
[ajuste a referencia, ADR 0015](adr/0015-wall-reference-penumbra.md),
[evidencia y pendientes](devlog/wall-shadows-2026-10-08.md).
El Lab incluye un harness Windows con runner aislado y datos crudos JSON;
sus resultados, builds y capturas se registran en el [devlog](devlog/README.md).
Sombras en producción y Android físico mantienen sus puertas pendientes.

Cristal experimental: [controles](ux/glass.md),
[ADR 0016](adr/0016-glass-material-lab.md),
[referencia y medición](research/glass-material-2026-10-08.md),
[evidencia](devlog/glass-material-2026-10-08.md).

Cristal en letras y movimiento: [ADR 0017](adr/0017-glass-text-and-movement-lab.md),
[registro](devlog/glass-text-and-movement-2026-10-08.md).
