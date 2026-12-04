# ADR 0007 — Rellenos de gradiente independientes de Flutter

Fecha: 2026-10-05  
Estado: Aceptado

## Contexto

El panel flotante sólo editaba colores sólidos. El usuario solicita los tipos
lineal, circular y angular del Lab, conectados al documento real. Mantenerlos
únicamente en el widget perdería apariencia al cerrar, guardar o exportar.

## Decisión

Cada rectángulo, primitiva y texto admite un `FillGradient` opcional e inmutable.
Sus valores son Dart puro: tipo, 2–32 paradas ordenadas entre 0 y 1 con ARGB,
ángulo en radianes, centro normalizado y radio relativo al lado menor.
Las posiciones iguales permiten discontinuidades. El ángulo lineal determina
extremos en los límites normalizados; el angular gira alrededor de su centro.
El radio circular es mayor que cero y hasta dos veces el lado menor.

El JSON pasa a v5. Se siguen leyendo v1–v4 como rellenos sólidos y los lectores
anteriores rechazan v5 en vez de perder el gradiente silenciosamente. Guardar
escribe v5; abrir no reescribe los archivos por sí solo.

El ARGB existente permanece como color sólido y, mientras hay gradiente, su alfa
es la opacidad del objeto. Al convertir un sólido, su alfa pasa a las paradas y
la opacidad del objeto queda en 100%, evitando aplicarla dos veces. El selector
edita alfa por parada; Opacidad del inspector multiplica todas las paradas.

La edición utiliza la transacción existente de propiedades: preview sin revisión,
un único ReplaceNodeCommand al aplicar y restauración exacta al cancelar.
Mover, redimensionar y cambiar visibilidad/bloqueo retienen el relleno.

Canvas y PNG comparten shaders Flutter, sin rasterizar el modelo. SVG emite
linearGradient/radialGradient nativos en coordenadas locales previas a rotación.
SVG angular falla con un mensaje que recomienda PNG, pues el subconjunto no
puede representarlo exactamente. No se generan bitmaps ni sectores aproximados.

## Consecuencias

Hay migración de formato y cobertura de validación, historial, interacción y PNG.
El Lab sigue siendo independiente. La textura de imagen y paletas siguen pendientes.
No se declara validado el presupuesto de FPS ni accesibilidad en hardware físico.

## Alternativas consideradas

- Estado sólo visual: no cumple guardado ni historial.
- Sustituir todos los ARGB por una jerarquía de pintura: amplía innecesariamente
  el cambio a fondo de mesa y otras propiedades que todavía son sólidas.
- SVG angular mediante sectores o imagen: pierde fidelidad o estructura vectorial;
  se prefiere rechazo explícito hasta disponer de un contrato de exportación.

## Evidencia y seguimiento

Las pruebas y compilaciones de este incremento se registran en el
[devlog](../devlog/README.md). Interacción y geometría del selector se describen
en [selector de color](../ux/color-picker.md).
