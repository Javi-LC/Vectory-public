# Estrategia de plataforma y tecnología

## Estado

El [ADR 0006](../adr/0006-flutter-initial-application-and-renderer.md) selecciona
Flutter estable y Dart para la aplicación y el renderizador inicial en Android
y Windows. El modelo, los comandos, el formato y la evaluación de escena se
mantienen tras contratos propios para evitar que la elección sea irreversible.

## Candidatos

### Flutter — seleccionado

Razones para evaluarlo:

- UI multiplataforma coherente y productiva.
- Renderizado controlado y buen soporte de animación.
- Android y Windows dentro del mismo ecosistema.
- Posibilidad de pintura personalizada e integración nativa.

Preguntas que debe responder el benchmark:

- ¿Mantiene 60/120 FPS y frame pacing estable en escenas realistas?
- ¿Cuál es el coste de repaints, capas, clipping, blur y texto?
- ¿Permite controlar cachés, hit-testing y calidad adaptativa?
- ¿Qué ocurre con IME, fuentes, lápiz, accesibilidad y ventanas Windows?
- ¿Cuánto cuesta cruzar FFI si parte del núcleo o renderizador es nativo?

Flutter es la decisión vigente, condicionada por los presupuestos y disparadores
de revisión del ADR 0006. El prototipo de benchmark no es el scaffold de
producción.

### Alternativas conservadas como vías de escape

- UI nativa por plataforma con núcleo compartido.
- Núcleo/renderizador nativo (por ejemplo, Rust/C++) con shells por plataforma.
- Framework multiplataforma alternativo con acceso directo a GPU.
- Arquitectura híbrida: UI productiva y canvas especializado.

Rust/Vello permanece como referencia especializada. No se ampliará por paridad
de funciones: solo se implementará un caso equivalente cuando exista un límite
reproducible que pueda cambiar la decisión.

## Matriz de decisión

| Dimensión | Peso inicial | Evidencia mínima |
|---|---:|---|
| Frame pacing y latencia | 30% | Trazas en escenarios definidos |
| Fidelidad gráfica/texto | 15% | Golden images y casos tipográficos |
| Android + Windows | 15% | Prototipo funcional en ambos |
| Control del motor | 10% | Perfilado, cachés e invalidación |
| Productividad/mantenibilidad | 10% | Implementación y complejidad medidas |
| Memoria/energía/tamaño | 10% | Métricas comparables |
| Ecosistema y riesgo | 10% | Dependencias, soporte y escape hatch |

La matriz guio la investigación, pero no se convirtió en una puntuación falsa:
las implementaciones no cubren el mismo producto extremo a extremo. La decisión
se apoya en puertas observables y conserva como pendientes energía, texto
complejo, stylus, accesibilidad y escenas densas.

## Estrategia de escape

Incluso si se elige una solución multiplataforma, el modelo, los comandos, el formato y las suites de benchmark deben permanecer portables. Los puntos nativos se encapsulan detrás de contratos pequeños. Una limitación crítica debe poder resolverse reemplazando un subsistema, no el producto entero.

