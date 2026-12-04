# Investigación

Esta área separa evidencia y preguntas abiertas de las decisiones. Una investigación puede informar un ADR, pero no lo sustituye.

## Líneas activas

| Tema | Estado | Resultado esperado |
|---|---|---|
| Benchmark Flutter y referencias | Cerrado para la elección inicial | Evidencia consolidada en el [ADR 0006](../adr/0006-flutter-initial-application-and-renderer.md); las campañas siguen como baseline de regresión |
| Técnicas de rendimiento de editores visuales | En curso | [patrones externos y siguientes experimentos](visual-editor-performance-techniques-2026-09-19.md) |
| Modelo de documento | Prototipo inicial | Round-trip e historial implementados; faltan recursos, migraciones y contenedor nativo |
| Texto y fuentes | Pendiente | Riesgos de layout, fallback y exportación |
| Entrada/gestos | Pendiente | Arbitraje táctil, ratón y lápiz |
| Efectos y glassmorphism | Pendiente | Límites de calidad y coste |
| Sombras proyectadas de estudio | Suelo y Pared en Effects Lab; revisión visual y validación por plataforma | [Técnicas, límites y criterios](studio-projected-shadows-2026-10-08.md); [Suelo](../adr/0012-studio-projected-shadows.md); [Pared](../adr/0014-wall-studio-shadows.md) |
| Formatos externos | Pendiente | Subconjuntos SVG/PNG y pérdidas explícitas |
| Usuarios/competencia | Inicial | Flujos y necesidades prioritarias |

Consulta [comparativa inicial](competitive-landscape.md) y [preguntas abiertas](open-questions.md).

## Plantilla de estudio

~~~markdown
# Tema
- Fecha y responsable:
- Pregunta:
- Hipótesis:
- Método y muestra:
- Evidencia/datos:
- Limitaciones:
- Hallazgos:
- Recomendación:
- Decisión/ADR relacionado:
- Próximo experimento:
~~~

## Reglas

- Conservar también resultados negativos.
- Distinguir medición, interpretación y recomendación.
- Citar versión, plataforma y fecha de fuentes cambiantes.
- No generalizar desde una demo vacía o un único dispositivo.
- Las comparativas de producto estudian flujos y compromisos, no buscan copiar apariencia.

- [Cristal: referencia y experimento inicial](glass-material-2026-10-08.md):
  Liquid Glass, alfa/composición, captura local y primera medición Windows.

- [Cristal en letras y movimiento: evidencia](../devlog/glass-text-and-movement-2026-10-08.md):
  máscara óptica aproximada, contornos vectoriales y medición propia Windows.
