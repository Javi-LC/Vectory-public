# Personalización y extensiones de interfaz

Fecha: 2026-09-23  
Estado: propuesta de límites; no es un ADR ni habilita instalación de código.

## Objetivo

Permitir colores de acento, temas y preferencias de accesibilidad sin acoplar
la apariencia al documento, y conservar puntos de extensión para funciones
futuras. El UI Lab externo ejercita el catálogo completo de prototipo. La app
de producción ya usa `EditorPanelColors` como extensión de tema y permite
inyectar paleta y acento en `VectoryApp`; aún no consume ese catálogo ni guarda
preferencias. Sus widgets y límites se describen en
[capas e inspector](../ux/editor-panels.md).
El [Home de producción](../ux/home-explorer.md) separa componentes visuales,
tokens, navegación efímera y catálogo persistente Dart puro. Sus formularios,
tarjetas y callbacks pueden rediseñarse sin modificar documentos ni historial;
esa separación no habilita carga de plugins o temas de terceros.

## Contratos

```text
Preferencias del usuario ──> tema resuelto ──> tokens semánticos ──> widgets UI
Documento + comandos ────────────────────────────────────────────> canvas
Catálogo de secciones ──> ajustes y paneles disponibles
```

- Preferencias tipadas y versionables: ID de tema, acento opcional y reducción
  de movimiento. Su persistencia pertenece a infraestructura; no al documento.
- Tema: paquete de datos identificado por ID con nombre, brillo y colores por
  rol (`canvas`, `panel`, `floating`, `menu`, `hover`, `text`, `border`, `accent`).
  Los widgets leen roles, no colores específicos de una marca.
- Acento: sobreescribe sólo los roles de selección/acción; no modifica rellenos,
  gradientes ni muestras guardadas por el usuario.
- Ajustes: secciones registradas con IDs con espacio de nombres; una nueva
  sección puede añadirse sin editar el diálogo raíz. Cada ajuste futuro define
  valor, validación, persistencia/migración, accesibilidad y valor por defecto.
- Movimiento: el sistema y la preferencia local pueden desactivar o abreviar
  animaciones. Las animaciones decorativas continuas deben detenerse.

En el Lab, `UiLabThemeCatalog`, `UiLabColors`, `UiLabSettingsCatalog` y
`UiLabSettingsController` ejercitan estos límites. Son APIs de prototipo, no
formato público. Sólo el tema oscuro y el acento son personalizables de forma
visible hoy. Un tema claro completo requiere migrar los colores neutros que
siguen literales y probar contraste, iconos, sombras y edición del lienzo.

## Temas instalables: propuesta futura

Un pack importable debería ser **sólo datos declarativos**, sin Dart, scripts
ni acceso a archivos/red. Antes de aceptarlo: versión de esquema, IDs con
espacio de nombres, límite de tamaño, validación de colores/roles, contraste,
compatibilidad, vista previa y reversión al tema seguro. La importación sólo
afecta a la interfaz; el proyecto abierto mantiene su apariencia. Es una
capacidad candidata, no una función disponible.

## Plugins: propuesta futura

Un plugin de funcionalidad exige una decisión de arquitectura independiente.
Posibles puntos de extensión: herramientas, paneles de inspector, importadores,
exportadores y comandos. Cada aporte declara ID, versión de API, capacidades,
permisos, presupuesto de tiempo/memoria y estrategia de desactivación. Las
mutaciones del documento pasan por comandos validados y reversibles; un plugin
no recibe acceso directo al árbol mutable o al renderizador. Android y Windows
deben conservar el mismo formato de documento aunque una extensión no esté
disponible en una plataforma. La carga de código de terceros, su aislamiento y
su distribución aún no están decididos; un registro de secciones no equivale
a un instalador de plugins.

## Criterio para avanzar

Antes de publicar temas: tokens completos, persistencia/migración, contraste,
pruebas visuales Android/Windows y medición de frames. Antes de plugins:
caso de uso real, modelo de capacidades/permisos, compatibilidad del documento,
recuperación ante fallos, presupuesto de rendimiento y ADR aceptado. Esto sigue
la [regla de entrada de funciones](../product/scope.md) y el
[roadmap](../roadmap/README.md).
