# Turnia Marketing — correo de confirmación (preparación)
 
Estado: rama de desarrollo; NO desplegar o habilitar en producción antes de la auditoría. No hay cron, ni envío de campañas, ni habilitación de restaurantes. El adaptador Resend es una decisión provisional; no requiere contratar un plan ahora.
 
## Componentes
- Signup existente: Turnstile + solicitud de consentimiento; la transacción genera una cola.
- Worker: reclama una confirmación, emite dos tokens aleatorios de 256 bits, guarda solo hashes SHA-256, prepara email HTML/texto, invoca Resend con clave de idempotencia.
- Preferencias: enlaces con fragmento, acción POST explícita; confirmación válida 48 horas y baja disponible incluso con registro pausado. No se restaura una suscripción usando un enlace antiguo.
- Cola: queued / processing / accepted / failed / uncertain / skipped. Accepted indica aceptación por el proveedor, no llegada al buzón. Los resultados inciertos requieren conciliación; no hay reenvíos automáticos.
 
## Configuración posterior (solo servidor)
- TURNIA_MARKETING_ALLOWED_ORIGINS: orígenes exactos HTTPS, separados por coma.
- TURNIA_MARKETING_SITE_URL: origen HTTPS que aloja marketing-preferencias.html.
- TURNIA_MARKETING_WORKER_SECRET: secreto aleatorio de al menos 32 caracteres.
- TURNIA_MARKETING_RESEND_KEY y TURNIA_MARKETING_FROM: clave y remitente de dominio verificado.
- SUPABASE_URL y SUPABASE_SERVICE_ROLE_KEY: variables de servidor existentes. Nunca publicar en dist.
- TURNSTILE_SECRET_KEY: verificación de registro.
- TURNIA_MARKETING_MAIL_ENABLED y TURNIA_MARKETING_CONFIRMATION_READY: mantener ausentes o false.
 
En el despliegue de pruebas, configurar verify_jwt=false para las funciones signup y preferences, que no usan sesión Supabase; su seguridad es CAPTCHA/origen y token respectivamente. Para el worker, configurar la autenticación del invocador de servidor y la comprobación de x-turnia-worker-secret; no publicar el secreto. Revisar configuración real del proyecto antes de desplegar, no reemplazarla. Invocar inicialmente solo manualmente en un entorno aislado.
 
## Checklist para Work
1. Ejecutar npm ci, npm test y revisión Deno de las funciones; ejecutar migración en base de pruebas, no en producción. Revisar permisos y asesores.
2. Probar con contactos sintéticos: QR, consentimiento, confirmación, token vencido, baja tras pausa, doble clic, permiso entre restaurantes, concurrencia, errores de proveedor y timeout. Verificar que logs no guarden tokens, correos o secretos.
3. Revisar política de privacidad, remitente, pie de correo, DKIM/SPF/DMARC y tratamiento de datos. Usar un dominio verificado y un buzón de prueba aprobado antes de habilitar.
4. No activar el registro real hasta probar el flujo completo, soporte de reenvío/solicitud expirada y nueva suscripción con consentimiento explícito. Establecer límites, retención y supresión de datos. Conciliar estados inciertos con proveedor.
5. Pendiente: outbox promocional, ejecución periódica de reglas, controles de frecuencia, revalidación de suscripción inmediatamente antes de cada promoción, enlaces de baja en cada email, webhooks autenticados de entregas/rebotes/quejas, manejo de reintentos, estadísticas y cupones. Nunca equiparar aceptación con entrega.
