# Flujos esenciales

## Crear y exportar

1. Elegir tamaño/preset o documento reciente.
2. Entrar al lienzo sin configuración obligatoria adicional.
3. Añadir objetos desde una acción primaria accesible.
4. Editar directamente y refinar en inspector.
5. Previsualizar límites de exportación.
6. Elegir formato, tamaño/escala y fondo.
7. Exportar con progreso y destino claros.

Éxito: el usuario obtiene un resultado correcto sin comprender capas avanzadas.

## Manipular un objeto

1. Seleccionar.
2. Mostrar caja, tiradores y acciones contextuales sin salto visual.
3. Arrastrar para transformar con snapping visible pero no agresivo.
4. Confirmar implícitamente al terminar el gesto; cancelar conserva estado anterior.
5. Agrupar la operación en un solo paso de historial.

## Editar texto

- Doble toque/clic entra en edición sin crear un nuevo objeto.
- La selección de texto y la transformación del cuadro son modos visualmente distintos.
- Cambios tipográficos se previsualizan manteniendo caret/selección siempre que sea posible.
- Fuentes ausentes muestran sustitución explícita y no destruyen la referencia original.

## Recuperarse de un error

- Deshacer está siempre disponible cuando existe historial.
- El autoguardado crea puntos recuperables sin congelar la interacción.
- Un documento corrupto o parcialmente incompatible abre en modo seguro cuando sea posible.
- La app diferencia fallo de guardado, fallo de exportación y pérdida de recurso enlazado.

## Documento grande

- El lienzo carga primero estructura y contenido visible.
- Miniaturas, recursos y efectos caros pueden aparecer progresivamente.
- La interfaz indica aproximaciones temporales sin bloquear la edición.
- Acciones globales ofrecen progreso/cancelación cuando superan el umbral de respuesta inmediata.

