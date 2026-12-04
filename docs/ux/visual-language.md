# Lenguaje visual

## Dirección

La interfaz toma de Framer la jerarquía compacta, el lienzo protagonista y el inspector contextual. El glassmorphism se usa de manera contenida para separar superficies flotantes del contenido, no como capa universal.

## Principios visuales

- El contenido creado por el usuario conserva el mayor contraste y protagonismo.
- Superficies persistentes tienden a ser opacas o casi opacas.
- Transparencia y blur se reservan para barras flotantes, menús breves y overlays donde aporten contexto espacial.
- Bordes sutiles separan mejor que sombras grandes.
- El color de acento comunica selección y acción; no decora indiscriminadamente.
- Densidad compacta en escritorio y objetivos táctiles cómodos en Android.

## Tokens conceptuales

Los valores finales deben probarse; estos nombres son contratos semánticos:

- `surface.canvas`, `surface.panel`, `surface.floating`, `surface.overlay`
- `text.primary`, `text.secondary`, `text.disabled`, `text.onAccent`
- `border.subtle`, `border.strong`, `selection.primary`
- `state.success`, `state.warning`, `state.error`
- `radius.control`, `radius.panel`, `radius.floating`
- `motion.instant`, `motion.quick`, `motion.contextual`

## Glassmorphism con límites

- Nunca aplicar blur de fondo a todo el árbol de interfaz.
- Reducir o desactivar blur durante gestos si el presupuesto lo exige.
- Ofrecer una variante sin transparencia para accesibilidad, ahorro o GPU limitada.
- Medir capas solapadas, escalado de pantalla y ventanas redimensionadas.
- Evitar texto pequeño sobre fondos impredecibles.

## Movimiento

- 80–150 ms para respuestas pequeñas; 150–240 ms para cambios contextuales.
- Interrumpible: una nueva acción toma control inmediatamente.
- Transformaciones del documento no se suavizan artificialmente detrás de la entrada.
- Animaciones de interfaz no deben competir con el gesto activo.
- Respetar reducción de movimiento del sistema.

## Iconografía y texto

- Un mismo concepto conserva icono y nombre entre plataformas.
- Tooltips en escritorio y etiquetas accesibles en ambas plataformas.
- Evitar iconos ambiguos sin apoyo textual en acciones destructivas o poco frecuentes.
- Mensajes claros: qué pasó, qué se conserva y cómo recuperarse.

