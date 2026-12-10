# Turnia Marketing — entrega para auditoría en Work

## Alcance y estado
PR #54, rama feature/turnia-marketing. Todo está en desarrollo. No fusionar a main, no desplegar, no aplicar migraciones a producción, no activar registro, correo ni cupones reales hasta superar los controles. Conservar el sistema existente de propinas, reservas, cartas, usuarios, permisos y datos.

## Orden de trabajo
1. Verificar PR y commits; respaldar repositorio y configuración de Supabase/Render. Comprobar migraciones existentes y compatibilidad con main. No editar migraciones ya aplicadas.
2. Crear entorno de staging aislado y cuentas/restaurantes de prueba. Instalar dependencias con npm ci, ejecutar npm test y revisar funciones Deno. Registrar cada error y corrección; repetir pruebas de regresión completas. Verificar que las funciones RPC, tipos, claves foráneas, índices y permisos funcionan sobre PostgreSQL real, no solo PGlite.
3. Auditar RLS, grants, funciones security definer, tenant isolation, registros con CAPTCHA, límites, consentimiento y cambios de sesión. Revisar qué ocurre al cambiar de restaurante mientras hay solicitudes en vuelo.
4. Probar navegación unificada en Safari iPhone, Android y escritorio, menú principal, foco de teclado, contraste, textos largos, estados vacíos y fallos de conexión. Revisar el efecto de las reglas CSS sobre el resto de Turnia.
5. Validar el recorrido QR → solicitud → confirmación → campaña aprobada → worker → cupón → canje único → métricas → baja. Usar datos sintéticos y proveedor simulado; solo después usar buzón de pruebas autorizado. Probar doble clic, concurrencia, webhooks alterados, vencimientos, rebotes, fallos y resultados ambiguos.
6. Completar pendientes operativos: permiso independiente de garzón para canje sin acceso a contactos; interfaz de aprobación y condiciones de cupones; recuperación de confirmaciones, nueva suscripción explícita, retención y supresión de datos, límites globales, baja de un clic según proveedor, identidad del remitente y política de privacidad. Consultar runbook de correo para variables y puertas de seguridad.
7. Definir cuotas comerciales y planes antes de implementar facturación. Mantener un piloto de un restaurante autorizado; medir resultados reales, recopilar feedback, fijar criterios de salida y rollback.
8. Preparar reporte de pruebas con comandos, resultados, riesgos pendientes, capturas de staging y lista de cambios. Solicitar aprobación de lanzamiento antes de fusionar o activar producción.

## Criterios de salida
- Pruebas completas verificadas; sin fallos críticos ni acceso cruzado de restaurantes.
- Ningún correo promocional sin consentimiento válido ni descuento sin aprobación.
- No duplicar cupones, envíos o canjes; los fallos definitivos y ambiguos se concilian sin reenvíos automáticos.
- UI accesible y utilizable en móvil; estadísticas distinguen aceptación, entrega y canje, sin atribuir causalidad.
- Migración y restauración ensayadas en staging; secretos solo en servidor.
- Aprobación explícita de piloto y activación del usuario.

Ver docs/marketing-email-runbook.md. Este documento es un plan de auditoría, no certificación de pruebas realizadas.

## Revisión y fase 12 — 9 diciembre 2026
- CI #257 (run 48229926938): sintaxis JavaScript superada; fallo por aserción de versión de app.js desactualizada. Se corrigió la aserción conservando la verificación de caché. CI #258 (48230323809): pasó pruebas previas de propinas, soporte, carta, base de Marketing y formulario QR; falló el test de búsqueda del panel administrativo porque simulaba submit sin propagación. Corregido el evento de prueba y actualizado el mock para la consulta de plan. Las correcciones posteriores requieren nueva CI; no afirmar que toda la suite pasa.
- Catálogo v1 Esencial/Crecimiento/Pro/Piloto; asignación privada por local, vigencia y pausa; control opcional de altas (pendientes y suscritas reservan cupo) e intentos promocionales mensuales, con reglas recurrentes restringidas por plan. La puerta plan_enforcement sigue apagada por defecto. Antes de producción, habilitarla explícitamente tras pruebas; no alterar acceso ni precio de las membresías existentes. Revisar que se muestre al visitante un estado adecuado cuando se agoten las altas, y que se apliquen derechos a emisión manual y automática de cupones, configuración de campañas y reglas; los derechos de plan no están completos. Las bajas y los canjes existentes no se bloquean.
- Mercado Pago: revisar integración de pruebas existente antes de añadir suscripciones; no crear cobros. Validar webhook firmado y consultar estado de pago en API, conciliación, monto/moneda y cuenta, idempotencia, vencimientos, renovación y cambio de plan. https://www.mercadopago.cl/developers/es/docs/subscriptions/additional-content/your-integrations/notifications/webhooks
- Verificar ley de datos personales consolidada vigente en Chile (ley 19.628 y reforma 21.719; confirmar fechas y modificaciones), roles responsable/mandatario, derechos y eliminación, transferencias internacionales y retención. Incluir procedimiento SERNAC No Molestar y artículo 28 B: https://www.sernac.cl/portal/609/w3-article-52798.html . No declarar conformidad legal sin revisión.
- Resend distingue cuotas API /emails y /broadcasts. Verificar modalidad permitida y precio antes de contratar, incluido volumen y cargos por excedentes: https://resend.com/pricing . Con la mezcla propuesta, 100 restaurantes pueden intentar hasta 195.000 promociones al mes más confirmaciones; no presupuestar solo un plan gratuito.

## Revisión de estabilidad posterior
- CI #262 (48230537004) y #263 (48230588268): conclusión success, verificada leyendo los resultados de GitHub. La suite de Node/PGlite/jsdom pasó, incluidas las regresiones de propinas, soporte, carta digital, registro QR, panel, campañas, automatizaciones, preferencias, cupones, estadísticas y navegación. No equivale a validación de Deno, PostgreSQL real, proveedor o navegador físico.
- Hardening posterior: la configuración pública de registro deja de ofrecer altas cuando se agota la capacidad o no hay plan vigente bajo plan_enforcement; el RPC vuelve a comprobarlo dentro del bloqueo de altas. Se restringen nuevos borradores/campañas, activación de reglas y emisión manual de cupones según plan, preservando cancelaciones, desactivaciones y consulta/canje de cupones previamente emitidos. Se reserva el namespace auto y se exige consentimiento vigente en emisión manual. Se revoca el RPC de preparación promocional anterior para que no omita la aprobación de cupones.
- Se agregaron pruebas de estas restricciones en los RPC públicos. Los cambios posteriores a #263 requieren CI nueva; no dar por validados hasta revisar la conclusión y los logs.
- Prioridad siguiente: staging aislado con PostgreSQL real y revisión Deno/Edge; verificar autenticación del webhook y supresión, baja de un clic, canje con permiso mínimo para garzón y límites globales del proveedor. No desplegar ni activar servicios antes de revisión.

## Fases de permisos y baja de un clic
- CI #265 y #266: restricciones comerciales verificadas (success). CI #271 y #272: integración de permisos de canje y suite de regresión (success).
- El propietario del local concede o revoca permiso explícito en Accesos y ajustes para un viewer vinculado a trabajador activo, con correo confirmado y acceso vigente. No se otorga acceso a clientes, emisión, estadísticas, listado de cupones ni campañas. Retirar acceso, cambiar el rol o desvincular al trabajador revoca la autorización. Verificar permisos con un garzón real de staging; no conceder automáticamente a usuarios actuales.
- Se agregó endpoint turnia-marketing-one-click y encabezados RFC 8058 List-Unsubscribe y List-Unsubscribe-Post en correos promocionales. Mantener también enlace visible. El gateway requiere verify_jwt=false para ese endpoint, cuya autorización se basa en token de baja de 256 bits y POST explícito. Revisar redacción de URL/token en registros de infraestructura, DKIM, encabezados firmados y funcionamiento en clientes reales. No desplegar antes de revisar. 
- Nueva prueba tests/marketing-edge-check.cjs ejecuta manejadores TypeScript con shim Deno, variables sintéticas y fetch simulado mediante Node 22; no accede a servicios reales. Se debe revisar la nueva ejecución CI antes de afirmar que pasa. No sustituye deno check/test ni staging en Supabase.
- Bloqueantes restantes: auditoría PostgreSQL real y Deno, recuperación de consentimientos caducados y nuevas suscripciones, límites globales del proveedor, retención/eliminación y normativa, interfaz de aprobación de campañas/cupones, configuración de sandbox de Mercado Pago y prueba móvil/piloto. No publicar ni activar pagos o marketing real hasta el visto bueno de auditoría.
