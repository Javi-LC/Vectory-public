# Arquitectura conceptual

Estado: **propuesta de límites**, independiente de tecnología. Su propósito es permitir experimentos sin acoplar el producto a un framework.

## Capas

```text
Aplicación y UX
  └─ Herramientas / interacción / inspector / atajos
       └─ Casos de uso y comandos
            └─ Modelo de documento + historial
                 ├─ Evaluación de escena
                 ├─ Renderizador
                 └─ Persistencia / importación / exportación

Servicios de plataforma: archivos, fuentes, GPU, portapapeles, compartir, lápiz
```

Las flechas representan dependencias hacia contratos más estables. Los adaptadores de plataforma no deben contaminar el modelo.

## Subsistemas

### Modelo de documento

Árbol o grafo ordenado de nodos con identidad estable, propiedades serializables, recursos y metadatos. No contiene widgets ni objetos del framework.

### Comandos e historial

Toda mutación significativa se representa como una operación validable y reversible. Las actualizaciones efímeras de un gesto pueden coalescerse antes de entrar en historial.

### Evaluación de escena

Resuelve herencia, transformaciones mundiales, geometría, estilos, bounds y dependencias. Produce datos consumibles por renderizado y hit-testing, con invalidación incremental.

### Renderizador

Convierte la escena evaluada en comandos de dibujo. Debe soportar culling, cachés, niveles de calidad y diagnóstico. La API no presupone un backend final.

### Interacción

Normaliza puntero, táctil, teclado y lápiz; arbitra gestos; ejecuta herramientas y proporciona overlays. Mantiene estado transitorio separado del documento persistente.

### Persistencia

Guarda el formato nativo de manera atómica, empaqueta recursos, migra versiones y recupera borradores. Importadores y exportadores traducen desde/hacia modelos externos sin redefinir el núcleo.

## Flujo de una transformación

1. Entrada normalizada llega a la herramienta activa.
2. Hit-testing identifica selección y controlador.
3. La herramienta crea una sesión de transformación efímera.
4. Cada movimiento actualiza sólo propiedades e índices afectados.
5. Evaluación invalida bounds y dependencias mínimas.
6. Renderizador repinta regiones/capas necesarias.
7. Al finalizar, se consolida un comando reversible y se programa persistencia.

## Reglas de dependencia

- UI depende de casos de uso, no del almacenamiento concreto.
- El renderizador lee snapshots o vistas coherentes; no decide semántica de edición.
- Importación/exportación no muta el documento sin pasar por validación.
- Recursos pesados tienen identificadores y ciclo de vida explícito.
- Tareas largas son cancelables y no bloquean el hilo de interacción.

## Riesgos principales

- Texto consistente y de alta calidad entre Android y Windows.
- Coste de efectos, clipping, blur y transparencia.
- Sincronización entre modelo mutable, historial y render incremental.
- Hit-testing preciso con escenas grandes.
- Cachés que mejoran frames medios pero generan picos o memoria excesiva.
- Diferencias de backend gráfico, drivers y escalado de pantalla.

Las decisiones concretas se registran en [`../adr/`](../adr/README.md).

## Implementación inicial

[`apps/vectory/`](../../apps/vectory/README.md) materializa por primera vez estos
límites sin convertirlos todavía en una API pública estable:

- `core/model`: documento y primitivas Dart puras;
- `core/commands`: mutaciones reversibles e historial;
- `core/persistence`: JSON versionado y validado;
- `application`: selección, creación y gesto efímero;
- `infrastructure/persistence`: escritura atómica y directorio privado de
  plataforma;
- `infrastructure/export`: codificación PNG y escritura local con fallback;
- `rendering`: pintura Flutter compartida por viewport y exportación PNG;
- `presentation`: entrada, panel responsive de capas/inspector, widgets y
  `CustomPainter` de Flutter.

El benchmark permanece fuera de estas dependencias. Su código no es importado
por la aplicación.

La propuesta para preferencias de interfaz, temas de datos y posibles puntos
de extensión se documenta en
[personalización y extensiones](ui-customization-extensions.md). Su prototipo
visual y el estado de traspaso figuran en
[UI Lab: componentes aprobados](../ux/ui-lab-handoff.md).
