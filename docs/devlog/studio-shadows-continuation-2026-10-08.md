# Continuación: sombras Estudio

Fecha: 2026-10-08. Trabajo detenido a petición del usuario para apagar el equipo.
La funcionalidad no está cerrada; no publicar ni integrar la rama de migración.

## Estado conservado

- Sombra Estudio utilizable en Effects Lab; modelo, controles, historial,
  importación v1/v2, máscaras de alfa, texto, giro y exportación PNG vectorial.
- Tradicional preservada. Producción mantiene su alcance previo.
- Caché derivada a escala pantalla/DPR, buckets √2, geometría local compartida,
  culling del viewport y liberación de recursos. El efecto en sesión activa
  dibuja comandos nativos; los demás reutilizan imágenes.
- Decisiones: [ADR 0012](../adr/0012-studio-projected-shadows.md) y
  [ADR 0013](../adr/0013-studio-shadow-screen-cache.md).
- 34 pruebas del Lab pasadas tras el último cambio funcional; análisis de Lab
  y aplicación limpios. Las 287 pruebas de aplicación pasaron anteriormente;
  desde entonces no cambió el modelo ni la UI compartida de sombras.
- Windows 11, i7-12650H, Flutter 3.47.6 / Dart 3.13.5, viewport físico
  1782×1055, DPR 1,25, pantalla informada a 144 Hz. GPU efectiva no verificada.
- Android físico no disponible, confirmado por el usuario; ADB no detecta
  dispositivos. No confundir compilación APK con validación física.

## Evidencia local

Dentro de `labs/vectory_effects_lab/build/shadow-evidence/`:

- `final-lab-tests.txt`, `final-lab-analyze.txt`, `final-app-analyze.txt`.
- `studio-vs-traditional.png` y ejemplos por objeto, generados por el renderer.
- `benchmark-runs/20261008-161631-821bc1d3/`: tres procesos, 24 fases por
  proceso, referencia completa frente a caché antes del bypass de edición.
- `benchmark-runs/20261008-163157-c83408dc/`: tres procesos, 12 fases por
  proceso, ruta final retenida, ajustes distintos, paneo y edición de un objeto.
  Los tres JSON y `summary.json` están completos y validados.
- Se conservaron también los ensayos iniciales, incluidos resultados lentos.

Mediana de raster p95 entre tres procesos finales, milisegundos:

| Escena Estudio | Paneo | Edición de un objeto |
|---|---:|---:|
| Rectángulo | 2,780 | 2,688 |
| Combinados | 2,589 | 2,800 |
| 64 efectos distintos | 1,973 | 3,228 |

Estas duraciones de trabajo del engine no acreditan presentación física ni
latencia de entrada. Las seis variantes Estudio quedaron por encima del 99 %
de muestras dentro del presupuesto de 60/120 Hz en esta campaña caliente.
La referencia de 64 sombras sigue siendo costosa: raster p95 ~121 ms en paneo.

## Pendiente antes de finalizar

1. Investigar el pico RSS de la campaña final: 1712,8 MiB, aunque el payload
   propio de 64 imágenes es ~65 MiB. Los picos muestreados por fase son menores;
   no se ha aislado la causa de los transitorios ni probado estabilidad 10 min.
2. Medir zoom nativo, especialmente 64 ajustes distintos a zoom 2 y cruces de
bucket. El presupuesto puede obligar a fallback vectorial de alto coste.
3. Posibles experimentos aún NO implementados: reducir padding de blur de
   cuatro a tres sigmas conservando referencia de píxeles; buckets de escala
   más próximos para reducir sobre-resolución y memoria. No cambiar a ciegas.
4. `SystemChannels.skia` permite controlar recursos presupuestados, pero su
   límite automático aquí ya es ~86 MiB y no acota todas las texturas propias,
   buffers pendientes ni driver. No se aplicó ninguna modificación del motor.
5. Reconstruir Windows UI release y APK ARM64 con el código final: los artefactos
   existentes en `build/releases/2026-10-08-studio/` son anteriores a las últimas
   optimizaciones. El runner Profile actual es el harness, no la aplicación UI.
6. Actualizar devlog principal, roadmap, resultados, hashes y manifiesto de
   artefactos. Mantener explícita la validación Android física pendiente.

Al continuar: leer este archivo, revisar el estado local sin descartar cambios
ajenos y empezar por memoria/zoom. No repetir las campañas ya completas salvo
que una modificación o un resultado nuevo lo justifique.

## Nueva prioridad tras revisión visual — 2026-10-08

El usuario conserva esta proyección como Suelo y solicita principalmente una
sombra sobre pared, aclarando que busca un acabado realista sin simulación
literal. El Lab incorpora Pared y abre esa escena. La continuación debe
empezar por revisar el acabado de Pared con el usuario antes de otra campaña
de optimización. [Decisión](../adr/0014-wall-studio-shadows.md),
[estado y evidencia actuales](wall-shadows-2026-10-08.md).
Las cifras de este traspaso pertenecen únicamente a Suelo; sus pendientes de
memoria/zoom permanecen abiertos y no acreditan el rendimiento de Pared.
