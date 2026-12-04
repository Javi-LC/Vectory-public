# Preguntas abiertas

Ordenadas por capacidad de invalidar decisiones.

## Seguimiento de la tecnología elegida

- Cerrado para S2: Flutter con cachés derivadas, texto vivo y trabajo diferido
  sostiene la ruta inicial; véase el ADR 0006.
- Cerrado para la elección inicial: Flutter cumple la puerta medida en Android,
  Windows y hardware suelo, con riesgos explícitos de cola y margen.
- ¿Qué estrategia de invalidación sostiene S3–S4 y ediciones localizadas?
- ¿El texto necesita un motor compartido para conservar layout?
- ¿Qué caso medido justificaría activar el escape hatch Rust/Vello?
- ¿Cómo se instrumentará GPU de forma comparable?

## Modelo y formato

- ¿Árbol estricto o referencias/grafo controlado para símbolos y máscaras?
- ¿Qué unidad, origen, precisión y convención de matrices se adoptan?
- ¿Cómo representar estilos tipográficos por rangos?
- ¿Qué recursos se embeben por defecto?
- ¿Qué codificación y contenedor equilibran inspección, tamaño y migración?

## UX

- ¿Qué flujo de selección de objetos solapados funciona mejor en móvil?
- ¿Inspector inferior, lateral o adaptativo por ancho?
- ¿Cuándo debe el snapping ceder al movimiento libre?
- ¿Qué funciones de PixelLab son esenciales para la migración inicial?
- ¿Cómo comunicar calidad reducida sin distraer?

## Producto

- ¿Cuál es el primer segmento concreto de creadores y sus tres tareas frecuentes?
- ¿Qué límites de documento se pueden prometer públicamente?
- ¿Qué formatos de importación/exportación aportan más valor temprano?
- ¿Se necesita sincronización para la primera propuesta de valor o basta transferencia manual?

## Operación

- ¿Cómo se distribuirán builds y actualizaciones en Android/Windows?
- ¿Qué diagnóstico puede recopilarse de forma privada y opcional?
- ¿Qué política de compatibilidad tendrá el formato nativo?

Cada pregunta cerrada debe enlazar su evidencia y, si fija dirección, su ADR.

