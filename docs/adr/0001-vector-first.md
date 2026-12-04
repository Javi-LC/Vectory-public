# ADR 0001 — Modelo vector-first

Fecha: 2026-09-17  
Estado: Aceptado

## Contexto

Vectory debe combinar la inmediatez de editores móviles con documentos que sigan siendo editables al crecer. Un modelo raster principal simplificaría ciertos efectos, pero perdería estructura y precisión.

## Decisión

El documento es vector-first. Formas, paths, texto, transformaciones, estilos y relaciones conservan su semántica. Se permiten imágenes raster y rasterización interna para efectos, caché, preview o exportación, sin reemplazar destructivamente la fuente vectorial.

## Consecuencias

- El modelo y el historial operan sobre objetos estructurados.
- Renderizado y exportación deben distinguir fuente y representación temporal.
- Efectos no representables deben declararse, aproximarse o rasterizarse con consentimiento.
- El coste de evaluación y caché aumenta, pero habilita edición no destructiva.

## Alternativas consideradas

- Raster-first con capas: rechazado para la identidad central.
- Dos modos independientes: diferido por complejidad y ruptura del modelo mental.

