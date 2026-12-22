# Turnia · Carta digital y revisión de cierres

22 de diciembre de 2026 · [Código validado](https://github.com/nicolasvalenciah1-hue/Turnia/commit/5bc48935f5ada0e3e53fc7c349fb814c763ef053) · [GitHub Actions #366](https://github.com/nicolasvalenciah1-hue/Turnia/actions/runs/51127865508)

**El piloto sigue pendiente de aprobación.** Los cambios están en el PR 54. Se conservan la base publicada y las 16 migraciones y nueve funciones pendientes del [inventario](../candidate-20261215.json). No hay cambios en el cálculo que usa la aplicación para pagar las propinas.

## Qué puede comprobar el restaurante

En **Carta digital**, guardar un borrador y descargar el QR en PNG o SVG. Solo una carta publicada ofrece **Tarjeta para la mesa**. El editor consulta la versión pública al crear la tarjeta de 1200 × 1600 píxeles. Las ediciones privadas se conservan. Si la carta está pausada o el usuario sale durante la consulta, no se genera una tarjeta con la respuesta anterior. **Compartir enlace** aparece en navegadores que ofrecen esta opción.

La prueba en Chrome recuperó el mismo enlace desde los dos PNG del editor con tamaños de ventana solicitados de 360 y 1280 píxeles. La primera ejecución terminó antes de que la segunda imagen estuviese lista. La prueba corregida espera la carga de ambas imágenes. Se usaron documentos locales sin conexión a los servicios de clientes. La prueba de interfaz también comprobó el nombre publicado, la pausa y el cierre de sesión. Falta verificar escaneo impreso, descarga y envío mediante el menú nativo en equipos físicos.

## Control de propinas de solo lectura

[La consulta](../../../scripts/reconcile-tip-ledger.sql) reconstruye el reparto de jornada completa con las áreas y porcentajes históricos, las horas y la participación registrada para el turno. Repite el redondeo por área y trabajador. El control de AM y PM conserva la agrupación por fecha y local cuando se comparte el fondo. Para los adicionales coteja importes de los comprobantes, asignaciones y medios de pago. No modifica movimientos ni devuelve nombres o montos.

- En PGlite y PostgreSQL nativo, cambiar un peso entre trabajadores sin alterar el total activó el control de jornada. Se probaron también diferencias de pago, comprobante y reparto especial. Cambiar después el porcentaje vigente del área conservó la conciliación histórica.
- La lectura agregada de la base publicada y la copia aislada confirmó los totales y los repartos diarios. No había cierres especiales reales. Para esa modalidad la evidencia procede de pruebas sintéticas.
- Antes del corte se debe repetir la lectura con visibilidad completa y obtener conformidad operativa con una jornada conocida y su exportación. Un indicador de ausencia de registros no acredita un caso real.

## Copia privada y límites

Se comprobó la integridad de los 25 archivos del respaldo cifrado del 15 de diciembre. El ensayo local recuperó 625 filas de 30 tablas, contrastó los campos tras aplicar las 16 migraciones y repitió la comparación al revertir la transacción. Coincidieron los datos. El proceso terminó con código 1 porque sigue asignada una identidad de prueba. El resto de los controles internos del ensayo pasó.

El 22 de diciembre, cerca de las 17:52 UTC, coincidieron las 34 comparaciones de contenido entre la copia privada y la base publicada. Para cada conjunto se ordenaron las filas JSONB por su texto con intercalación C en PostgreSQL y se comparó el SHA-256 del arreglo en UTF-8. Se conservaron repeticiones y precisión numérica. La lectura remota devolvió solo huellas. El alcance cubre las 30 tablas de aplicación, referencias mínimas de usuarios, inventarios de objetos y contenedores y estado de secuencias. Las huellas y las filas se excluyen del repositorio.

Este cotejo de metadatos no compara los bytes actuales de las imágenes. Tampoco recupera credenciales, sesiones, MFA ni la configuración de los servicios gestionados. El panel no ofrecía copias programadas en el plan actual. No se cambió el plan. Sigue pendiente un respaldo verificable de la ventana de despliegue y la recuperación completa fuera de producción.

## Estado de salida

Se verificaron los indicadores de cobro y activación apagados. La única tarea activa observada en el programador de la base correspondía a soporte. En Render se conservó el sitio de pruebas suspendido. No se enviaron correos de prueba a clientes. Los formularios públicos requieren todavía validar CAPTCHA, remitente, entrega, bajas y eventos.

Revisar el [expediente interno](../pilot-internal-20261222.json) antes de cualquier publicación. El control local no sustituye la autorización expresa. No aprobar automáticamente los puntos pendientes a partir de este informe.
