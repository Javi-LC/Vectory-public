# Guía de perfilado

## Principio

Perfilar antes de optimizar y volver a perfilar después. Una optimización sin datos de escena y dispositivo es una hipótesis.

## Ciclo

1. Reproducir con fixture y secuencia estable.
2. Confirmar build y frecuencia de pantalla.
3. Capturar una traza suficientemente larga.
4. Clasificar cuello: entrada, modelo, UI, CPU render, GPU, I/O, memoria o térmico.
5. Formular un cambio mínimo.
6. Comparar datos antes/después y calidad visual.
7. Guardar el resultado, incluido un resultado negativo.

## Señales a buscar

- Invalidación de toda la escena por un cambio local.
- Layout o pintura repetidos sin cambio semántico.
- Creación de objetos y presión de GC en gestos.
- Compilación de shaders durante interacción.
- Texturas/capas recreadas cada frame.
- Sincronizaciones CPU↔GPU o lectura de píxeles.
- `saveLayer`, blur o clipping fuera de límites.
- Llamadas FFI pequeñas y numerosas.
- Trabajo de serialización, miniaturas o disco en hilo crítico.

## Formato de informe

```markdown
# PERF-AAAA-MM-DD-nombre
- Commit/build:
- Plataforma/dispositivo/OS:
- Escena y secuencia:
- Hipótesis:
- Métricas antes:
- Cambio:
- Métricas después:
- Calidad/coste:
- Conclusión y siguiente paso:
```

No mezclar resultados debug con release ni comparar dispositivos sin explicitarlo.

