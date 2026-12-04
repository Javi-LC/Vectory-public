# ADR 0003 — Elección tecnológica después del benchmark

Fecha: 2026-09-17  
Estado: Sustituido por [ADR 0006](0006-flutter-initial-application-and-renderer.md)

## Contexto

El rendimiento, texto, entrada y control del renderizado pueden determinar la viabilidad. Elegir por familiaridad o demos simples crearía un compromiso prematuro.

## Decisión

No se selecciona todavía una tecnología definitiva. Flutter se documenta y prueba como candidato relevante. La decisión se tomará con el benchmark reproducible descrito en `docs/performance/benchmark-plan.md`, mediante un ADR posterior.

Esta puerta se cerró el 2026-09-21 mediante el ADR 0006.

## Consecuencias

- No se inicia la arquitectura de producción antes de la puerta de decisión.
- Los prototipos son instrumentos de medida, no bases que deban conservarse.
- Una solución híbrida o nativa permanece abierta.
- La productividad cuenta, pero no compensa un límite crítico sin vía de escape.

## Alternativas consideradas

- Adoptar Flutter inmediatamente: rechazado por falta de evidencia específica del editor.
- Exigir implementación nativa: rechazado por cerrar opciones antes de medir.

