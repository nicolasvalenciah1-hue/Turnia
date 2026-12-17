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

## Fase 8 — motor promocional (código pendiente de pruebas)
- Se añade un outbox privado y un worker independiente `turnia-marketing-promo-worker`. No se ha creado un cron ni se han desplegado funciones.
- Mantener `TURNIA_MARKETING_PROMOTIONS_ENABLED` ausente o false, además de los interruptores anteriores. No activar datos reales.
- La habilitación por restaurante requiere promotions_enabled, promotions_start_at y una aprobación explícita de la revisión vigente de cada campaña o regla en turnia_marketing_approvals. Solo personal técnico autorizado debe configurar estas puertas tras revisar cada contenido; no aprobar automáticamente borradores existentes. Cambiar contenido invalida la revisión aprobada.
- El invocador de servidor autenticado por secreto debe proporcionar restaurant_id. El worker prepara hasta 500 registros y procesa uno por invocación. Diseñar posteriormente una cadencia de ejecución y límites globales del proveedor; no invocar indefinidamente sin control.
- Reglas: bienvenida tras confirmación, cumpleaños con anticipación configurada, Happy Hour y promoción semanal en Chile continental, campañas por fecha y audiencia. No se recuperan eventos anteriores a aprobación/habilitación; caducidad de la cola 24 horas. Un evento por destinatario; máximo un intento promocional potencialmente enviado por 24 horas y tres en siete días, por restaurante. La baja se revalida inmediatamente antes de llamar al proveedor; no puede retirarse un correo ya en tránsito.
- Cada promoción incluye un enlace de baja nuevo. Los códigos de cupones NO se emiten ni insertan automáticamente aún; el texto de una campaña no debe prometer un cupón inexistente. Los descuentos estructurados del editor aún no se trasladan a la plantilla.
- En el entorno de prueba validar SQL y Deno, concurrencia, cambio de versión/pausa, DST y 29 de febrero, expiración, límites y errores de proveedor. Pendientes: reintentos seguros tras fallos definitivos, conciliación, webhooks autenticados de rebote/queja/entrega, baja de un clic según requisitos del proveedor, supresión de destinatarios, retención y cuotas, identidad del remitente y cumplimiento. No hay medición de entregas ni conversiones atribuidas.

## Fase 9 — entregabilidad (sin despliegue)
- Endpoint `turnia-marketing-delivery-webhook`: configurar `verify_jwt=false` solo para este webhook autenticado por firma. Secreto de Resend `TURNIA_MARKETING_WEBHOOK_SECRET` (whsec_), exclusivamente en servidor. Verifica HMAC SHA-256 de bytes originales, marca temporal con tolerancia de 5 min e identificador Svix. No guarda el payload ni destinatarios de la petición.
- Suscribirse solo a email.delivered, email.delivery_delayed, email.bounced, email.complained, email.failed y email.suppressed. Asociar por ID de proveedor devuelto al worker; si aún no existe una coincidencia única, devuelve 503 para reintento. Conciliar manualmente los casos persistentes, incluidos envíos inciertos. Usar webhook dedicado al tráfico de Turnia para evitar reintentos por otros productos.
- Eventos deduplicados por ID. Rebotes, quejas y supresión bloquean nuevos intentos de confirmación/promoción del contacto en ese restaurante; no se registran como bajas voluntarias. Revisar el procedimiento de remediación y retención antes de lanzar.
- Estadísticas de promociones por versión de campaña/regla y fecha prevista, distinguiendo aceptación, entrega al servidor de correo, rebote y queja. Una entrega puede ser seguida de una queja; no sumar categorías como mutuamente excluyentes. Sin píxeles de apertura ni seguimiento de clics.
- Conversión atribuida: pendiente de emisión automática de cupones asociados al envío. No atribuir canjes actuales a campañas. Probar firmas válidas/alteradas/caducadas, reenvíos y concurrencia, orden invertido de eventos, recibo previo a respuesta de proveedor y bloqueo antes de envío. No se ha configurado ni desplegado el webhook, no se han ejecutado pruebas.

## Fase 10 — integración de cupones y atribución (pendiente de pruebas)
- Mantener automatic_coupons_enabled=false y los interruptores de envío y emisión apagados. Para cada versión aprobada, el personal técnico configura coupon_discount, coupon_valid_days y coupon_terms juntos. En cumpleaños y campañas con porcentaje estructurado debe coincidir con el porcentaje configurado; si falta aprobación, la preparación se bloquea. No activar ofertas históricas por defecto.
- Worker usa turnia_promo_prepare_coupon, crea el cupón y token de baja en una transacción, enlaza el cupón con el envío y guarda solo hash del código. El código se muestra en el correo con condiciones y vencimiento en hora de Chile. Un solo cupón por destinatario y ocurrencia; namespace auto reservado. No usar el RPC de preparación anterior para envíos nuevos.
- Cupón automático canjeable tras aceptación del proveedor o resultado incierto con preparación registrada; si el envío falla definitivamente o se omite, no es canjeable. Mantener el permiso de canje limitado a administradores hasta diseñar autorización separada de garzones.
- El panel informa cohortes de emisión, canjes posteriores y subtotales elegibles declarados, separados de cupones manuales. La asociación del código con correo no prueba causalidad ni ventas incrementales. No hay integración con POS ni contabilidad.
- Auditoría: probar descuentos discrepantes, aprobación ausente, doble preparación, envíos fallidos/ambiguos, vencimiento, separación de tenants, canje concurrente y métricas. Revisar condiciones comerciales, revocación, eliminación de datos, resolución de errores y cuotas. La configuración de condiciones y aprobación sigue siendo técnica, pendiente de interfaz administrativa. No desplegar ni enviar correos reales antes de pruebas.

## Actualización del 14 de diciembre de 2026. Control de salida de Marketing

Esta sección actualiza las fases históricas. No activa envíos ni instala un programador. Los dos procesos de Marketing comparten un presupuesto. Reservas, invitaciones y soporte quedan fuera del contador. Si comparten proveedor, reservar capacidad para ellos antes de configurar límites. No asumir cuotas, tarifas ni capacidad disponible.

1. En entorno aislado, con envíos e invocadores detenidos, aplicar 20261214051000_marketing_dispatch.sql después de las migraciones de consentimiento y revisión. Actualizar juntos los procesos de confirmación y de promociones antes de reanudarlos. Verificar que no quedan intentos en curso sin conciliar. La migración no reconstruye consumo anterior.
2. La tabla privada turnia_mail_budget empieza vacía. Solo el operador de base de datos debe configurar su única fila después de verificar el presupuesto disponible. per_minute, per_day y per_31_days son máximos compartidos en ventanas móviles de 60 segundos, 24 horas y 744 horas. promo_per_day limita solo promociones y admite cero para detenerlas. Dimensionar según el consumo previo, las otras aplicaciones y el volumen de confirmaciones. La reserva de cuota limita intentos reclamados, no garantiza velocidad de entrega, facturación o ritmo exacto de llamadas HTTP.
3. Sin configuración, el proceso responde deferred=true y reason=not_configured. Al agotar una ventana responde deferred=true y reason=budget. En ambos casos processed=0, sin reclamar el mensaje ni contactar al proveedor. El invocador debe esperar antes de consultar de nuevo. Evitar bucles de reintento. Los mensajes conservan sus plazos anteriores y pueden vencer. Cada intento reclamado consume una plaza aunque después falle o se cancele. Los registros de cupo solo contienen hora y tipo. La siguiente consulta con presupuesto configurado limpia los de más de 31 días.
4. El panel de Automatizaciones distingue el permiso comercial, la aprobación vigente, la pausa por cupones, la habilitación del local y la existencia del presupuesto. El conteo de contactos requiere confirmación, consentimiento vigente y ausencia de bloqueo. La previsión descuenta ocurrencias ya registradas y los intentos recientes que impiden otra promoción en la fecha prevista. No anticipa futuras bajas, futuras confirmaciones, competencia entre promociones o entregas. El estado de la configuración no acredita que un correo haya salido.
5. Para detener el servicio, deshabilitar los interruptores de servidor y detener las invocaciones. Para revertir la interfaz se puede recuperar el cliente anterior. Mantener los procesos compatibles con deferred o detenerlos. No retirar el control de cuota ni borrar colas para volver a la versión anterior.

Pruebas reproducibles con npm test, npm run test:postgres, npm run check:edge y npm run test:edge-runtime. Los dobles de proveedor no acreditan entregabilidad real. Antes de habilitar se requiere verificar el remitente y los enlaces, el programador y su frecuencia, los límites efectivos y la recepción en un buzón autorizado. Nunca usar contactos reales en las pruebas.

## Respuestas sin identificador válido

Los procesos de confirmación, promociones y reservas solo registran aceptación si la respuesta satisfactoria contiene un identificador de 1 a 200 caracteres sin espacios ni caracteres de control ASCII. Una respuesta satisfactoria sin ese dato deja el envío en estado incierto. Revisar el intento en el proveedor antes de decidir cualquier reenvío. Un evento firmado con identificador de correo inválido se rechaza antes de registrar la entrega. El uso de Resend por invitaciones no verifica el remitente ni la configuración de los demás módulos.

## Control conjunto de Reservas y Marketing del 17 de diciembre

La migración 20261216220000_shared_mail_budget.sql extiende el presupuesto anterior a los tres procesos. Revoca el acceso de servicio a la función antigua de Reservas y conserva los argumentos de la función pública. El control bloquea la fila de presupuesto antes de reclamar un trabajo. Cada intento consume un cupo aunque la preparación posterior se descarte o el resultado sea incierto. Una cola vacía y un trabajo omitido antes de asignar intento no lo consumen.

- Sin fila de configuración, los procesos devuelven deferred con motivo not_configured. Al alcanzar un límite, devuelven budget y mantienen el trabajo en cola. El programador debe espaciar las comprobaciones y respetar la caducidad de los mensajes.
- per_second limita la adjudicación en una ventana de un segundo. El valor inicial de cinco es una decisión conservadora de la aplicación y se puede ajustar. El ritmo de llamadas externas también depende de la duración de la preparación.
- booking_reserve_day y booking_reserve_31_days protegen capacidad de las últimas 24 y 744 horas. Se inicia en cero para ambas. Por ejemplo, con tope 80 y reserva 20, Marketing puede utilizar 60 intentos y Reservas puede usar el resto hasta el tope global. Configurar tras valorar la demanda real de cada canal.
- El presupuesto excluye otros usos de la cuenta, en particular soporte y avisos complementarios de invitación. Dejar margen para esos usos y contrastar con el panel de Resend. Las ventanas móviles de Turnia y el ciclo del proveedor son conceptos distintos.
- El resumen privado solo permite consulta a la cuenta individual autorizada para Notificaciones. No ofrece acciones de envío, contratación ni modificación de límites. Las alertas al 80 % se calculan al abrir o actualizar el panel.
