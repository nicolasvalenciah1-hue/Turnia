# Solicitudes privadas de membresía · 17 de diciembre de 2026

El canal de soporte habitual admite administradores de local y genera avisos por correo. Las consultas de renovación y cambio de plan quedan separadas en una tabla privada con RLS, sin lectura o escritura directa de clientes. El servidor comprueba la titularidad y el acceso activo, excluye equipos independientes y restringe la revisión central a la cuenta designada. Al transferir el local, el nuevo propietario no recibe las conversaciones del anterior.

## Pruebas locales

- node tests/staging-baseline-check.cjs aplica las catorce migraciones en PostgreSQL local. Con dos conexiones se comprobó que la creación simultánea conserva una sola consulta abierta. Repetir la misma referencia devuelve su estado. El cierre por respuesta y la retirada simultánea producen un único resultado final. Se verificó el rechazo a administradores sin permiso, acceso cruzado, baja del local y estado de contratos idéntico antes y después. La prueba usa identidades sintéticas.
- node tests/owner-notifications-check.cjs comprueba envío confirmado, cancelación, revisión, conservación de borrador al revisar, respuesta escapada, retirada, cierre de sesión y respuestas tardías de otro restaurante con un servidor simulado.
- node tests/ui-check.cjs, node tests/workspace-transition-check.cjs y node tests/support-check.cjs comprueban las pantallas existentes, aislamiento y soporte con datos controlados.
- Chromium local mostró los paneles de cliente y de MUTAVIA a 360, 390, 768 y 1440 píxeles de ancho sin desbordamiento horizontal ni errores de página. Se utilizaron respuestas locales, sin tráfico al proyecto real.

## Límites

No se envían correos, no se registra un pago y responder no activa ni renueva una membresía. Faltan la validación con Auth alojado y dispositivos físicos, la política de conservación, la aprobación de las tarifas, la aceptación contractual y la conciliación. Verificar antes del piloto que la cuenta privada esté configurada y que exista un responsable de revisar la bandeja. No publicar por integrar la rama sin los controles de salida.
