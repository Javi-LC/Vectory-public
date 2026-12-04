# Experiencia y modelo de interacción

## Sensación objetivo

Vectory debe sentirse como una superficie de trabajo continua: el usuario mira el resultado, actúa sobre él y usa la interfaz circundante sólo para elegir herramientas o introducir precisión.

## Estructura conceptual

- **Lienzo:** espacio principal, visualmente dominante.
- **Herramientas:** acciones de creación y navegación.
- **Inspector:** propiedades de la selección o documento.
- **Capas:** estructura, visibilidad, bloqueo y orden.
- **Barra contextual:** acciones frecuentes que cambian con la selección.
- **Estado:** zoom, guardado, modo, avisos de rendimiento y exportación.

No todos los elementos permanecen visibles en todas las plataformas.

## Windows

- Lienzo central con paneles persistentes o acoplables.
- Atajos de teclado para acciones repetidas.
- Hover, cursor y menús contextuales aportan precisión.
- Campos numéricos aceptan escritura, arrastre y ajuste con teclas.
- Paneles pueden colapsarse para priorizar el lienzo.

## Android

- Lienzo dominante y controles dentro de zonas alcanzables.
- Inspector en hoja inferior o lateral según tamaño/orientación.
- Gestos simultáneos cuidadosamente arbitrados: manipular selección no debe confundirse con navegar.
- Objetivos táctiles amplios y tiradores ajustados al zoom visual.
- El teclado en pantalla no debe ocultar el objeto o campo activo.

## Reglas de selección

- Un toque/clic selecciona el objeto superior elegible.
- Repetir o usar modificador permite resolver solapamientos.
- Tocar/clicar fondo limpia selección, salvo durante operación activa.
- La caja de selección nunca altera el documento.
- Los tiradores mantienen tamaño visual utilizable independientemente del zoom.

## Transformaciones

- La previsualización sigue la entrada en cada frame disponible.
- Modificadores alteran proporción, centro, snapping o duplicación de forma consistente.
- El inspector muestra valores durante la operación sin forzar una reconstrucción costosa.
- Una transformación continua produce una operación de historial coherente, no cientos de pasos.

## Estados esenciales

- Sin documento, documento vacío, contenido cargando, guardando, error recuperable y exportando.
- Selección nula, simple, múltiple, bloqueada o parcialmente editable.
- Herramienta inactiva, preparada, ejecutándose y cancelada.
- Modo degradado de previsualización, siempre visible y reversible.

## Accesibilidad

- Contraste verificable incluso con transparencia.
- Navegación por teclado en Windows.
- Etiquetas semánticas y orden de foco coherente.
- No depender sólo de color, hover o animación.
- Opción de reducir movimiento y transparencia.
- Tamaños táctiles mínimos y alternativas numéricas a gestos precisos.

## Pruebas UX prioritarias

1. Crear una pieza con texto, forma e imagen y exportarla.
2. Seleccionar un elemento pequeño dentro de un grupo solapado.
3. Corregir una transformación accidental mediante deshacer.
4. Alternar entre móvil y escritorio sin reaprender conceptos.
5. Editar un documento denso sin perder contexto ni fluidez.

