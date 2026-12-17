# Piloto de restaurantes y consola privada · 17 de diciembre de 2026

Se detectó que seleccionar 90 días en el flujo anterior creaba una invitación habitual pendiente de pago. Esa opción conserva su comportamiento. La prueba requiere una elección independiente en el panel privado. El servidor fija 90 días, importe cero y estado de prueba. No recibe del navegador importes, plazos ni derechos. Solo la cuenta de plataforma autorizada para Notificaciones puede emitirla y consultar la consola. La concesión y las consultas se auditan sin copiar el correo, el código ni el contenido de tickets.

El alta existente crea el restaurante. Al asignarlo a la autorización de una nueva prueba, en la misma transacción se vincula el período a Piloto versión 1. El registro de clientes queda desactivado. Si Marketing se habilita más adelante, rigen los límites del plan y del proveedor. Al expirar, Marketing conserva los contactos y las bajas. Esta modificación no suspende automáticamente el acceso al historial o a las propinas.

## Comprobaciones repetibles

- node tests/staging-baseline-check.cjs ejecutó las trece migraciones en PostgreSQL local. En un ensayo adicional de la última migración se compararon una membresía pagada y una jornada sintéticas antes y después. Los datos coincidieron y la reversión transaccional retiró la función nueva. No se usó el respaldo privado.
- Dos conexiones compitieron por el mismo correo normalizado y se creó una sola invitación de prueba. Se comprobaron la cuenta confirmada, el rechazo de un usuario distinto y del segundo canje, el alta de un solo local, el plazo y el importe, el rechazo de la repetición y la reposición tras revocación. La invitación ordinaria de 90 días mantuvo su estado pendiente y su importe histórico.
- Se comprobaron los límites de 250 contactos y 500 intentos promocionales mensuales en el plan. Entraron 250 de 251 contactos sintéticos. Tras simular el vencimiento de los derechos de Marketing se rechazaron las altas y promociones y se conservó la posibilidad de baja. No se enviaron 500 mensajes.
- La consola excluyó equipos independientes y contabilizó una sola vez una cuenta con acceso a dos restaurantes activos. Se verificaron el historial, la prioridad del período vigente frente a una renovación futura, las restricciones para administradores secundarios, la revocación y el registro de consultas.
- node tests/owner-notifications-check.cjs, node tests/marketing-admin-check.cjs, node tests/invitation-email-check.cjs y node tests/ui-check.cjs ejecutaron pruebas locales de interfaz con respuestas controladas. Incluyen buscador, filtros, paginación, alertas de consumo, condiciones del invitado y descarte de respuestas tardías al salir.

## Límites y reversión

Las invitaciones de prueba son para nuevos propietarios. Se comprueban correo normalizado, cuenta y antecedentes disponibles. Los alias de correo no equivalen a una identidad legal. La lista se pagina en el navegador y la consulta del historial se hace bajo demanda. Evaluar paginación de servidor antes de ampliar la cartera. El estado del contrato no prueba un cobro. Los datos de usuarios de Auth son sintéticos y no se probó el envío externo.

Antes de publicar, verificar las tres últimas migraciones en Supabase aislado, Auth real, correo, controles antiabuso, condiciones legales y dispositivos. Confirmar el alcance del piloto. Si hace falta revertir tras un despliegue, retirar la emisión de nuevas pruebas y conservar en servidor invitaciones existentes, períodos, controles y auditoría. Revisar las invitaciones pendientes antes de volver al cliente anterior y garantizar que el invitado conoce sus condiciones. No borrar ni desactivar contratos vigentes para deshacer la interfaz.
