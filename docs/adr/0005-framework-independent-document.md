# ADR 0005 — Documento independiente del framework

Fecha: 2026-09-17  
Estado: Aceptado

## Contexto

La tecnología de UI está abierta y puede requerir partes nativas o migración. Persistir tipos del framework haría al formato frágil y convertiría prototipos en deuda permanente.

## Decisión

El modelo lógico, los comandos y el formato nativo no dependen de widgets, árboles visuales ni tipos específicos del framework. Los adaptadores traducen hacia renderizado e interfaz.

## Consecuencias

- Existe coste inicial de contratos y traducción.
- El núcleo se prueba sin UI.
- Es posible reemplazar shell o renderizador con menor impacto.
- El formato expresa semántica de Vectory, no detalles de implementación.

## Alternativas consideradas

- Serializar directamente el árbol de UI: rechazado por acoplamiento y migración.

