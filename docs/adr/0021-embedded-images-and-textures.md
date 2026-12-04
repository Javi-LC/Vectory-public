# ADR 0021 — Imágenes incrustadas y texturas

Fecha: 2026-11-25  
Estado: Aceptado para el primer incremento de imágenes

## Contexto

Las imágenes importadas desde archivos, portapapeles o arrastre se deben
reabrir con el documento, aunque el origen desaparezca. Un mismo tipo de
recurso debe servir para objetos de imagen, rellenos y bordes. La decodificación
afecta al presupuesto de memoria y el arrastre en el lienzo debe seguir siendo
independiente de la lectura de archivos.

## Decisión

- JSON v9 guarda bytes codificados en base64 con su MIME en una tabla de
  recursos del documento. El nodo imagen, el relleno de formas y texto y
  cada borde pueden referenciar ese recurso.
  El modelo Dart puro conserva geometría, opacidad e historial de edición.
- Se admiten PNG, JPEG y WebP hasta 12 MiB, 8192 píxeles por lado y 16 MiP por
  recurso. El documento admite 32 MiB de recursos codificados. Se usa un
  fotograma por recurso y se validan formato y dimensiones al importar.
- El visor decodifica fuera de la pintura y reduce el lado mayor a 2048
  píxeles. PNG prepara su propia caché a resolución de origen. Cada caché
  admite hasta 128 MiB de imágenes decodificadas y comunica errores de carga.
- Las texturas se ajustan al rectángulo del objeto y se recortan según la
  geometría pintada. SVG incrusta datos mediante elementos de imagen y
  patrones. Las limitaciones de exportación del resto de efectos se conservan.

## Consecuencias

El JSON se puede copiar con las imágenes y se lee el formato anterior v1–v8.
Base64 aumenta el tamaño del documento. Reutilizar una imagen en varias
propiedades referencia una única entrada. La resolución de vista previa puede
ser menor que la del PNG exportado. La asociación con archivos del sistema,
un contenedor binario y el recorte editable siguen en el roadmap.

## Alternativas consideradas

Las referencias absolutas pierden recursos al mover o borrar los originales.
Un contenedor binario con manifiesto evitaría la expansión de base64 y
permitiría carga por demanda, a cambio de revisar la escritura atómica y la
recuperación. El JSON incrustado reutiliza la persistencia y permite validar
el flujo de imágenes antes de decidir ese contenedor.
