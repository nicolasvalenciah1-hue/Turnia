# Turnia Reservas — fase administrativa inicial
Rama feature/turnia-marketing, PR #54. No migraciones aplicadas en producción, no reservas públicas, no cobros ni mensajes reales.
- Tablas privadas para salones, mesas, reservas y auditoría de estados. Reutiliza los permisos de edición de carta (administradores/propietarios confirmados, con aislamiento por restaurante); no concede permiso a garzones.
- Agenda diaria y configuración de mesas y capacidades. Alta manual o walk-in; pendiente, confirmada, en mesa, finalizada, cancelada y no-show. Inicio interpretado en America/Santiago; duración de 15–360 min, default de formulario 90 min. Una sola mesa por reserva en esta fase. No hay configuración de horario de atención aún.
- Comprobación de cruces de horario bajo bloqueo transaccional por restaurante, idempotencia de creación y control de revisión para edición/estados. No desactivar mesas o salones con reservas activas incompatibles. No equivale a una prueba de concurrencia de PostgreSQL real: validar aislamiento, carreras y bloqueos con dos sesiones en staging.
- Mantener información de huéspedes privada, recoger solo datos necesarios; notas no deben incluir datos sensibles. No copiar contactos automáticamente a Marketing ni usar datos de reserva para enviar promociones.
- Pruebas Node/PGlite/jsdom registradas en npm test. Verificar CI y probar horarios de cambio de hora, mesas ocupadas más allá de duración, errores de red, navegadores reales y permisos efectivos. La migración nueva se escribió en borrador de GitHub, debe validarse con Supabase CLI en staging antes de aplicarla.
## Siguientes fases
1. Configurar horario semanal, fechas especiales, bloqueos, límites de anticipación y duración por servicio; disponibilidad y vista de calendario semanal. Diseñar asignación de múltiples mesas con comprobación atómica.
2. Página pública de reservas con código único del restaurante, disponibilidad anónima sin datos personales, protección antiabuso, retención temporal y confirmación; idempotencia y concurrencia con reservas manuales.
3. Confirmación/cancelación y recordatorios transaccionales, lista de espera, gestión de llegadas; datos separados de Marketing salvo opt-in específico y confirmado.
4. Garantía/prepago opcional en sandbox de Mercado Pago con verificación server-side, estados, cancelaciones y reembolsos; sin activar pagos.
5. Métricas de ocupación, no-show, reservas y conversión; piloto y auditoría Work. No unir PR ni publicar sin autorización de lanzamiento.

## Fase 2 — horarios y disponibilidad
- CI #281 superada para fase 1. Se añaden hasta cuatro franjas por día, intervalos de servicio hasta las 03:00 del día siguiente, excepciones por fecha, bloqueos por mesa o local y consulta interna de disponibilidad en pasos de 15 minutos.
- Activar el control de horario explícitamente; sin configuración no se ofrecen resultados de disponibilidad. Reservas administrativas nuevas y editadas se comprueban de nuevo dentro del bloqueo transaccional existente. Cambios incompatibles con reservas activas se rechazan. No se cancelan automáticamente reservas anteriores.
- Excepción vacía = cierre del día; revisar en staging el comportamiento de servicio nocturno y cambios de hora (hora local ambigua o inexistente). Bloqueo temporal de hasta siete días, sin eliminar historial. El buscador solo muestra mesas individuales, no combina mesas ni retiene cupos.
- La UI muestra configuración semanal, excepción, bloqueos y disponibilidad. Las consultas son orientativas hasta confirmar una reserva. Probar actualización entre múltiples operadores y dispositivos.
- Nuevas pruebas SQL y UI añadidas al npm test; comprobar el resultado de GitHub. No se ha publicado ni activado disponibilidad pública.
- Próximo: asignación de varias mesas en una transacción, calendario semanal/mensual, capacidad de servicio y página pública con protección antiabuso.
