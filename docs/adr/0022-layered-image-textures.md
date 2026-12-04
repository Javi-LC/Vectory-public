# ADR 0022 — Capas de textura de imagen

Fecha: 2026-11-25  
Estado: Aceptado para rellenos, texto y bordes

## Contexto

Una textura única ajustada al objeto permite usar una foto como relleno.
Para repetirla a una escala independiente de la figura y combinar imágenes
transparentes hacen falta una configuración y opacidad por capa.

## Decisión

- JSON v10 guarda una pila ordenada de referencias de textura. Cada capa
  guarda ajuste al objeto o mosaico, escala ajustada o numérica y opacidad.
  La tabla de recursos de v9 se sigue usando para deduplicar los bytes.
- La escala numérica toma como referencia los píxeles originales. La vista
  previa puede decodificar una imagen más pequeña conservando el mismo tamaño
  de mosaico que el PNG. La escala ajustada conserva la proporción del azulejo.
- La pila usa el alfa de cada imagen. Un color base opcional cubre las zonas
  transparentes antes de pintar las capas. La opacidad de la pila se aplica
  sobre las capas compuestas.
- Se leen documentos v1–v9. Una textura anterior se conserva como relleno
  ajustado. PNG admite ambos modos. SVG representa las capas ajustadas y
  muestra un error explícito para mosaicos.

## Consecuencias

La geometría continúa editable como vector. Las capas y su orden participan
en el historial y se mantienen al copiar un objeto entre proyectos.
El trabajo de composición aumenta con las capas visibles y se debe medir
en el editor real con proyectos de referencia.
