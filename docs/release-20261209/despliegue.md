# Preparación, publicación y reversión

Ver [el ensayo de recuperación y el manifiesto del 15 de diciembre](preparacion-20261215.md).

## Antes de autorizar producción

- Confirmar HEAD exacto y CI completa verde; revisar diff y migraciones.
- Obtener staging distinto de `kfaolqnrqlypoyzkejlt`. Confirmar su costo/uso; verificar project_ref antes de cualquier mutación.
- Obtener respaldo cifrado de producción (base, objetos Storage, configuración, inventario de funciones). No guardar claves ni datos en GitHub. Restaurarlo en entorno autorizado y verificar integridad; para pruebas ordinarias utilizar datos sintéticos.
- Reconciliar las migraciones ya instaladas con sus definiciones. Revisar en orden las pendientes de Marketing, Reservas, refuerzo de permisos, recuperación de consentimiento, revisión comercial, plano, cuotas de correo, notificaciones de reservas, subcategorías y recepción. Mantener los servicios externos apagados. No reejecutar migraciones antiguas de carta/propinas.
- Ajustar el origen permitido de imágenes de carta en la base de staging: el validador SQL existente contiene el dominio productivo. Generar el SQL de QA con `node scripts/staging/schema.cjs` fuera de dist. La plantilla no debe aplicarse directamente.
- Generar activos con TURNIA_STAGING_URL, TURNIA_STAGING_PUBLISHABLE_KEY y `npm run build:staging`. Servir `.staging-dist`, no `dist`. Verificar que Auth, Storage, RPC y Edge se dirijan a staging.
- Configurar Edge públicas con controles propios y gateway correcto; workers solo con secreto de servidor. Comprobar solicitudes a través del gateway real. No confiar en CORS como autenticación.
- Recorrido sintético completo, carreras, revocación, errores/timeout, foto real, correo a buzón autorizado y navegadores. Sandbox Mercado Pago separado; no usar credenciales live.
- Aprobar privacidad, identidad remitente, SPF/DKIM/DMARC, cuotas y términos. Plan de retención y derechos operativo.
- Presentar informe por módulo y solicitar autorización explícita para el SHA y los módulos concretos. Mantener #54 en borrador hasta entonces.

## Publicación escalonada tras autorización

Registrar conteos/huellas de tablas de propinas antes y después. Aplicar solo migraciones aprobadas, comprobar permisos y gates apagados. Desplegar primero funciones necesarias sin habilitar correo/pagos. Integrar frontend y comprobar que Render publica el SHA esperado. Verificar acceso de propietario, trabajador y visitante. Activar piloto solo para restaurante autorizado y comprobar métricas reales; detener ante aislamiento roto, datos alterados o duplicados.

## Reversión

Pausar captación/envíos/solicitudes nuevas antes de revertir UI. No desactivar bajas de marketing ni canales de gestión necesarios para clientes existentes. Volver al despliegue conocido de Render y comprobar assets. Conservar tablas nuevas y registros; no ejecutar DROP como rollback. Revertir funciones solo con migración revisada y compatible con datos posteriores. Para incidente de datos, restaurar a un proyecto aislado, comparar y aprobar recuperación; nunca sobrescribir producción sin autorización. Ensayar todo esto antes de publicar; la recuperación lógica local ya se ensayó. La recuperación gestionada sigue pendiente.

## Recepción y cambios del 14 y 15 de diciembre

Comprobar en un entorno aislado el orden de las migraciones adicionales `20261214043000_booking_floor.sql`, `20261214051000_marketing_dispatch.sql`, `20261214130000_booking_notifications.sql`, `20261214140000_menu_subcategories.sql` y `20261215150000_booking_reception.sql`. Confirmar el estado real de cada una antes de aplicarla. El último cambio requiere los anteriores, especialmente la consulta de correos y los controles de reservas. Verificar que no haya autorizaciones de recepción iniciales y que el propietario solo pueda autorizar cuentas elegibles de su restaurante. Validar con dos cuentas de prueba la concesión, revocación y caducidad de acceso al desvincular a un trabajador.

Para retirar recepción antes de volver al cliente anterior, revocar las autorizaciones concedidas, comprobar la denegación desde el servidor y conservar la auditoría. Recuperar una versión anterior del cliente por sí sola deja activos los permisos en la base. Conservar el validador compatible con subcategorías para evitar pérdida de grupos al editar. La publicación permanece pendiente de aprobación y del respaldo verificable.
