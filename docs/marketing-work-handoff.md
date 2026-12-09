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
