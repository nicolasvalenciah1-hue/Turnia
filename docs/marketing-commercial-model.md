# Turnia — propuesta comercial v1 (9 diciembre 2026)

Estado: borrador para validación con Nicolás. No es una tarifa vigente ni un cambio de facturación, acceso o membresías. Los planes se ofrecen únicamente después de la auditoría y del piloto. Las invitaciones y membresías actuales se conservan; el código existente usa un precio de invitación de 5.000 CLP, que no se modifica aquí.

## Posicionamiento
Software SaaS para restaurantes independientes, cafeterías y bares en Chile. Turnia integra gestión de turnos y propinas con carta digital y fidelización. No vender como POS, ERP, caja ni facturación electrónica: esas capacidades no están integradas. Reservas quedan sujetas a validación de disponibilidad real antes de incluirlas en publicidad.

## Planes propuestos, por local y mes (CLP netos, IVA cuando corresponda)
| Función | Esencial | Crecimiento | Pro |
|---|---:|---:|---:|
| Precio | 9.990 | 19.990 | 34.990 |
| Turnos, propinas, historial y Excel | Sí | Sí | Sí |
| Carta digital QR | Sí | Sí | Sí |
| Captación consentida de clientes | No | Sí | Sí |
| Suscriptores contactables | 0 | 500 | 2.000 |
| Correos promocionales intentados por mes | 0 | 1.500 | 6.000 |
| Campañas manuales | No | Sí | Sí |
| Automatizaciones cumpleaños y bienvenida | No | Sí | Sí |
| Happy Hour y semanal | No | No | Sí |
| Cupones automáticos / manuales | No | Sí | Sí |
| Estadísticas de canjes y entregabilidad | No | Sí | Sí |
| Soporte | Estándar | Estándar | Prioridad |
| Reservas | Pendiente de auditoría | Pendiente de auditoría | Pendiente de auditoría |

Sin comisiones por canje o ventas. Sin cobros automáticos por excedentes. Al alcanzar límites, pausar nuevas altas o nuevos envíos promocionales según corresponda; conservar el acceso a datos, las bajas, las exportaciones permitidas y los cupones ya emitidos. No eliminar suscriptores por cambiar de plan. Confirmaciones, bajas y mensajes operativos deben tener presupuesto separado, controles antiabuso y capacidad reservada. Los límites propuestos no se implementan aún.

## Piloto y oferta inicial
Hasta 5 locales, 90 días de prueba de acuerdo con la propuesta previa de Turnia, previa aprobación de cada restaurante. Límite piloto sugerido: 250 suscriptores y 500 intentos promocionales/mes por local, además de confirmaciones. No activar hasta resolver seguridad, proveedor y privacidad. Sin tarjeta ni renovación automática; explicar fecha de vencimiento y precio futuro antes de aceptar. Al terminar, permitir elegir plan voluntariamente. No alterar condiciones de clientes previos sin acuerdo.

## Referencias comerciales consultadas
- Buenú: carta digital 9.990 CLP + IVA/mes, prueba de 30 días. https://buenu.cl/
- Qipo: Inicio 19.990 y Pro 39.990 CLP + IVA/mes; incluye funciones POS no equivalentes a Turnia. https://www.qipo.cl/precios
- Resend: verificar tarifas vigentes, modalidad de API y condiciones de marketing antes de contratar. https://resend.com/pricing
- Resend permite /emails para promociones con consentimiento, enlace visible de baja y cabeceras List-Unsubscribe y List-Unsubscribe-Post. El worker actual todavía no implementa todas esas cabeceras y endpoint de baja de un clic. Bloqueante de producción. https://resend.com/pricing?product=marketing

## Escenarios de ingresos recurrentes (no beneficios)
Mezcla supuesta: 30% Esencial, 50% Crecimiento, 20% Pro. ARPA neto mensual: 19.990 CLP.
| Locales activos de pago | MRR neto |
|---:|---:|
| 10 | 199.900 |
| 25 | 499.750 |
| 50 | 999.500 |
| 100 | 1.999.000 |
| 200 | 3.998.000 |

Con 100 locales de esa mezcla, el límite de promociones agregado sería 195.000 intentos/mes (50 x 1.500 + 20 x 6.000), más confirmaciones y mensajes operativos. No asumir que el plan gratuito del proveedor basta. Simular uso real, picos diarios, cuotas y costo en CLP antes de activar. Calcular margen de contribución = ingresos netos menos infraestructura, correo, comisiones de pago, soporte y otros costos variables. No usar IVA como ingreso. Costos y utilidades todavía no verificados.

## Reglas técnicas futuras
1. Catálogo versionado de planes y derechos por restaurante; conservar membresías vigentes.
2. Validación server-side de derechos en RPC/worker, no solo ocultar botones.
3. Contadores mensuales transaccionales por local, deduplicación por intento, límite global, alertas 80% y 100%, bloqueo de excedente sin cargos. Reservar capacidad de confirmación y baja. Definir zona horaria America/Santiago, cambio de plan y ciclo.
4. Integración Mercado Pago en sandbox; nunca marcar pagado por redirección de navegador. Webhooks autenticados, idempotencia, conciliación, reembolsos y cambios de plan explícitos. No contratar ni cobrar hasta aprobación y revisión tributaria.
5. Antes del lanzamiento, probar disposición a pagar con 5 locales, uso semanal, tiempo de soporte, costo por cliente y conversión del piloto. Revisar precios y derechos con Nicolás. Probar todos los controles antes de aplicar en producción.

## Avance del 17 de diciembre de 2026

El catálogo de Marketing versión 1 y sus controles opcionales ya existen en la rama. La nueva invitación explícita de prueba se vincula a Piloto durante 90 días a precio cero. Solo en esos nuevos locales se asignan al crearlos los topes piloto de 250 contactos pendientes o suscritos y 500 intentos promocionales por mes de Santiago. No se inicia la captación, no se activa ningún proceso de envío y no se garantiza esa capacidad ante límites globales o del proveedor. Marketing muestra avisos al consultar desde el 80 % y al agotar cada cupo. La rama también incorpora el mecanismo de baja en un clic. Faltan pruebas reales de proveedor.

Las invitaciones normales y los clientes anteriores mantienen sus condiciones. Los precios del catálogo siguen siendo propuestas. La prueba no genera suscripción de pago ni cambia accesos históricos. La asignación de planes pagados, el flujo de renovación y cambio, la conciliación, la facturación y la aprobación comercial siguen pendientes.
