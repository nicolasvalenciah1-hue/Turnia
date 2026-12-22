# TURNIA — Entrega maestra para Work
9 diciembre 2026 · MUTAVIA GROUP · Nicolás Valencia

## Fuente única de trabajo
Repositorio https://github.com/nicolasvalenciah1-hue/Turnia
Rama feature/turnia-marketing · PR borrador #54 https://github.com/nicolasvalenciah1-hue/Turnia/pull/54
Trabaja sobre el HEAD existente, no reconstruyas la app ni crees una app paralela. No fusiones, despliegues, cobres ni envíes correos reales hasta aprobar criterios de salida. Conservar turnos, propinas, historial, trabajadores, permisos, invitaciones, soporte, carta digital y membresías actuales. No aplicar SQL de borrador a producción ni reescribir migraciones ya aplicadas.

## Documentación
- docs/marketing-work-handoff.md: auditoría y estado Marketing.
- docs/marketing-email-runbook.md: variables, proveedores, operación y puertas de seguridad.
- docs/marketing-commercial-model.md: propuesta no definitiva de precios y derechos.
- docs/reservations-work-handoff.md: fases, reservas, pruebas y bloqueantes, prevalece la sección final actualizada.
- Migraciones nuevas en supabase/migrations: 20261209040000_turnia_marketing_foundation.sql y 20261209050000_turnia_reservations_foundation.sql. Verificar el ledger efectivo y ordenar dependencias, no aplicar directamente a producción.
- npm test: suite de sintaxis, regresiones, PGlite, jsdom y manejadores con servicios simulados.

## Estado verificado
CI #328 (48316013211) y #329 (48316123011) terminaron success. Los runs #321, #324, #327 detectaron permiso de schema al pedir el enlace de reserva; corregido sin otorgar acceso anónimo a propina_private. Cambios posteriores a #329 (incluido reenvío de verificación y pruebas adicionales) necesitan verificación del HEAD. No sustituir una prueba real por una afirmación de éxito.

## Orden de trabajo en Work, sin pedir permiso por cada fase
1. Inventario y respaldo: identificar HEAD, base de datos y migraciones aplicadas, servicio Render y configuración. Revisar PR, diff completo, compatibilidad con main y riesgos. Guardar respaldo verificable y plan de restauración. No compartir claves ni datos de clientes.
2. Staging aislado: proyecto y origen de prueba inequívocamente separados, datos sintéticos, ajustar TODAS las URLs y claves públicas hardcodeadas en el frontend generado para apuntar a staging. Mantener credenciales privadas solo en servidor. Comprobar versión y comandos vigentes de Supabase CLI (v3 cambió confirmaciones de operaciones alojadas); no ejecutar cambios contra producción. Usar npm ci y npm test, revisión TypeScript/Deno de Edge y PostgreSQL real, migraciones desde una base representativa sin datos personales, db advisors. Corregir fallos, repetir pruebas, adjuntar resultados.
3. Seguridad: revisar grants, RLS, esquemas no expuestos, search_path y security definer, autorización por usuario/restaurante, aislamiento de invitados, permisos de garzones, revocación, CAPTCHA, límites, idempotencia, concurrencia con dos sesiones y cambio de local/sesión. No exponer service_role. Verificar claves públicas, CORS y verify_jwt de funciones; las públicas requieren sus propios controles y las de trabajadores un secreto independiente.
4. UX: unificar Turnia en móvil y escritorio sin alterar navegación original; probar Safari iPhone y Android, contraste, foco, fechas y horarios Chile, formulario QR, agenda, calendario, salones y combinaciones, espera, estados, edición, cancelación y estadísticas; evitar perder formularios o mostrar información obsoleta. Los mapas arrastrables son mejora no implementada. No simular resultados reales.
5. Marketing: preparar piloto con consentimiento separado, opt-out de un clic, webhook firmado, supresión, límites globales, campañas, aprobación por revisión, cupones y canjes, estadísticas; verificar renovación/reenvío de consentimiento, derechos de datos, retención y cumplimiento legal. Pruebas con proveedor simulado y luego buzones de prueba autorizados. Revisar identidad remitente, DKIM, SPF y DMARC, y costo real de Resend. Planes y facturación todavía desactivados.
6. Reservas: probar horarios, fechas especiales, bloqueos, cruces, asignación automática solo para combinaciones autorizadas, reserva manual y solicitudes públicas con correo verificado, recordatorios, edición que reemplaza mensajes anteriores, cancelación, reenvío limitado, lista de espera y CTA de carta/marketing. No copiar contactos a Marketing; consentimiento aparte. Configurar workers con puertas de seguridad y cron en staging, límites, reintentos solo definitivos, conciliación y recuperación de envíos inciertos.
7. Garantías: ledger e interfaz son simulador; adaptador Mercado Pago es aislado y con transporte ficticio. No afirmar integración operativa. Crear flujo completo en sandbox con vendedor/comprador de prueba, documentación vigente y control por restaurante. Implementar hold de mesas con expiración, cotización y política inmutable, referencia/preferencia/pago asociados, verificación de notificación firmada y consulta a API (moneda, monto, comercio, modo, referencia), manejo de pago tardío y duplicado, conciliación, devolución efectiva, expiración y cancelación financiera. Determinar quién recauda por local. Nunca confirmar pago con datos del navegador. Mantener constraint de live_enabled=false hasta una auditoría posterior y autorización expresa.
8. Revisión comercial y legal: confirmar precios, límites y derechos, condición de los 90 días, condiciones de cancelación/reembolso, política de privacidad, términos de uso, roles y retención. No contratar servicios, crear cargos, cambiar precios o activar suscripciones sin aprobación del propietario.
9. Entrega de auditoría: informe con HEAD auditado, comandos ejecutados, resultados reproducibles, hallazgos corregidos, riesgos residuales, capturas de staging y plan de rollback. Separar "implementado", "probado con simulación", "probado en staging" y "listo para activar". Si falla algo esencial, dejarlo desactivado; avanzar en otras tareas en lugar de detenerse por fases. 
10. Publicación controlada: tras aprobación de Nicolás, primero módulos internos sin correo/pagos públicos, prueba de humo de propinas y carta, piloto autorizado en un restaurante, seguimiento de incidencias. Luego activar solicitudes públicas y notificaciones solo tras sus propios criterios de salida. Pagos y suscripciones reales quedan bloqueados hasta integración financiera y revisión completa. 

## Criterios de salida indispensables
- HEAD actual con CI verde, pruebas PostgreSQL real, Deno y regresión; sin acceso cruzado, doble reserva, fuga de secretos ni pérdida de datos.
- Staging no toca base productiva; reversión ensayada; funciones y flags inicialmente apagados.
- Consentimientos, solicitudes, reservas, correos, cupones y pagos no se confunden entre módulos. Estadísticas no atribuyen ventas ni ocupación real sin datos.
- El piloto se acepta explícitamente. No habilitar reservas públicas si no hay comunicación y verificación confiables. No habilitar garantías con simulación, ni facturación sin reconciliación.
- Registrar cualquier decisión no acordada y pedir autorización solo para decisiones irreversibles, costos, cuentas externas, datos reales y publicación.

## Actualización del 14 de diciembre de 2026

Esta sección actualiza los puntos anteriores. La rama incorpora agenda con filtros, plano de mesas por casillas (no arrastre), controles compartidos de consumo de Marketing y estado de correos de Reservas. El plano y el panel de correos están implementados en la aplicación existente y probados localmente, incluido PostgreSQL nativo. Consultar las últimas secciones de los documentos de traspaso para migraciones, límites y reversión. La validación alojada anterior no incluye estas incorporaciones. El entorno temporal sigue detenido, el PR sigue en borrador y publicar requiere verificar los criterios de salida. No confundir estados aceptados por el proveedor con entrega al destinatario.

La carta digital incorpora subcategorías opcionales, asignación y orden de productos, búsqueda por grupo y eliminación de grupos conservando productos. La migración 20261214140000_menu_subcategories.sql no reescribe cartas existentes. Ver docs/carta-digital-20261127.md para compatibilidad, pruebas y reversión. Pendiente validación alojada de esta ampliación.

## Recepción, 15 de diciembre de 2026

Permiso operativo delegado por el propietario a trabajadores vinculados y confirmados, sin cambiar su rol ni sus permisos de otros módulos. Agenda, reservas, solicitudes, espera y consulta de correos/plano; configuración y métricas siguen reservadas a administración. Ver docs/reservations-work-handoff.md para matriz de permisos, migración 20261215150000_booking_reception.sql, auditoría, pruebas y reversión. Implementado y probado localmente; validar con Supabase Auth alojado y dispositivos antes de publicar.

## Carta y reservas en móvil, 15 de diciembre de 2026

La vista de lista complementa el plano y mantiene la consulta de recepción sin permisos de edición de sala. El QR permite omitir el formulario del club desde el principio y acceder a las solicitudes de reserva cuando están habilitadas. El cambio es solo del cliente web y no requiere migraciones adicionales. Para revertirlo, restaurar juntos los HTML, estilos y scripts de la versión anterior. Se mantienen los requisitos previos de recepción y las validaciones alojadas y físicas pendientes.

## Control de salida y reversión del 15 de diciembre

Consultar [el informe actualizado](release-20261209/preparacion-20261215.md) antes de integrar. Se verificó una copia lógica cifrada de la aplicación y sus imágenes. El ensayo de restauración local y migraciones pasó. La autorización de lanzamiento y las validaciones externas siguen pendientes. No reactivar los recursos temporales cerrados.

## Retoma del 16 de diciembre de 2026

Se completó la validación alojada parcial de recepción, carta y reservas, con evidencia en [el registro de staging](release-20261209/staging.md). Se corrigió un fallo de navegación bajo latencia. Los resultados distinguen el navegador conectado al backend real, los ensayos SQL transaccionales y los proveedores todavía pendientes. Consultar ese registro antes de repetir trabajos o reactivar recursos.

## Reintentos y respuestas de correo del 16 de diciembre

El [informe posterior al ensayo alojado](release-20261209/evidence/reintentos-20261216.md) describe la migración 11, las comprobaciones de correo y CAPTCHA y las pruebas con dos conexiones PostgreSQL. Estos cambios aún requieren verificación alojada. Usar el manifiesto actualizado para preparar el orden de instalación.

## Control de correo y panel privado del 17 de diciembre

Se incorpora la migración 12, que unifica el límite de intentos de Reservas y Marketing y permite proteger cupos para mensajes de reserva. La cuenta privada de Notificaciones puede consultar el consumo agregado. Consultar el [inventario y las pruebas](release-20261209/evidence/cuotas-20261217.md) y el [manual de operación](marketing-email-runbook.md). Aún no se ha activado en producción.

## Membresías y piloto del 17 de diciembre de 2026

La migración 13 incorpora la oferta gratuita explícita de 90 días y el panel privado de membresías de restaurantes. [Pruebas, límites y reversión](release-20261209/evidence/membresias-20261217.md). El dominio se deja para el cierre de la aplicación. Seguir aislando los envíos, los pagos y los controles que requieren proveedores reales.

## Consultas privadas de plan · 17 de diciembre de 2026

La migración 14 incorpora solicitudes de renovación y consultas sobre los tres planes propuestos. El propietario de cada local puede retirarlas y la cuenta designada de MUTAVIA puede revisarlas y responder. No se cobran importes ni se modifica la vigencia. [Alcance y pruebas](release-20261209/evidence/solicitudes-plan-20261217.md).

## Actualización del 17 de diciembre de 2026 · alcance 1 a 7

El [informe del candidato](release-20261209/evidence/cierre-1-7-20261217.md) actualiza el inventario anterior. El PR #54 continúa en borrador. La publicación en Render está ligada a main. Mantener el dominio y Mercado Pago para una etapa posterior. La evaluación de planes permite ofertas y aceptación únicamente en locales sintéticos habilitados. No aplica cambios de precio, cobros o renovaciones automáticas a clientes.

La revisión del [marco normativo](release-20261209/legal-borradores.md) corrige la fecha de transición de la Ley 21.719. Consultar la [preparación del piloto](release-20261209/preparacion-20261215.md) antes de cualquier despliegue. Desde la raíz, ejecutar `node scripts/check-release-20261215.cjs` y `node scripts/verify-pilot.cjs internal`. El segundo comando sin expediente informa los controles pendientes y termina con código 1. No autoriza ni ejecuta cambios.

## 22 de diciembre de 2026 · avances de validación

Se aplicaron 16 migraciones en aislamiento. Las pruebas abarcaron sesiones reales de Auth, permisos de cuatro cuentas, cierre de propinas, carta y Storage, concurrencia de reservas, membresías y operación central. Se corrigió la dependencia de pruebas parse5 y se redujeron los permisos de dos funciones públicas. El último entorno quedó inactivo. Leer el [informe alojado](release-20261209/evidence/staging-20261222.md) y la [preparación de publicación](release-20261209/preparacion-20261215.md) antes de decidir el alcance. El PR sigue en borrador. Se mantienen para el final el dominio y Mercado Pago.

## 22 de diciembre de 2026 · control del piloto interno

El [informe de verificación](release-20261209/evidence/piloto-interno-20261222.md) cubre la restauración histórica, la conciliación de propinas, los permisos y 15 pruebas de interfaz. La revisión de la carta y las reservas impide reutilizar casillas marcadas al restaurar una página. El [expediente](release-20261209/pilot-internal-20261222.json) conserva los controles pendientes. La versión pública continúa sin cambios.
