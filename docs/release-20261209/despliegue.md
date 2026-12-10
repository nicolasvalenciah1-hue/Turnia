# Preparación, publicación y reversión

## Antes de autorizar producción

- Confirmar HEAD exacto y CI completa verde; revisar diff y migraciones.
- Obtener staging distinto de `kfaolqnrqlypoyzkejlt`. Confirmar su costo/uso; verificar project_ref antes de cualquier mutación.
- Obtener respaldo cifrado de producción (base, objetos Storage, configuración, inventario de funciones). No guardar claves ni datos en GitHub. Restaurarlo en entorno autorizado y verificar integridad; para pruebas ordinarias utilizar datos sintéticos.
- Reconciliar ledger real; aplicar únicamente Marketing, Reservas, hardening, recuperación de consentimiento y revisión comercial pendientes, en ese orden, con servicios apagados. No reejecutar migraciones antiguas de carta/propinas.
- Ajustar el origen permitido de imágenes de carta en la base de staging: el validador SQL existente contiene el dominio productivo. El generador de frontend NO cambia SQL ni crea proyectos.
- Generar activos con TURNIA_STAGING_URL, TURNIA_STAGING_PUBLISHABLE_KEY y `npm run build:staging`. Servir `.staging-dist`, no `dist`. Verificar que Auth, Storage, RPC y Edge se dirijan a staging.
- Configurar Edge públicas con controles propios y gateway correcto; workers solo con secreto de servidor. Comprobar solicitudes a través del gateway real. No confiar en CORS como autenticación.
- Recorrido sintético completo, carreras, revocación, errores/timeout, foto real, correo a buzón autorizado y navegadores. Sandbox Mercado Pago separado; no usar credenciales live.
- Aprobar privacidad, identidad remitente, SPF/DKIM/DMARC, cuotas y términos. Plan de retención y derechos operativo.
- Presentar informe por módulo y solicitar autorización explícita para el SHA y los módulos concretos. Mantener #54 en borrador hasta entonces.

## Publicación escalonada tras autorización

Registrar conteos/huellas de tablas de propinas antes y después. Aplicar solo migraciones aprobadas, comprobar permisos y gates apagados. Desplegar primero funciones necesarias sin habilitar correo/pagos. Integrar frontend y comprobar que Render publica el SHA esperado. Verificar acceso de propietario, trabajador y visitante. Activar piloto solo para restaurante autorizado y comprobar métricas reales; detener ante aislamiento roto, datos alterados o duplicados.

## Reversión

Pausar captación/envíos/solicitudes nuevas antes de revertir UI. No desactivar bajas de marketing ni canales de gestión necesarios para clientes existentes. Volver al despliegue conocido de Render y comprobar assets. Conservar tablas nuevas y registros; no ejecutar DROP como rollback. Revertir funciones solo con migración revisada y compatible con datos posteriores. Para incidente de datos, restaurar a un proyecto aislado, comparar y aprobar recuperación; nunca sobrescribir producción sin autorización. Ensayar todo esto antes de publicar; aún no existe evidencia de restauración productiva ensayada.
