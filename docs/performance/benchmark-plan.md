# Plan de benchmark técnico

Estado: **puerta tecnológica inicial completada**. El
[ADR 0006](../adr/0006-flutter-initial-application-and-renderer.md) selecciona
Flutter para iniciar el producto; este plan y sus fixtures permanecen como
baseline de regresión y protocolo para revisar la decisión.

## Objetivo

Elegir o descartar estrategias tecnológicas con evidencia reproducible antes de comprometer la arquitectura. El primer candidato formal será Flutter, comparado al menos contra una referencia nativa o especializada en los riesgos más importantes.

## Prototipo equivalente

Cada candidato debe implementar la misma aplicación de prueba:

- Viewport con paneo y zoom.
- Escena vectorial determinista cargada desde fixture.
- Texto, imágenes, paths, grupos, clipping, opacidad, sombra y blur.
- Selección, hit-testing y transformación en tiempo real.
- Overlays de tiradores/guías.
- Cambio de propiedades durante el gesto.
- Contadores y exportación de trazas.

No se puntúa belleza, arquitectura de producción ni número de widgets.

## Hardware mínimo de prueba

- Android de gama media representativa y pantalla de 60/120 Hz si está disponible.
- Android de referencia alta para conocer techo, no para fijar el suelo.
- Windows en portátil integrado y equipo con GPU dedicada.
- MSI Katana 15 con RTX 4060 puede ser máquina de desarrollo/techo, pero no único objetivo.

Los modelos exactos se registran antes de ejecutar la campaña.

## Procedimiento

1. Bloquear fixtures, cámara y secuencias de entrada reproducibles.
2. Compilar en modo release/profile equivalente.
3. Ejecutar warm-up y descartar muestras iniciales.
4. Repetir cada escenario al menos 10 veces por plataforma.
5. Capturar frame times CPU/GPU, memoria, energía aproximada, tamaño y trazas.
6. Inspeccionar stutters además de promedios: p50, p95, p99, máximo y rachas.
7. Repetir tras varios minutos para detectar throttling o crecimiento.
8. Archivar datos crudos, scripts, commit y conclusión.

## Experimentos específicos para Flutter

- `CustomPainter`/render objects frente a composición de widgets.
- Repaint boundaries y estrategia de invalidación.
- Skia frente a Impeller según plataforma/configuración soportada.
- Coste de blur, saveLayer, clipping, sombras y grandes cantidades de texto.
- Caché de pictures/geometría y consumo de memoria.
- FFI con núcleo mínimo simulado, incluyendo lotes frente a llamadas finas.
- Entrada de alta frecuencia, stylus, IME y accesibilidad.
- Redimensionado de ventana y escalado fraccional en Windows.

## Puertas de decisión

Flutter avanza si:

- Cumple 60 FPS estables en hardware suelo y 120 FPS donde sea razonable.
- No presenta fallos críticos sin vía de escape en texto, entrada o GPU.
- La ruta de pintura permite invalidación y diagnóstico suficientes.
- El coste de una posible extensión nativa es aceptable.
- La productividad no se logra a costa de límites estructurales del editor.

Se descarta o limita a shell si un riesgo crítico incumple de forma reproducible y no existe mitigación viable.

## Entregables

- Repositorio/carpeta de benchmark reproducible.
- Tabla de resultados y datos crudos.
- Trazas representativas.
- Registro de anomalías.
- ADR de elección tecnológica o decisión de ampliar investigación.

