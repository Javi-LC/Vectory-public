# ADR 0002 — Android y Windows como plataformas iniciales

Fecha: 2026-09-17  
Estado: Aceptado

## Contexto

El caso de uso combina creación móvil inmediata y trabajo de escritorio preciso. Diseñar sólo para una plataforma podría fijar supuestos difíciles de corregir.

## Decisión

Android y Windows son plataformas iniciales de primera clase. Comparten documento, conceptos y capacidades esenciales; la composición de interfaz e interacción se adapta a táctil, ratón, teclado, lápiz, tamaño y densidad.

## Consecuencias

- Los benchmarks y criterios de salida incluyen ambas plataformas.
- No se exige paridad visual píxel a píxel.
- Funciones dependientes de plataforma requieren fallback explícito.
- La elección tecnológica debe demostrar viabilidad en ambas.

## Alternativas consideradas

- Android primero y port posterior: reduce coste inicial, pero eleva riesgo arquitectónico.
- Windows primero: no valida el escenario móvil que inspira el producto.

