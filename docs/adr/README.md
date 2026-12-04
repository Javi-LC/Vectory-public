# Architecture Decision Records

Los ADR conservan decisiones duraderas y su contexto. Estados: `Propuesto`, `Aceptado`, `Rechazado`, `Sustituido`.

| ADR | Estado | Decisión |
|---|---|---|
| [0001](0001-vector-first.md) | Aceptado | El modelo del producto es vector-first |
| [0002](0002-platforms-android-windows.md) | Aceptado | Android y Windows son plataformas iniciales |
| [0003](0003-technology-after-benchmark.md) | Sustituido | La pila se elige después de benchmark; Flutter es candidato |
| [0004](0004-performance-as-contract.md) | Aceptado | El rendimiento se gestiona como contrato medible |
| [0005](0005-framework-independent-document.md) | Aceptado | Documento y núcleo no dependen del framework de UI |
| [0006](0006-flutter-initial-application-and-renderer.md) | Aceptado | Flutter para la aplicación y el renderizador inicial |
| [0007](0007-gradient-fills.md) | Aceptado | Rellenos de gradiente Dart puro y JSON v5 |
| [0008](0008-fill-library.md) | Aceptado | Biblioteca local de rellenos y persistencia independiente |
| [0009](0009-node-borders.md) | Sustituido por 0010 | Bordes vectoriales, edición reversible y JSON v6 |
| [0010](0010-stacked-borders-and-text-outlines.md) | Aceptado | Bordes apilados, rellenos compartidos, letras/cuadro y JSON v7 |
| [0011](0011-effects-lab.md) | Aceptado | Effects Lab independiente, módulos compartidos y contrato experimental de sombras |
| [0012](0012-studio-projected-shadows.md) | Aceptado para Effects Lab | Sombra proyectada de estudio, alfa fuente, penumbra por profundidad y comandos retenidos |
| [0013](0013-studio-shadow-screen-cache.md) | Aceptado para Effects Lab | Revisa retención de 0012: caché de pantalla acotada, compartición geométrica y exportación de comandos |
| [0014](0014-wall-studio-shadows.md) | Aceptado para Effects Lab | Sombra sobre pared paralela, intensidad central y mezcla de penumbra; conserva Suelo y Tradicional |
| [0015](0015-wall-reference-penumbra.md) | Aceptado para Effects Lab | Revisa la distribución de 0014: laterales tenues, halo superior reducido y cola inferior prolongada según referencia |
| [0016](0016-glass-material-lab.md) | Aceptado para Effects Lab | Cristal con captura local del fondo, blur nativo y shader de refracción/reflejos; producción pendiente |
| [0017](0017-glass-text-and-movement-lab.md) | Aceptado para Effects Lab | Letras vectoriales, superficie óptica retenida y movimiento del objeto con undo; revisa el alcance de 0016 |

| [0018](0018-glass-sampling-and-export.md) | Aceptado para Effects Lab | Muestreo bilineal y PNG supersampleado con caché aislada y presupuesto temporal |

| [0019](0019-experimental-glass-document-compatibility.md) | Aceptado para compatibilidad experimental | Conserva JSON v8 y aísla cristal sin habilitar su creación en producción |

| [0020](0020-local-document-recovery-journal.md) | Aceptado para primer incremento F1 | Borradores automáticos separados del guardado manual y recuperación por proyecto |
| [0021](0021-embedded-images-and-textures.md) | Aceptado para primer incremento de imágenes | Recursos incrustados, texturas y JSON v9 |
| [0022](0022-layered-image-textures.md) | Aceptado | Capas de textura, mosaico, escala y JSON v10 |
| [0023](0023-formatted-text-blocks.md) | Aceptado para primer incremento F3 | Formato de bloque, composición Flutter y JSON v11 |

## Cuándo crear un ADR

- Afecta a varios subsistemas o plataformas.
- Es costoso de revertir.
- Fija formato, compatibilidad, seguridad o presupuesto.
- Selecciona tecnología o descarta una alternativa importante.
- Cambia un principio aceptado.

## Plantilla

```markdown
# ADR NNNN — Título
Fecha: AAAA-MM-DD  
Estado: Propuesto

## Contexto
## Decisión
## Consecuencias
## Alternativas consideradas
## Evidencia y seguimiento
```

Un ADR aceptado se conserva. Si cambia la decisión, un ADR nuevo lo marca como sustituido.
