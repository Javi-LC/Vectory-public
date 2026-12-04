# UI Lab: componentes aprobados y traspaso

Fecha: 2026-10-05

Estado: noveno incremento, selector de relleno sólido conectado a objetos reales
en un panel flotante a la izquierda del inspector.
Paletas, bibliotecas de plantillas/componentes y validación en
hardware siguen pendientes.

## Fuente y límite

El UI Lab Flutter recuperado vive en `labs/vectory_ui_lab/`; anteriormente estaba
en el workspace local `Vectory-UI-Lab`. Es un banco de diseño e interacción. Sus widgets y datos de
demostración no son todavía componentes de producción, ni sus pruebas de widget
constituyen un benchmark. El traspaso debe conservar su presentación aprobada,
no reinterpretarla ni añadir nombres/disposiciones nuevos. Los adaptadores
conectan valores y gestos a comandos reales; no introducen los objetos de
demostración del Lab en los documentos del usuario.

## Componentes y decisiones de diseño

| Área | Contrato visual y de interacción | Estado |
|---|---|---|
| Capas | Panel izquierdo ocultable en escritorio, 288 px iniciales y borde arrastrable entre 248 y 360 px, limitado por el espacio del lienzo; doble clic restaura tamaño; grupos anidados, iconos de tipo, visibilidad/bloqueo, selección múltiple y reordenación. | Árbol con medidas, Inter, iconos y selección sólida del Lab; expansión animada, drag, bloqueo y visibilidad persistentes trasladados. Restricciones de grupos conectadas a edición y exportación; selección múltiple pendiente. |
| Pestañas | Barra superior compacta, cierre y adición con animación localizada; controles de ventana sólo en Windows ancho. | Medidas y slot de punto/X del Lab; sesiones reales independientes, cierre, duplicado, menú y flechas de overflow. Historial, selección y cámara se conservan por sesión. |
| Inspector | Secciones de posición, tamaño, estilo y vector; cambiar sección no entra en modo edición; al pulsar la sección activa se oculta. | Disposición del Lab recuperada: referencia/alineación, Flechas/Pad, X/Y debajo; W/H con proporción y rotación; filas compactas de estilo. Controles sin soporte real se desactivan explícitamente. |
| Móvil | Lienzo siempre visible; herramientas inferiores y controles flotantes compactos; sin ventanas nativas. | Dock inferior, panel contextual y cajón de capas trasladados; validar en hardware. |
| Movimiento | Pad, flechas, reglas X/Y y controles relativos como modos; sensibilidad editable; coordenadas visibles. | Pad de escritorio y componente de cuatro modos móviles trasladados del Lab, conectados a transacciones reales. Captura infinita de puntero y selección múltiple pendientes. |
| Color | Relleno, opacidad, radios, bordes, sombras; editor de color y stops de degradado; biblioteca de carpetas. | Selector sólido flotante junto al inspector: tono, saturación/brillo, HEX/RGB/HSL y alfa, con previsualización cancelable y comando único. Clic exterior aplica y continúa en el editor; Escape/volver cancela. Bordes, sombras y biblioteca de paletas pendientes. |
| Menús | El menú contextual de carpeta es la referencia: superficie oscura, filas espaciosas, icono a la izquierda, separador sutil y hover legible. | Menú del documento y acciones de capa/selección compartidas; Home incorpora acciones de carpeta/proyecto, filtro y orden. Creación/importación cambian el desplegable sin ventana adicional. |
| Creación | Dock inferior aprobado y selector cuya forma recuerda la elección. | Selector y rectángulo/elipse/triángulo/estrella reales, con historial, guardado y PNG/SVG; texto y grupo conservados. Importación de medios pendiente. |
| Cámara | Mostrar, ocultar o redimensionar paneles no mueve el lienzo. | Viewport estable bajo paneles superpuestos; encaje inicial único, zoom/pan y encaje explícito; pruebas durante animaciones y cambios de breakpoint. |
| Home | Explorador, carpetas, plantillas/componentes, filtros y tarjetas aprobados en el Lab. | Estructura concreta trasladada: rail/árbol, recientes, breadcrumb/buscador, grid/list de carpetas/proyectos, filtro/orden, creación/presets/importación JSON, renombrado, mover, duplicar y papelera recuperable. Catálogo persistente separado; bibliotecas de plantillas/componentes vacías, sin lógica ficticia. |

## Reglas de traspaso

1. El estado de documento y las mutaciones viven en modelo/comandos, no en el
   widget visual. Cambiar el tema de interfaz nunca modifica el documento.
2. Los menús, colores, espaciado, radios, tipografía, iconos y duraciones se
   expresan con tokens o componentes compartidos. No copiar valores literales
   del Lab a cada panel.
3. Cada control necesita estado de foco, teclado y semántica; hover y color no
   son las únicas señales de selección. Respetar reducción de movimiento,
   escalado de texto y contraste.
4. Medir panel de capas, inspector, menús y animaciones junto al canvas en los
   escenarios S1/S2 de [presupuesto](../performance/performance-budget.md),
   Android y Windows; comprobar que el cierre/apertura no crea picos de frame.
5. Mantener el contrato visual entre plataformas, adaptando la distribución al
   espacio disponible. Los controles de ventana son exclusivos de escritorio.

## Pendiente antes de dar el diseño por integrado

- Pasar los colores neutros y de estado del Lab a tokens semánticos; la
  personalización del acento ya tiene una primera implementación en el Lab.
- Definir tema claro y contraste elevado con pruebas visuales y de legibilidad.
- Hacer persistentes las preferencias en la aplicación; el Lab las mantiene
  sólo durante la sesión.
- Verificar teclado, lector de pantalla, tamaño táctil y texto ampliado.
- Comparar frame pacing con y sin paneles en hardware objetivo.

Los componentes de producción y su comportamiento se detallan en
[capas e inspector](editor-panels.md). La estrategia de temas y extensiones está en
[personalización y extensiones](../architecture/ui-customization-extensions.md).
El contrato, los componentes y límites del explorador están en
[Home de producción](home-explorer.md).
El selector sólido y su transacción de edición están en
[selector de color](color-picker.md).

## 2026-10-05 — Gradientes conectados

El décimo incremento activa los rellenos lineal, circular y angular con paradas
editables, geometría, guardado JSON v5, historial y PNG. SVG soporta
lineal/circular y rechaza angular con aviso explícito. Véase
[selector de color y gradientes](color-picker.md).

## 2026-10-05 — Biblioteca de rellenos conectada

El undécimo incremento conecta guardar colores/gradientes completos, recientes,
carpetas y reutilización entre proyectos, con almacenamiento local independiente
y deshacer de biblioteca. Véase [biblioteca](fill-library.md). Bordes, sombras,
textura de imagen y validación física siguen pendientes.

## 2026-10-05 — Bordes conectados

Panel flotante basado en la referencia del usuario y los controles comunes:
color, grosor uniforme/por lado, estilo y posición, con preview reversible,
JSON v6, PNG/SVG. Véase [Bordes](borders.md).
