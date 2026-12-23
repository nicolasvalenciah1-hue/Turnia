# Prueba de confirmación y recuperación · 23 de diciembre

## Alcance de la versión

El manifiesto identifica 120 archivos, 18 migraciones pendientes en producción y nueve funciones de Reservas y Marketing. La migración de confirmación ya figura en el piloto como `20261223132210_confirmation_notice`. La revisión conserva la función anterior en el historial de migraciones. No repetirla en ese proyecto.

## Confirmación del club

Al abrir una confirmación, Turnia compara el comprobante del registro con el aviso vigente antes de activar la suscripción. Si el aviso cambió, el enlace anterior queda consumido y el contacto continúa pendiente. Restablecer el aviso anterior no reactiva ese enlace. Una inscripción nueva conserva los límites de reintentos. Una baja sigue disponible con el club cerrado. El comprobante de la confirmación coincide con el de la solicitud.

En [la prueba del piloto](../../../tests/hosted-guest-notices.sql) se simularon dos entregas dentro de una transacción. Una solicitud mantuvo el aviso original. Para la segunda se cambió la URL de la política y luego se restauró. Las dos bajas funcionaron. Al revertir la transacción quedaron cero contactos, solicitudes web y mensajes pendientes. Las dos entradas públicas y el envío permanecieron cerrados.

## Recorrido reproducible

Ejecutar `node tests/release-native-check.cjs` desde la raíz con las dependencias del proyecto instaladas. El [ensayo de correo](../../../tests/helpers/guest-mail-flow.cjs) usa PostgreSQL local y el código de las funciones de Turnia. Simula el transporte HTTP, CAPTCHA y el proveedor de correo con direcciones ficticias. No utiliza credenciales de los clientes. Se comprobaron los siguientes resultados.

- La verificación de correo de una reserva no confirma una mesa ni crea una suscripción.
- Un aviso cambiado, un CAPTCHA repetido y una solicitud sin consentimiento se rechazan sin crear contactos.
- El doble envío no duplica el mensaje. Un evento de entrega repetido queda registrado una vez.
- Un rebote impide confirmar o volver a despachar al contacto bloqueado.
- Abrir el enlace de baja mediante GET no cambia la suscripción. Repetir la baja explícita genera un único evento.

En una prueba independiente de [Turnstile](https://developers.cloudflare.com/turnstile/troubleshooting/testing/), el widget de prueba produjo una respuesta en Chromium. Siteverify respondió como se esperaba ante éxito, error y token usado. El resultado de prueba no demuestra la validez del dominio y la acción de Turnia. Se conservaron ambas comprobaciones. Quedan pendientes las credenciales definitivas y la entrega real con remitente verificado.

## Restauración aislada

El respaldo cifrado del día 22 coincidió con las 34 comparaciones de producción y las cuatro fotos. Se ensayaron primero las 17 migraciones anteriores y luego el conjunto de 18. Se restauraron las 30 tablas y 625 filas. El cotejo mantuvo los campos originales antes y después de revertir. La conciliación histórica pasó sin cierres especiales reales para comparar.

El ensayo completo devuelve 1 por la identidad de prueba y un intento de pago de sandbox pendiente. La simulación de desvinculación conserva el intento pendiente. No se alteraron pagos ni usuarios de producción. Los controles de reversión y de apertura comercial son independientes.

Siguen pendientes la comprobación integral de la recuperación gestionada, el respaldo en la ventana de salida, la revisión de los textos y el contraste operativo. Actualizar las evidencias con cada cambio de versión. La aceptación de un aviso de reserva no concede permisos de publicidad.

## Verificación del despliegue de prueba

La [ejecución 380](https://github.com/nicolasvalenciah1-hue/Turnia/actions/runs/51343111795) aprobó [la revisión del piloto](https://github.com/nicolasvalenciah1-hue/Turnia/commit/7c81cc66b59aa0ffece94c62b13ad0fa877797fa). Render informó que esa revisión estaba activa en Olivo. Se descargaron la página de preferencias, su controlador y la hoja de estilos, y se verificaron las tres huellas frente al manifiesto del despliegue. En Chromium se probaron la confirmación rechazada, la confirmación aceptada y la baja con respuestas simuladas en anchos de 320, 390 y 1440 píxeles. Abrir el enlace no envió solicitudes de cambio.

El cotejo de propinas en ambos proyectos coincidió en los repartos, beneficiarios y pagos registrados. Los cierres especiales solo se pudieron contrastar en Olivo. La versión pública de Render continuó en `c5c5bd0`.
