# Carta digital — primera versión

## Alcance

Carta digital dentro de Turnia para propietarios y administradores de restaurantes. Los equipos autogestionados y usuarios de consulta no tienen acceso al editor. No habilita reservas ni cambia cobros o propinas. Se integra con las propinas especiales y la corrección de soporte ya publicadas.

- Identidad: nombre público, bienvenida, logo, color y nota al pie.
- Hasta 30 categorías y 300 productos, con orden ajustable, nombre, descripción, precio entero en CLP, fotografía y estados visible/disponible.
- Subida de JPG/PNG/WebP hasta 5 MB, convertidos a JPEG de hasta 1.200 píxeles en el cliente.
- Borrador privado, vista previa, publicación explícita y pausa. Cambiar un producto a agotado exige publicar para actualizar la carta pública.
- Enlace `carta.html?c=UUID` permanente por restaurante y descarga del QR en PNG y SVG generado localmente, sin servicios de QR externos.
- Carta pública sin cuenta, con categorías, búsqueda y aviso de agotados. No inicia sesión, no lee sesiones existentes y no muestra borradores, identificadores internos del restaurante, trabajadores ni propinas.
- Recarga manual y al volver a una pestaña después de 60 segundos. Ante un error de red o una carta pausada se ocultan los precios anteriores. No promete disponibilidad sin conexión.

## Uso

1. Entrar a Turnia con una cuenta propietaria o administradora y seleccionar el restaurante.
2. Abrir **Carta digital**, completar la identidad, agregar categorías y productos.
3. **Guardar borrador** para conservar cambios y obtener el enlace y QR. El enlace no muestra la carta hasta publicar.
4. Revisar **Vista previa** y pulsar **Publicar carta**. Usar **Copiar enlace** o **Compartir enlace** si el navegador lo permite.
5. Para imprimir, elegir **Tarjeta para la mesa** y revisar la vista previa. **Descargar tarjeta PNG** guarda una imagen de 1200 × 1600 píxeles. El nombre y el color proceden de la versión pública. Conviene probar el QR en el papel y con la luz del salón antes de imprimir varias copias. El enlace depende del origen de la web. Usar únicamente el QR del sitio definitivo.
6. Para cambios diarios, editar precios/disponibilidad y volver a publicar. **Pausar carta pública** conserva el enlace y el borrador.

## Modelo y permisos

`propina_private.turnia_menus` conserva documentos draft/published separados y una revisión creciente. No tiene concesiones directas al cliente. Funciones públicas invoker llaman implementaciones privadas que verifican identidad confirmada, permisos de edición, restaurante activo/no archivado y ausencia de tipo equipo. Los cambios se serializan por restaurante y exigen la revisión esperada: una sesión atrasada recibe un conflicto sin sobrescribir datos.

La lectura anónima utiliza un esquema nuevo y limitado (`turnia_menu_public`) con una sola función de lectura privilegiada. No se concede acceso al esquema privado existente a `anon`. La respuesta se construye mediante una lista explícita de campos permitidos y filtra categorías/productos ocultos. El código identifica una carta pública; no es una credencial para datos privados.

Las fotos se alojan en un bucket público específico, `turnia-menu-images`, con límite de tamaño y MIME. Solo administradores autorizados pueden insertar dentro de la carpeta de su restaurante. Los nombres son UUID nuevos; no se permiten sustituciones ni borrado desde este módulo, para no romper fotos usadas por una versión publicada. Las imágenes cargadas son públicas incluso mientras la carta es borrador, y la interfaz lo informa. Antes de escalar, implementar limpieza administrativa de objetos huérfanos con comprobación de referencias a draft/published; no borrar automáticamente al quitar una foto del borrador.

El módulo no permite enlaces arbitrarios a fotografías externas. El SQL valida el origen de Storage de este proyecto y la carpeta del restaurante. Si se migra a otro proyecto, actualizar el origen en SQL y frontend antes de desplegar.

## Corrección de soporte

La política de INSERT original dependía de una lectura a `propina_restaurants`, que los usuarios con alcance personal no pueden realizar. `turnia_can_open_support` verifica exclusivamente pertenencia activa, cuenta confirmada y restaurante activo/no archivado. La política conserva creador propio y estado inicial pendiente. No se concede lectura general del restaurante ni acceso a propinas ajenas.

## Validación automatizada

`npm ci --ignore-scripts` y `npm test` ejecutan la suite existente y tres bloques nuevos:

- PostgreSQL local (PGlite): reproduce el error original de soporte y verifica la corrección con las políticas reales; comprueba acceso de dueño/admin/viewer/otro local/cuenta sin confirmar, drafts privados, publicación/pausa, código permanente, revisiones obsoletas, validación de precios e imágenes, políticas de subida y aislamiento de restaurantes suspendidos/archivados.
- Interfaz (jsdom): edición, vista previa, publicación/pausa, errores, conservación de borradores, ocultación a trabajadores/equipos, limpieza al salir y respuestas tardías al cambiar de restaurante. Un decodificador QR independiente recupera el enlace generado.
- Carta pública: solicitudes sin sesión, categorías, búsqueda sin acentos, agotados, protección frente a HTML inyectado, enlace inválido, retirada de precios al pausar y errores de red.

Auth y red se simulan; PGlite utiliza el esquema de operaciones inspeccionado en producción el 8 de diciembre, con la migración de propinas especiales instalada. Solo Storage y el registro de equipos usan tablas de prueba reducidas. No se enviaron correos, crearon tickets reales ni modificaron datos de producción durante estas pruebas. La suite no acredita una subida real a Storage ni una sesión real de propietario en el navegador. La publicación se verifica con una transacción de prueba revertida en producción y lecturas públicas de la API; las pruebas de subida cubren la política de acceso en PostgreSQL local.

## Publicación coordinada

Migración nueva: `20261127230632_turnia_digital_menu.sql`. La corrección de soporte `20261127230624_turnia_personal_support_access.sql` ya está aplicada; no repetirla.

El historial previo del repositorio es incompleto: no ejecutar reset ni reconstruir producción desde esta carpeta. Aplicar solamente la migración nueva de carta digital después de revisar la propuesta. No contienen backfill de propinas ni activan cartas de restaurantes existentes.

Antes de integrar la rama en `main` (Render despliega automáticamente): aplicar la migración de carta al proyecto correcto, consultar asesores, revisar privilegios y bucket, verificar que una lectura pública con código inexistente devuelve null. Después publicar los archivos y comprobar el flujo propietario → borrador → publicar → visitante sin sesión → pausar. Mantener deshabilitados los cobros.

Si falla el frontend, volver a la versión anterior de archivos; las migraciones son aditivas y las cartas no afectan los repartos existentes. No eliminar la tabla o bucket como rollback, pues puede haber cartas guardadas. Para retirar una carta pública ya publicada se usa la acción explícita de pausa.

## Siguiente módulo

Reservas será una entrega posterior con franjas/cupos, duración, panel de estado y enlace público. Esta versión no muestra un botón de reserva que aún no funciona.

## Subcategorías — ampliación del 14 de diciembre de 2026

Implementado en la rama de desarrollo, todavía sin publicar. Dentro de cada categoría se pueden crear, renombrar, ordenar y quitar hasta veinte subcategorías. Cada producto pertenece opcionalmente a una subcategoría de su propia categoría. No se crean categorías anidadas adicionales. Los productos sin subcategoría se presentan primero; los demás siguen el orden de los grupos y conservan su orden relativo. Quitar un grupo conserva sus productos como «Sin subcategoría» y requiere confirmación. Eliminar una categoría completa mantiene la advertencia existente de eliminación de sus productos.

La vista previa y la carta pública muestran encabezados de subcategorías solo cuando contienen productos visibles. La búsqueda reconoce nombres de grupo sin depender de tildes. Un producto agotado sigue siendo visible con su aviso; uno oculto no aparece. Guardar borrador no publica los cambios, y el enlace y QR permanecen iguales.

Modelo: `categories[].subcategories` es una lista opcional de `{id,name}` y `items[].subcategory_id` es un UUID del mismo grupo principal o una cadena vacía. El servidor comprueba nombres, tipos, referencias e identificadores únicos y elimina claves no permitidas. La lectura pública excluye grupos sin productos visibles. Los documentos antiguos sin estos campos siguen siendo válidos.

La migración `20261214140000_menu_subcategories.sql` reemplaza el validador y la lectura pública conservando sus privilegios. No actualiza filas, revisiones, fechas ni códigos de cartas existentes. Aplicar tras la secuencia previa y antes de servir menu-admin v2 y menu-common v2; los estilos usan menu.css v3. No volver al validador anterior después de guardar subcategorías, porque descartaría esos campos al guardar. Para revertir la interfaz conservar esta migración y los documentos: el cliente anterior muestra los productos sin agrupación y mantiene los campos existentes al editar. Probar reversión antes del despliegue.

Las pruebas de carta comprueban la actualización desde una carta ya publicada, conservación exacta del estado administrativo al aplicar la migración, rechazo de referencias a otra categoría, límites, datos privados, borrador separado, orden público, búsqueda, nombres con HTML y eliminación de grupos sin pérdida de productos. Pruebas específicas y suite de PostgreSQL nativo local superadas. Falta validación alojada y visual en Safari, Android y escritorio. No se ha modificado producción ni creado recursos.

## Mover productos — 15 de diciembre de 2026

El editor permite elegir otra categoría y pulsar «Mover producto». Conserva identificador, fotografía, nombre, descripción, precio y estados de visibilidad/disponibilidad, incluidas las ediciones aún sin guardar. El producto se añade al final de la categoría elegida y queda sin subcategoría; se puede asignar luego a un grupo del destino. La interfaz indica antes de mover que se retira esa asignación. Una categoría oculta se identifica en el selector y en el aviso posterior. El foco vuelve al nombre del producto trasladado.

Mover no llama al servidor ni publica: requiere guardar borrador o publicar explícitamente. Se rechaza un destino vacío, inexistente o igual al origen. No cambia el máximo global de productos ni el QR. Si guardar falla por conflicto, se conserva el borrador local; se mantienen los controles existentes al cambiar de restaurante o cerrar sesión. Recargar la versión guardada permite descartar un traslado no guardado, con la advertencia habitual por cambios pendientes.

No requiere otra migración después de subcategorías. El cliente usa menu-admin v3. Pruebas de interfaz y PostgreSQL nativo verifican conservación de datos, error de guardado, destino oculto, publicación explícita y presencia única del producto. Para revertir basta recuperar el cliente anterior; las ubicaciones ya guardadas siguen siendo documentos compatibles. Pendiente validación alojada y en dispositivos antes de publicar esta ampliación.
