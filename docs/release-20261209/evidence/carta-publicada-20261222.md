# Publicación de la carta del 22 de diciembre de 2026

La [entrega de carta #55](https://github.com/nicolasvalenciah1-hue/Turnia/pull/55) se publicó por separado de los módulos de reservas y marketing. La [validación #370](https://github.com/nicolasvalenciah1-hue/Turnia/actions/runs/51168785888) corresponde a la revisión final con el ajuste de navegación. Render sirvió la revisión `c5c5bd0900954e55ea50f1d0a5fbf9d3e5baab6c` en [Turnia](https://turnia-kkbm.onrender.com/). Se cotejó el contenido de ocho direcciones de la interfaz publicada con los archivos aprobados, incluidas ambas variantes de la hoja de estilos.

## Alcance efectivo

- El administrador puede mover productos, organizarlos en subcategorías y generar un QR PNG o SVG y una tarjeta de mesa. La tarjeta toma el nombre y color publicados. El visitante puede buscar, filtrar por disponibilidad y restablecer los filtros. No se incorporaron formularios ni solicitudes de reservas a la carta de producción.
- Si al abrir una cuenta nueva se entra a la carta antes de recibir la membresía, la guía podía ocultar el QR. Se reprodujo esa demora, se corrigió la selección de pantalla en #55 y se añadió una prueba.
- La única migración de la serie de diciembre que se aplicó en esta entrega es `20261214140000_menu_subcategories.sql`. El registro alojado figura como `20261222210245_turnia_menu_subcategories`. Las dos definiciones y sus permisos se compararon con los de la base aislada. No volver a ejecutar esta migración. Los quince archivos de `pendingSQL` siguen pendientes en producción.
- No cambiaron los servicios de correo, los pagos ni las cuentas de producción. Las nueve funciones nuevas existen en pruebas, sin entrega real de correo, y no se instalaron en producción.

## Comprobaciones

La copia cifrada del 15 se verificó antes del corte. Se cotejaron sus 25 archivos y las cuatro imágenes descargadas de Storage. Los 34 conjuntos comparados coincidieron antes y después del cambio. Se restauraron 625 filas de 30 tablas en una instancia local. Se verificaron por separado la reversión antes de confirmar, la comprobación de publicación y pausa sobre esa copia y la reposición de las dos funciones anteriores. La conciliación de producción siguió cuadrando, sin cierres especiales reales en el conjunto revisado.

Se probó la interfaz de la entrega con una base de ensayos, filtros en cinco anchos entre 320 y 1440 px, una cuenta de propietario a 390 px y lectura independiente de las dos imágenes de QR descargadas. En el piloto alojado se comprobaron también los permisos personales, el rechazo de escritura de fotos al garzón, dos copias de una imagen sintética en Storage, la renovación de sesión de dos perfiles, el cierre local, el rechazo de los tokens de renovación cerrados y el nuevo acceso con el mismo rol. El Excel de prueba y el reparto individual coincidieron para las seis personas ficticias.

## Límites y reversión

Estos controles no equivalen a restaurar Supabase Auth con MFA y sesiones, usar teléfonos físicos ni acreditar entregas a buzones. Antes de publicar los demás módulos hay que actualizar las pruebas, comprobar los dispositivos, resolver la configuración de prueba de pagos y revisar los avisos, consentimientos y proveedores. Los datos de contacto privados no forman parte de este repositorio.

Ante un fallo de interfaz, volver a la compilación anterior de Render y conservar la base. No guardar con un editor antiguo sobre cartas que ya contengan subcategorías. Revisar las escrituras posteriores antes de plantear una reversión de funciones. Mantener disponibles los enlaces ya publicados.
