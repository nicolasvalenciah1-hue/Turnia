# TURNIA — ENTREGA MAESTRA PARA WORK
Fecha: 9 diciembre de 2026.
Repositorio https://github.com/nicolasvalenciah1-hue/Turnia
PR en borrador #54 https://github.com/nicolasvalenciah1-hue/Turnia/pull/54
Rama feature/turnia-marketing. Trabajar sobre ella; no empezar desde cero.
Documentos: docs/marketing-work-handoff.md, docs/marketing-email-runbook.md, docs/marketing-commercial-model.md, docs/reservations-work-handoff.md.

## Objetivo
Integrar y perfeccionar Marketing, carta y Reservas dentro de Turnia existente sin romper turnos, propinas, áreas, trabajadores, membresías, Excel, invitaciones, soporte o autenticación. Avanzar por fases sin pedir aprobación intermedia para desarrollo y pruebas aisladas. La publicación de producción y activación de servicios con costos requieren aprobación explícita.

## Fase A — verificar fuente y respaldo
- Leer PR, ramas, migrations y docs. Consultar estado de CI del HEAD real y logs de errores. Las validaciones #312, #313, #328 terminaron success; #332/#333 estaban en curso al redactar. No asumir que el HEAD posterior pasa. Corregir errores y ejecutar npm ci + npm test. Ejecutar análisis TypeScript/Deno de todas las Edge, revisar claves publicables y CSP.
- Respaldar versión actualmente publicada, datos y configuración (sin revelar secretos); verificar procedimientos de restauración. No borrar ni editar datos reales.
- Crear staging aislado y credenciales sintéticas; usar fixtures sin PII. Aplicar en staging la cadena de migraciones en orden, incluyendo marketing foundation y reservations foundation. Verificar grants, RLS, aislamiento de tenant, permisos y advisors. Probar concurrencia con dos conexiones, locks, doble reserva/canje, ediciones, idempotencia, timezone Santiago, límites y fallos de red. La suite PGlite/jsdom no sustituye PostgreSQL real ni browsers.

## Fase B — cerrar brechas y UX
- Unificar navegación de Reservas (Agenda / Mesas / Calendario / Solicitudes / Espera / Configuración / Estadísticas) y Marketing; cuidar identidad Turnia, Safari iPhone, Android y escritorio. Probar roles reales y revocación; conservar funciones existentes.
- Verificar grupos automáticos, turnos, bloqueos, expiración y no-show. Crear mapa editable solo si aporta al piloto. Las solicitudes web no retienen mesa; confirmarlas únicamente tras revisión y disponibilidad. Verificar CAPTCHA y confirmación por correo, cancelaciones y cambio de fecha, reenvío y colas. Añadir manejo de rebotes, conciliación y retención; ningún dato de reserva se usa para promociones sin opt-in independiente y verificado.
- Marketing: revisar derechos de planes, cuotas y costos, confirmaciones, baja RFC8058, rebotes, permisos de canje y aprobación técnica de campañas/cupones. Resolver reenvío/re-suscripción, retención y política legal antes de habilitar.

## Fase C — Mercado Pago únicamente sandbox
- Usar cuenta vendedora y compradora de prueba autorizadas, credenciales server-only, nunca producción. Consultar documentación vigente: https://www.mercadopago.cl/developers/es/docs/checkout-pro-preferences/overview y https://www.mercadopago.cl/developers/es/docs/checkout-pro-preferences/payment-notifications .
- Probar el adaptador _shared/booking-mercadopago-sandbox.ts con transporte simulado y luego una cuenta de prueba confirmada. Distinguir ledger ficticio de transacciones de proveedor. Implementar hold por mesas, cotización inmutable, estados de preferencia y pago separados, expiry, webhook firmado + consulta API, verificación collector/ref/moneda/monto/live_mode, idempotencia y persistencia de evento, reembolso y conciliación. No confiar en redirecciones del cliente. Resolver late payments y liberar holds sin perder pagos. No usar un único comercio para todos los restaurantes sin diseño contractual y autorización.
- Facturación SaaS: revisar integración existente de membresías y Mercado Pago, no duplicar ni cambiar contratos; catálogo propuesto, prueba de 90 días y cuotas requieren aprobación antes de cobrar. No activar suscripciones reales.

## Fase D — servicios y piloto
- Configurar en staging Resend y Turnstile con claves de prueba/secretos dedicados, remitente autenticado, callbacks firmados, cron controlado, cuotas y alertas. Verificar env vars y verify_jwt en runbooks; hacer pruebas en buzón de prueba autorizado. No habilitar env flags en producción.
- Revisar política de datos personales, consentimiento, bajas, condiciones de reserva y devolución, no-show, privacidad/retención en Chile. No afirmar cumplimiento legal sin revisión.
- Pilotar reservas manuales y carta digital primero; luego solicitudes públicas y correos si aprobados. Cobros quedan off hasta validación de extremo a extremo y autorización de lanzamiento.
- Emitir informe de entrega con cada comando, evidencia, fallos corregidos, pendientes, capturas staging, estrategia de rollback, estado de flags y propuesta de publicación por fases. Solicitar autorización solo para migración/despliegue y activación en producción. Tras aprobación, desplegar backend antes de frontend, comprobar que Turnia original sigue operativa, probar cuentas sintéticas autorizadas, mantener cobros y envíos reales desactivados salvo autorización específica.

## Definición de terminado
No se considera listo comercialmente un módulo solo porque su código existe. Exigir CI final verde, auditoría staging, seguridad y permisos efectivos, flujos de prueba aprobados, respaldo y rollback ensayados. Si alguna integración externa falta, publicar solo funciones gratuitas/manuales que hayan sido verificadas, manteniendo las funciones externas cerradas. No prometer dinero ni reservas reales sin confirmación.
