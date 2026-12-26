# Turnia · Reintentos de reservas y respuestas de correo

16 de diciembre de 2026 · Validación local sobre la rama de desarrollo, después de pausar el proyecto de pruebas. Punto de partida de esta revisión en GitHub `843a978384e0e33154b91a67467dd39f97f61e38`.

## Qué se reprodujo y corrigió

- Tras perder la respuesta de una solicitud, el servidor acusaba recibo si coincidían el restaurante y la clave, aunque el nuevo intento indicara otro horario. La migración 11 compara también nombre, correo normalizado, hora y número de personas bajo el mismo bloqueo. Solo acepta repeticiones idénticas de una solicitud pendiente y vigente. No crea una mesa confirmada. El formulario advierte si se cambian los datos y conserva la referencia del último envío incierto en memoria mientras la página siga abierta. Recargar o abrir otra pestaña inicia una sesión distinta.
- El formulario de reserva se ofrecía incluso si faltaba el secreto de CAPTCHA. Ahora el servidor impide iniciar ese flujo. Las fechas de calendario imposibles y las horas inválidas se rechazan antes de contactar al proveedor.
- El registro opcional del club daba por válida una respuesta HTTP exitosa genérica. Ahora requiere HTTP 202 con confirmación positiva de la API. Se preservan el acceso libre a la carta y el consentimiento por separado.
- Una respuesta con identificador vacío o con espacios podía marcar un correo como aceptado. Los procesos de correo ahora dejan la operación en estado incierto ante un identificador inválido y evitan repetir automáticamente el envío. La recepción de eventos aplica la misma validación.

## Pruebas reproducibles

| Comando | Resultado en esta revisión |
| --- | --- |
| `npm test` | Pasó la suite completa. Los formularios se probaron con jsdom y respuestas controladas. |
| `npm run test:postgres` | Pasaron las once migraciones sobre estructura vacía representativa y los ensayos con datos sintéticos en PostgreSQL nativo. Dos conexiones compitieron con horas distintas para la misma clave. Una obtuvo aceptación y la otra rechazo. Los reintentos idénticos dejaron una sola solicitud y una tarea de verificación. |
| `npm run check:edge` | Pasó la comprobación de tipos de Deno. |
| `npm run test:edge-runtime` | Pasaron los nueve puntos de entrada por HTTP local con tráfico externo bloqueado. |
| `node scripts/check-release-20261215.cjs` | Pasó la revisión del inventario y huellas de 112 archivos, incluidas 11 migraciones y 9 funciones pendientes. |

La verificación de firmas, acción, dominio, cumpleaños y estados de correo utilizó respuestas de prueba. No se usaron credenciales de proveedores, destinatarios reales ni cobros. Falta probar la nueva revisión en un entorno alojado aislado, con remitentes verificados, CAPTCHA y buzón de prueba autorizado. La evidencia de la revisión anterior no cubre estos cambios.
