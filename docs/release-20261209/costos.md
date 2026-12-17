# Costos y precios — estimación, no contratación

Consultado el 9 diciembre 2026. Importes de proveedores en USD; no convertir a CLP sin fijar tipo de cambio, impuestos y comisión de pago. No se contrataron planes. Cotización específica consultada para una rama en Mutavia: USD 0,01344/hora (USD 0,32256/día; USD 9,6768 por 30 días continuos), aparte de otros consumos aplicables. Se autorizó un máximo de tres días, pero la creación de rama falló porque requiere Pro. No se contrató ese plan. Se creó en su lugar un proyecto temporal separado, cotizado específicamente en USD 0 mensual para Mutavia. Ver staging.md.

| Concepto | Referencia | Limitación |
|---|---|---|
| Supabase Pro | Desde USD 25/mes, primer proyecto incluido; adicionales desde USD 10/mes | Consumo, cómputo, Storage y staging pueden aumentar el total |
| Render sitio estático | Alojamiento estático anunciado gratuito | Revisar workspace, tráfico y builds reales; no equivale a infraestructura total gratuita |
| Resend API | Pro USD 20/mes por 50.000 correos; tramo 100.000 USD 35/mes | Gratis 3.000/mes y 100/día; verificar uso promocional permitido y excedentes |
| Resend Marketing | USD 40/mes por 5.000 contactos en tabla consultada | Producto/modalidad distintos; no sumar automáticamente ambos ni asumir elegibilidad |
| Dominio, revisión jurídica, soporte, pagos | Pendiente de cotización | No incluidos en estimaciones de software |

Fuentes: https://supabase.com/pricing , https://render.com/pricing , https://resend.com/pricing.md .

Un escenario básico Pro + API 50.000 representa USD 45/mes antes de extras; con un proyecto adicional desde USD 10, USD 55/mes. Es una suma ilustrativa, no una cotización para la organización actual ni una autorización de gasto. Si requiere Resend Marketing, cuentas/remitentes por local u otro cómputo, recalcular.

Con mezcla propuesta 30% Esencial, 50% Crecimiento y 20% Pro, ingreso medio neto propuesto por local: CLP 19.990. Cien locales darían CLP 1.999.000 de ingreso mensual neto si todos pagan. Sus cuotas permitirían hasta 195.000 intentos promocionales/mes, más confirmaciones y reservas: no dimensionar con plan gratuito. No confundir ingreso con utilidad o cupones con ventas.

Precios Esencial 9.990, Crecimiento 19.990 y Pro 34.990 CLP + IVA permanecen provisionales. Validar disposición a pagar, volumen real, tiempo de soporte, bajas, comisiones, margen y costos por local durante piloto. No cambiar membresías existentes. Faltan límites globales de envío y alertas operativas antes de ofrecer cuotas comercialmente.

## Comprobación directa del 16 de diciembre de 2026

El panel de Resend consultado muestra el plan Free con 100 correos transaccionales al día, 3.000 al mes y 10 solicitudes por segundo por equipo. Las claves de una misma cuenta comparten el ritmo permitido. El producto Marketing de Resend tiene una cuota independiente de contactos. No se ha contratado una ampliación. La aplicación añade control compartido de intentos para Reservas y Marketing, pendiente de configurar y probar en alojamiento.

[NIC Chile](https://www.nic.cl/dominios/tarifas.html) publica $9.990 CLP por un año de dominio .cl, exento de IVA. La consulta de disponibilidad no constituye reserva. El alojamiento actual puede conservarse. Un dominio de envío verificable requiere gestionar DNS. Ver [reglas del dominio de prueba de Resend](https://resend.com/docs/knowledge-base/403-error-resend-dev-domain) y [límites por equipo](https://resend.com/docs/api-reference/rate-limit).
