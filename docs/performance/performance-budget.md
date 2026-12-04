# Presupuesto de rendimiento

El rendimiento es una función visible del producto. “Va fluido” no es criterio de aceptación.

## Objetivos de frame

| Frecuencia | Ventana total | Objetivo de trabajo de app | Uso |
|---|---:|---:|---|
| 120 Hz | 8,33 ms | ≤ 6,5 ms habitual | Dispositivos/pantallas capaces |
| 60 Hz | 16,67 ms | ≤ 13 ms habitual | Suelo soportado |

El margen restante absorbe compositor, sistema operativo, variabilidad de driver y presentación. Se evalúan CPU y GPU por separado.

## Criterios propuestos

- Interacción sostenida: al menos 99% de frames dentro de la ventana tras warm-up en escenas objetivo.
- Ningún bloqueo de interacción superior a 50 ms en operaciones habituales.
- Latencia de entrada a respuesta visual: ideal ≤ 1 frame; nunca acumular eventos sin necesidad.
- Carga/guardado/exportación no congela la interfaz; progreso a partir de 100 ms percibidos.
- Memoria estable durante 10 minutos de edición repetitiva, sin crecimiento no explicado.

Son umbrales iniciales y deben asociarse a hardware objetivo antes de convertirse en puerta de release.

## Presupuesto orientativo por frame a 120 Hz

| Trabajo | Presupuesto orientativo |
|---|---:|
| Entrada + herramienta | 0,5 ms |
| Mutación/evaluación incremental | 1,0 ms |
| Layout UI | 1,0 ms |
| Preparación/pintura CPU | 2,0 ms |
| GPU | 4,0 ms |
| Margen y variabilidad | restante |

Las etapas pueden solaparse; la tabla detecta regresiones, no prescribe un pipeline.

## Escenas de referencia

- **S1 Básica:** 20 objetos, texto, imagen, guías y selección.
- **S2 Creador:** 200 objetos, 20 textos, 10 imágenes, sombras y transparencias.
- **S3 Densa:** 2.000 nodos, grupos anidados, 200 visibles en viewport.
- **S4 Efectos:** clipping, gradientes, sombras y blur en límites soportados.
- **S5 Tipografía:** múltiples fuentes, tamaños, scripts y edición activa.
- **S6 Estrés:** 10.000 nodos para observar degradación y límites, no como promesa inicial.

## Interacciones medidas

Paneo, zoom, mover/rotar/escalar selección, marquee, editar texto, arrastrar propiedad, reordenar capas, deshacer ráfaga, abrir/guardar y exportar.

## Estrategias permitidas de degradación

- Culling fuera de viewport.
- Cachés de geometría, texto o capas con política explícita.
- Menor resolución temporal para efectos durante gesto.
- Desactivar blur de interfaz durante interacción.
- Aproximar sombras/gradientes en preview, nunca en exportación final sin aviso.
- Diferir miniaturas, índices secundarios, guardado y trabajo no visible.

## Instrumentación obligatoria

- Duración y percentiles de frames CPU/GPU.
- Frames perdidos y rachas consecutivas.
- Latencia de entrada.
- Conteo de nodos evaluados/pintados y área invalidada.
- Hits/misses y memoria de cachés.
- GC/asignaciones o equivalentes.
- Memoria de proceso/GPU cuando esté disponible.
- Marca de calidad/degradación activa.

Cada informe incluye commit, build release/profile, dispositivo, SO, resolución/escala, frecuencia real, temperatura aproximada, escena, duración y trazas.

