# Manuales operativos — versión de desarrollo

La [carta digital con filtros y tarjeta QR](evidence/carta-publicada-20261222.md) ya está publicada. Las nuevas pantallas de reservas y marketing permanecen en pruebas. Las funciones de preparación o simulación no envían correos ni procesan dinero por guardar un formulario.

## Propietario / administrador de restaurante

1. Iniciar sesión y verificar el restaurante seleccionado. No compartir cuentas; invitar trabajadores con su alcance necesario.
2. Registrar jornada y propinas; conciliar importes antes de cerrar. Consultar historial semanal y Excel. Los cierres históricos protegidos se consultan; no forzar edición con SQL.
3. Carta digital: crear categorías y productos, precios enteros CLP, fotos y disponibilidad. Guardar borrador, revisar, publicar y descargar QR. Cambiar precio o agotado requiere republicar; pausar conserva el enlace. Las fotografías subidas son públicas, incluso en borradores.
4. Marketing: revisar registros pendientes y confirmados; el visitante puede omitir el registro. Guardar campaña/fecha no acredita envío. En Campañas o Automatizaciones, pulsar Revisar para abrir la versión guardada. Comprobar asunto, texto, segmento, horario y condiciones; marcar la aceptación y aprobar. Cambiar el contenido exige otra revisión; cambiar descuento o anticipación de cumpleaños también retira la aprobación anterior. Se puede retirar una aprobación; los envíos en curso pueden completarse. Aceptado por proveedor no significa entregado ni leído.
5. Cupones: definir descuento, vigencia y condiciones; un código se canjea una vez. Registrar subtotal elegible real. Los canjes no son ventas atribuibles sin más evidencia.
6. Reservas: configurar salones, mesas, horarios, fechas especiales y bloqueos. Definir solo combinaciones físicamente posibles. Consultar disponibilidad y guardar: la confirmación se decide en servidor, no por una consulta previa. Registrar llegada/finalización, cancelación o no-show. Las solicitudes web no retienen mesa; comprobar comunicación de la decisión al cliente.
7. En errores de red, actualizar y comprobar el resultado antes de repetir acciones. No sustituir un registro fallido con una segunda reserva sin revisar la agenda.

## Trabajadores

Entrar con cuenta individual. El alcance personal limita la consulta a sus datos. El propietario debe conceder explícitamente el permiso de canje; este no permite consultar la base de contactos. Validar el cupón del restaurante correcto, registrar el subtotal elegible y confirmar una vez. Si ya está canjeado, vencido o revocado, no prometer el descuento. Utilizar soporte ante discrepancias; nunca pedir contraseñas de otros usuarios.

Recepción tiene un permiso específico en la rama de desarrollo, pendiente de validación alojada. No conceder rol administrador general como atajo; ver las instrucciones al final de este manual.

## Administración MUTAVIA GROUP

Mantener acceso de plataforma restringido y revisable. Revisar tickets sin exportar innecesariamente datos de clientes. Registrar restaurante, versión, hora y resultado en incidencias, sin claves ni tokens. No activar correo por restaurar una base; revisar interruptores, secretos, identidad remitente y presupuesto.

Vigilar colas fallidas e inciertas: conciliar con el proveedor antes de reintentar. Procesar bajas inmediatamente y separar avisos transaccionales. Atender solicitudes de derechos verificando identidad proporcionalmente. No interpretar métricas de canjes como ingresos cobrados. Cobros, renovaciones y garantías reales permanecen desactivados. El panel integral de negocio aún está pendiente; no se anuncian capacidades inexistentes.

## Cliente que necesita confirmar o volver a suscribirse

Puede volver al club opcional de la carta y enviar una solicitud con consentimiento. Si el enlace anterior sigue vigente, debe usarlo; no se envían duplicados por repetir el formulario. Un enlace vencido o una entrega fallida pueden recuperarse dentro de los límites indicados en la auditoría. Tras una baja, la nueva inscripción solo queda activa al confirmar el nuevo correo. Los enlaces anteriores de cancelación continúan funcionando. Un rebote o queja del proveedor requiere revisión operativa; el formulario no elimina esa protección.

## Consulta de correos de Reservas (incorporación del 14 de diciembre)

En Reservas, selecciona el día y abre «Correos de reservas». Revisa el nombre, tipo de mensaje, versión y resultado. «Versión anterior» identifica mensajes anteriores al último cambio de la reserva. Los horarios corresponden a Chile continental. El panel reúne las solicitudes web verificadas de ese día, con un máximo de cien mensajes recientes, y no incluye correos automáticos de reservas manuales.

«Aceptado por el proveedor» no garantiza que el cliente haya recibido o leído el mensaje. Ante un resultado por comprobar, revisa el envío antes de contactar al cliente para evitar comunicaciones duplicadas. El panel no reenvía mensajes. «Actualizar» vuelve a consultar el estado. Si aparece un error, la agenda puede seguir utilizándose, pero el estado de correo no está disponible.

La activación local de correos requiere también el servicio de envío configurado. Esta incorporación aún necesita validación alojada y en dispositivos antes de publicarse.

## Organizar subcategorías de la carta

En Carta digital, pulsa «+ Subcategoría» dentro de una categoría y escribe su nombre. Por ejemplo, en Bebidas crea Cafés, Jugos y Cócteles. En cada producto usa «Subcategoría del producto» para asignarlo, o elige «Sin subcategoría». Las flechas del grupo cambian su orden. Los productos sin grupo aparecen primero y los grupos vacíos no se muestran a los visitantes.

«Quitar subcategoría» conserva sus productos sin grupo. Guarda el borrador y revisa la vista previa. Publica cuando esté listo: el QR sigue siendo el mismo. Esta ampliación está en desarrollo y aún no está disponible en la aplicación publicada.

## Mover un producto a otra categoría

Si tienes al menos dos categorías, cada producto muestra «Mover a otra categoría». Elige el destino y pulsa «Mover producto». Se conservan precio, foto, descripción y disponibilidad, y queda al final de la categoría elegida, sin subcategoría. Si corresponde, asígnale una del nuevo grupo. Las categorías ocultas están señaladas.

Revisa la vista previa, guarda el borrador y publica cuando quieras mostrar el cambio a los clientes. No necesitas imprimir otro QR. Para descartar cambios aún sin guardar, usa «Recargar versión guardada» teniendo en cuenta que también descarta las demás ediciones pendientes. Función incorporada a la rama de desarrollo el 15 de diciembre, todavía sin publicar.

## Autorizar personal de recepción

Como propietario, abre Accesos y ajustes → Permisos de recepción. El colaborador debe tener una cuenta confirmada de consulta, acceso vigente y vínculo con un trabajador activo del restaurante. Pulsa «Autorizar recepción» y confirma que podrá consultar nombres y contactos de las reservas. No cambia sus permisos de propinas ni le concede administración general. «Retirar recepción» revoca esta autorización.

El trabajador puede pulsar «Actualizar permiso» en Accesos y ajustes y abrir Reservas. Puede atender la agenda, registrar reservas y llegadas, actualizar estados, revisar correos, aceptar/rechazar solicitudes verificadas y gestionar espera. El plano es de consulta. Horarios, configuración de sala, indicadores administrativos y garantías permanecen reservados a administración. Los datos de reserva no se utilizan para promociones ni se copian a Marketing.

Al retirar el vínculo, desactivar al trabajador o cambiar su rol se elimina la autorización. Para devolverla, el propietario debe concederla nuevamente. Un cambio de propietario también exige nuevas autorizaciones. La actualización de la pantalla requiere una nueva consulta; cada operación del servidor verifica el permiso vigente. Esta función aún no está publicada.

Recepción puede consultar desde ayer en hora de Chile continental para terminar los turnos que cruzan medianoche. El historial anterior queda para administración. El plano permite revisar los horarios de las mesas y los bloqueos sin mostrar sus motivos. Si aparece un aviso de que no se pudieron consultar las solicitudes, pulsa «Actualizar» para comprobarlas antes de asumir que no hay solicitudes nuevas.

### Consultar mesas desde el teléfono

En Reservas, abre **Plano de mesas** y elige un salón. En teléfonos de hasta 700 píxeles de ancho, recepción empieza en **Lista**. Toca una mesa para consultar su capacidad, las reservas activas y los bloqueos de la fecha. Puedes alternar entre **Lista** y **Plano** sin cambiar la distribución. Al cambiar de vista se desmarca la mesa seleccionada. Para mover una mesa, el administrador debe abrir el plano y elegirla de nuevo. Una mesa sin reservas visibles no garantiza disponibilidad.

### Recorrido del cliente desde el QR

Si el restaurante tiene el club habilitado, **Continuar sin registrarme** aparece antes de pedir datos. El cliente puede abrir el club de nuevo si cambia de opinión. Cuando el restaurante habilita las solicitudes web, **Solicitar una reserva** aparece al comienzo de la carta.

Al buscar horarios, comprueba la fecha y la cantidad de personas. Si cambias cualquiera de las dos, vuelve a buscar. Para solicitar una mesa se requiere aceptar el aviso de privacidad de la reserva. Esa solicitud no inscribe al cliente en promociones. Después de enviarla, verifica el correo y espera que el restaurante confirme.

En la versión en revisión, al recargar la carta revisa que la casilla de promociones esté vacía. Para participar, marca la casilla del restaurante de forma voluntaria. Si prefieres consultar la carta sin entregar datos, pulsa **Continuar sin registrarme**. Si vuelves a buscar horarios para una reserva, lee y acepta de nuevo su aviso de privacidad antes de enviar la solicitud.

## MUTAVIA GROUP · Consultar el consumo de correo

En la versión en desarrollo, abre **Notificaciones → Correo de Reservas y Marketing** con la cuenta propietaria autorizada. Pulsa **Actualizar consumo** para ver el total de intentos en las últimas 24 horas, los últimos 31 días y el subconjunto de promociones de las últimas 24 horas. Las promociones ya están incluidas en el total.

A partir del 80 % aparece una alerta al consultar el panel. Si se alcanza el límite, el trabajo espera en cola mientras siga vigente. El administrador técnico puede reservar parte de la capacidad para los avisos de Reservas. Sin límites configurados, ambos canales permanecen en pausa. Un error al consultar no equivale a consumo cero. Para comprobar entregas hay que revisar eventos del proveedor. El resumen excluye soporte, invitaciones y correos de acceso.

## Pruebas y membresías de restaurantes · rama de desarrollo

**Para MUTAVIA GROUP.** La cuenta propietaria habilitada para Notificaciones puede abrir Panel de propietario → Membresías de restaurantes. Revisa locales activos, cuentas únicas con acceso activo a esos locales, pruebas vigentes en locales activos, vencimientos en siete días y tickets abiertos en todos los restaurantes. Los equipos independientes quedan fuera de estas cifras. El buscador admite nombres con o sin tilde. El filtro cambia la lista y mantiene los totales globales. Pulsa Historial en un restaurante para consultar sus períodos y renovaciones. Pulsa Actualizar membresías para volver a consultar. El estado del local es independiente del plazo de la membresía. Un pago registrado requiere conciliación antes de contarlo como ingreso.

Para un nuevo propietario autorizado para el piloto, elige Autorizar un cliente → Propietario de restaurante → Prueba gratuita · 90 días. Comprueba el correo antes de generar la invitación. La opción habitual de 90 días conserva el precio y el estado anteriores. Si el correo falla, utiliza Reenviar correo en la misma invitación. Una invitación sin usar vence a los siete días. Si no recuerdas si la generaste, revisa Invitaciones y su estado antes de repetir la operación.

**Para el restaurante invitado.** Verifica el correo, revisa la oferta gratuita antes de aceptar el código y completa el alta de tu restaurante. La prueba dura 90 días desde su creación. Puedes ver el vencimiento en Accesos y ajustes. No se pide tarjeta y no hay renovación automática. Para continuar después de la prueba, contacta al propietario de Turnia. El piloto no habilita por sí solo captación ni envíos. Si Marketing está habilitado por separado, en su panel puedes revisar los límites y sus avisos de consumo. Vuelve a consultar con Actualizar.

## Consultar una renovación o un cambio de plan

El propietario de un restaurante activo puede abrir **Accesos y ajustes → Solicitudes de membresía**. Verifica el nombre del restaurante, elige Renovación, Esencial, Crecimiento o Pro y confirma el envío. Solo se admite una consulta abierta por propietario y restaurante. Para corregirla, retírala y envía otra. Si la conexión se corta, pulsa Actualizar antes de repetir. Puedes consultar las respuestas y las últimas cinco solicitudes cerradas en esta misma sección.

En **Panel de propietario → Solicitudes de membresía**, la cuenta privada designada de MUTAVIA ve las consultas abiertas, primero las más antiguas, y las últimas veinte cerradas. Marca una consulta en revisión o escribe y confirma una respuesta. Confirma el nombre del local antes de responder. Evita datos bancarios o personales en el texto. El borrador no se guarda al cerrar sesión o salir de la pantalla.

La respuesta cierra la consulta. El contrato, el vencimiento y los permisos del plan se mantienen. La aplicación no envía correos ni cobra por este trámite.

## Novedades en revisión · 17 de diciembre de 2026

### Propietario del restaurante

En el apartado de acceso verifica el nombre del local y la vigencia de su membresía. Elige la consulta de plan, revisa el resumen y envíala una vez. Puedes actualizar la bandeja, leer la respuesta o retirar una solicitud abierta. Retirar la consulta mantiene el contrato. Si el resultado queda incierto, actualiza antes de repetir.

Solo para pruebas autorizadas, una propuesta muestra el plan, los límites de contactos y correos, las reglas recurrentes y la vigencia. En una prueba activa el cambio conserva el vencimiento. Una renovación de evaluación requiere una prueba vencida con un nivel elegible y extiende el acceso 30 días desde la aceptación. Verifica los límites y el local antes de aceptar. No se pedirá tarjeta. La aceptación no enciende campañas ni publica formularios.

### Personal y atención al cliente

En la carta usa **Solo disponibles** para excluir agotados y **Limpiar filtros** para recuperar la carta completa. Se puede continuar sin registrar datos. Si la política o el local cambian, el cliente debe revisar la autorización nueva. El personal nunca debe marcarla en su nombre.

Al solicitar una mesa revisa personas, fecha, hora local y duración cuando esté disponible. Un cambio de fecha o de personas exige buscar de nuevo. La recepción de la solicitud y su verificación por correo no garantizan mesa. Antes de anunciar una reserva, comprueba el estado confirmado en la agenda. Si hubo un corte, revisa el correo y la agenda antes de duplicar la gestión.

### Responsable autorizado de MUTAVIA

Actualiza el bloque de operación para consultar cartas publicadas, incidencias y solicitudes de plan abiertas. Las filas de reservas, club, promociones y soporte cuentan mensajes en espera, fallidos o sin confirmación. El guion indica un dato no disponible. Un fallo de consulta no equivale a cero. Si hay envíos inciertos, contrasta el evento con el proveedor antes de reintentar. Filtra las incidencias en soporte y conserva el seguimiento en el ticket.

Para una propuesta de evaluación comprueba el local y los límites. El botón aparece solo cuando el servidor devuelve condiciones elegibles. El propietario debe aceptarlas por separado. Para cualquier cliente real, responde la consulta por la bandeja y conserva sus condiciones actuales. No solicites datos bancarios.
