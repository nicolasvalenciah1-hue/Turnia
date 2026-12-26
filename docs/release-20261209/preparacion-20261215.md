# Turnia · Control de lanzamiento

## 25 de diciembre de 2026

La [agenda interna](evidence/reservas-internas-20261225.md), la carta QR y el [editor de campañas](evidence/campanas-20261225.md) están publicados. El manifiesto identifica catorce archivos SQL ya aplicados. Quedan cinco migraciones y nueve funciones para la entrega completa. Las cifras anteriores son históricas. La apertura comercial de #54 sigue pendiente.

## 23 de diciembre de 2026

En esa fecha quedaban 18 migraciones pendientes de producción. La [última revisión](evidence/confirmacion-recuperacion-20261223.md) vuelve a comprobar el aviso al confirmar por correo. La migración anterior vincula cada solicitud de reserva o de inscripción al texto mostrado, local, finalidad, enlace y versión. Un cambio de aviso exige revisarlo de nuevo. Los registros históricos quedan intactos. Recibir una solicitud de inscripción no autoriza el envío de campañas. Sigue vigente el paso de confirmación por correo.

Para cambiar el contenido de una política aunque se conserve la URL, actualizar también `privacy_version` en Reservas o `consent_version` en Marketing. Conservar cada versión del documento enlazado. El registro guarda el texto breve del formulario y el enlace, no una copia del documento externo.

Con ambos formularios cerrados, aplicar la migración, actualizar las funciones de entrada y después el cliente. Comprobar en aislamiento el rechazo de avisos antiguos, las bajas, los reintentos y el estado de las colas. Mantener desactivada la captación hasta validar los proveedores, textos y recuperación. Si falla la actualización, conservar los formularios cerrados y los comprobantes existentes.

## Historial de diciembre

**Actualización del 22 de diciembre.** La [carta se publicó por separado](evidence/carta-publicada-20261222.md). El [control de seguridad y recuperación](evidence/seguridad-recuperacion-20261222.md) incluye la nueva migración de permisos. El manifiesto actualizado identifica las 16 migraciones pendientes. Las cifras y la versión del 15 que siguen son históricas.

**Decisión de salida pendiente. Mantener #54 en borrador.** El ensayo de recuperación de datos de la aplicación y la comprobación de integridad del candidato pasaron. El piloto alojado se probó con datos sintéticos. Siguen pendientes la recuperación integral, los proveedores y la autorización de apertura.

## Versiones y alcance

- Render sirve `dist` de `main` en el despliegue `dep-dcccqebtqb8s73b1bps0`, revisión `cddbfd2625abcc63556e08fed6850cb11f784d50`. La integración a main activa la publicación. El comando observado solo comprueba app.js y sw.js. El archivo render.yaml no acredita que el proveedor haya adoptado su configuración.
- El candidato inicial de la aplicación fue `acaef3bae0e5693eca9dd08f8ad11cd0a20b2915` con [validación automática 353](https://github.com/nicolasvalenciah1-hue/Turnia/actions/runs/49644344899). Desde la raíz, ejecutar `node scripts/check-release-20261215.cjs`. Comprueba las huellas actuales de 113 archivos y el inventario contra [el manifiesto](candidate-20261215.json). Cualquier cambio en esos archivos exige una revisión del candidato.
- Supabase registra 62 migraciones. Las últimas corresponden a soporte personal, cierre de propinas especiales y carta digital. Las fechas del registro y los nombres locales no siempre coinciden. No aplicar el directorio completo ni repetir la instalación inicial. Se verificaron las estructuras y funciones existentes contra una restauración local.

## Recuperación comprobada

Se obtuvo una instantánea lógica en una consulta de solo lectura y se cotejaron en otra consulta las huellas SHA-256 de los datos, las referencias de cuenta y el inventario de objetos. Se verificó cada imagen por tamaño y huella de Storage. Las copias y la llave están fuera de Git. No registrar nombres, correos, importes, claves ni identificadores de clientes en la evidencia pública.

Se abrió el archivo cifrado final, se validaron las huellas de sus archivos y se restauraron las 30 tablas de aplicación en PostgreSQL 17 local y efímero. Se reconstruyeron las relaciones, permisos, políticas, disparadores de la aplicación y funciones. El análisis de restricciones admitió únicamente la normalización de paréntesis redundantes de una expresión AND. Se ensayaron las diez migraciones en orden. La comparación JSONB ordenada por tabla dio igualdad completa antes y después. Se revirtió la transacción de ensayo y se comprobó la ausencia de las tablas creadas.

La copia contiene referencias de usuarios para las relaciones. Excluye contraseñas, sesiones, MFA, secretos, programación de tareas y configuración gestionada completa. No se restablecieron cuentas reales ni se cargaron fotos en un bucket alojado. Confirmar recuperación del proveedor y actualizar la copia inmediatamente antes del corte. No importar la copia privada en QA compartida.

## Procedimiento de salida

1. Repetir la comprobación de integridad, CI y revisión del SHA final del PR, del SHA en producción y del registro de migraciones. Si cambió alguno, reconciliar antes de continuar.
2. Usar exclusivamente un nuevo entorno aislado autorizado. La plantilla SQL conserva un marcador histórico del entorno cerrado. Generarla fuera del directorio publicado mediante `node scripts/staging/schema.cjs` con TURNIA_STAGING_URL definida. Revisar la salida y usarla solo en una base de pruebas vacía. El generador y la compilación de pruebas rechazan producción y el proyecto retirado. Aplicar el lector público de menú en ese entorno. El script hosted-staging-check.py está restringido a la validación del 15 de diciembre, ya pausada. Consultar el registro antes de preparar otra prueba.
3. Ensayar en el entorno aislado las entradas de pendingSQL en el orden exacto del manifiesto. Probar autenticación de dos restaurantes, permisos de recepción y revocación, edición de carta y fotos, QR sin registro, solicitudes simultáneas, correos a buzón autorizado, CAPTCHA y baja. Cubrir Safari en iPhone, Android y Edge. Mantener pagos, campañas y procesos automáticos apagados.
4. Las nueve funciones pendingEdge son nuevas respecto al inventario alojado. Configurar y verificar únicamente las aprobadas para cada módulo. Conservar las funciones existentes, incluidas las de pago ajenas a este cambio. Revisar autenticación por función y límites. No activar endpoints de clientes sin sus correspondientes comprobaciones del proveedor, revisión legal y canales de gestión.
5. Tras la autorización del alcance y del SHA, actualizar el respaldo y verificarlo. Aplicar solo migraciones pendientes aprobadas, comprobar permisos, datos y funciones compatibles antes de integrar la interfaz. Separar los módulos no aprobados en una entrega revisada. No fusionar todo el PR para publicar solo una parte.
6. Verificar el SHA desplegado, el dominio, el acceso de propietario y trabajador, el historial y las sumas de propinas. Probar el enlace público y el QR existentes. Abrir un piloto solo para locales autorizados. Detener ante diferencias de datos, acceso indebido, duplicados o errores de autorización.

## Reversión

Si falla una validación antes del despliegue, mantener la versión vigente. Si ya se desplegó, detener altas y envíos nuevos del módulo afectado, preservar bajas y solicitudes existentes, retirar autorizaciones de recepción si corresponde y recuperar el despliegue conocido de Render. Conservar las tablas y documentos nuevos. No revertir el validador de carta si ello daña subcategorías guardadas. Reconciliar el código de main antes de otra publicación automática. Ante daño de datos, restaurar la copia en aislamiento, comparar cambios posteriores y aprobar por separado la recuperación selectiva. El ensayo transaccional local no prueba la reversión de Render ni una restauración completa de Supabase.

## Actualización del 16 de diciembre

Las [pruebas alojadas ampliadas](staging.md) pasaron con la revisión anterior y las diez primeras migraciones. Se corrigió el cambio de pantalla provocado por la respuesta tardía de membresía y se actualizaron las huellas del manifiesto. La revisión base se conserva como antecedente. El commit que contiene el manifiesto y sus pruebas identifica el candidato actualizado.

El entorno `turnia-validacion-20261215` se pausó conservando datos sintéticos. El sitio QA anterior permanece suspendido. No hay publicación nueva en Render. Los controles externos pendientes descritos en staging.md continúan bloqueando la aprobación completa. Para publicar un subconjunto se requiere preparar su alcance y validar sus dependencias.

## Corrección posterior al ensayo alojado del 16 de diciembre

La referencia anterior es [843a978](https://github.com/nicolasvalenciah1-hue/Turnia/commit/843a978384e0e33154b91a67467dd39f97f61e38). La revisión de reintentos incluyó once migraciones. La undécima, 20261216213000_booking_request_retries.sql, actualiza una función existente sin cambiar las tablas. No volver a ejecutar las diez primeras donde ya se hayan aplicado. El ensayo de restauración del 15 y la evidencia alojada anterior cubren solo las diez primeras.

El [registro de pruebas](evidence/reintentos-20261216.md) precisa qué se verificó en local. Antes de habilitar solicitudes, repetir en el entorno aislado la validación del último SQL, las funciones y la interfaz con proveedores de prueba. Si hay que detener este cambio, deshabilitar solicitudes y envíos, mantener bajas y enlaces de gestión operativos y conservar las solicitudes existentes. Se puede recuperar la interfaz previa con el control de reintentos del servidor activo. Evitar reponer el comportamiento que acusaba recibo de datos distintos.

## Control de correo de Reservas y Marketing del 17 de diciembre

El manifiesto actual contiene doce migraciones. Aplicar 20261216220000_shared_mail_budget.sql después de la de reintentos y antes de activar los procesos de envío. Requiere el permiso privado de Notificaciones ya existente. Actualizar el proceso de correo de Reservas y la interfaz en la misma entrega, con envíos desactivados durante el cambio. No insertar presupuestos automáticamente ni activar procesos al instalar.

La [validación local y el inventario de proveedores](evidence/cuotas-20261217.md) complementan las pruebas alojadas iniciales. Ensayar de nuevo las migraciones 11 y 12 antes de la salida. Si falla el panel, se puede restaurar la interfaz anterior manteniendo los límites de servidor. Si falla un proceso, detener las nuevas reclamaciones y conservar colas, intentos y bajas. Evitar restaurar el proceso de Reservas anterior sin detenerlo, ya que no interpreta el aplazamiento por falta de cuota.

## Alta de prueba y panel privado del 17 de diciembre

La migración 13 es 20261217163000_owner_memberships.sql. Requiere los permisos privados de Notificaciones, las invitaciones y membresías originales, pgcrypto en extensions, el catálogo con Piloto versión 1 y las doce migraciones anteriores. Verificar en aislamiento la definición de las funciones de alta y las condiciones de Piloto antes de aplicar. Instalar el SQL antes de la interfaz, que ahora consulta las condiciones de invitación. Confirmar la asignación del propietario, probar invitaciones ordinarias y de prueba, verificar el historial y los controles de acceso. El manifiesto actual incluye 114 archivos. El ensayo alojado sigue pendiente para las migraciones 11, 12 y 13.

Ante fallos, suspender la emisión de nuevas pruebas, mantener los registros y revisar los códigos pendientes. Revertir los archivos de interfaz en conjunto y mantener las comprobaciones de servidor. Evitar que el cliente anterior acepte pruebas sin informar sus condiciones. Ver [alcance y reversión](evidence/membresias-20261217.md).

## Solicitudes de membresía del 17 de diciembre

El inventario de la rama pasa a 115 archivos y 14 migraciones. Aplicar 20261217174000_membership_requests.sql después de las anteriores en aislamiento y antes de la interfaz. Verificar permisos con tres cuentas, solicitudes simultáneas, cambio de local, retirada y respuestas. Comprobar que los datos de contrato y las colas de envío permanecen intactos. Las migraciones 11 a 14 aún requieren validación alojada.

Para revertir la interfaz, restaurar juntos app.js, index.html y styles.css del candidato anterior. Conservar las solicitudes y la auditoría. Si se precisa detener las operaciones, restringir la ejecución de las dos funciones de solicitudes sin modificar los accesos de las demás funciones. [Resultados y límites](evidence/solicitudes-plan-20261217.md).

## Candidato del 17 de diciembre · control 1 a 7

Esta sección sustituye los recuentos de las notas anteriores. Se verifican 116 archivos, 15 migraciones pendientes respecto de la base observada y 9 funciones nuevas. La revisión previa a los puntos 1 a 7 es `57ec97047871234c8a0473199e647905f9ef062d`. La versión activa observada en Render sigue siendo `cddbfd2625abcc63556e08fed6850cb11f784d50`. Leer [pruebas y reservas](evidence/cierre-1-7-20261217.md). El PR sigue en borrador.

### Antes de autorizar

1. Confirmar que el origen de producción sigue en esa revisión, que las migraciones efectivamente registradas coinciden con la línea base y que los permisos y proveedores siguen iguales. Si difiere, detener y reconciliar antes de usar este manifiesto. Validar las huellas ejecutando `node scripts/check-release-20261215.cjs`.
2. En un entorno autorizado distinto de producción y de los dos proyectos cerrados, repetir las migraciones 11 a 15 tras las diez iniciales y ensayar también una instalación limpia. El último archivo es `20261217190000_plan_review_operations.sql`. Comprobar que la lista privada de evaluación queda vacía. Probar roles, acceso revocado, titular distinto, límite vigente, vencimiento y doble aceptación con datos ficticios. Verificar que un contrato con historial pagado permanece fuera de la evaluación.
3. Para el **piloto interno**, limitar el alcance a funciones internas validadas. Verificar propinas históricas, Excel, permisos, bandejas, soporte, agenda manual y carta con el club y la reserva pública desactivados. Comprobar desde un navegador sin sesión que esos formularios no están disponibles. Mantener sin habilitar los nuevos envíos, las tareas de campaña y la facturación. Preservar los servicios existentes.
4. Para **acceso público** adicional, validar en aislamiento las funciones seleccionadas, captchas, enlaces, remitente, baja por restaurante, rebotes, confirmación, reintentos y solicitudes simultáneas. No desplegar el conjunto de funciones por defecto. Revisar privacidad, recuperación gestionada y dispositivos reales para ambos alcances.
5. Preparar respaldo fresco y verificable antes de la ventana aprobada. Ensayar restauración de datos, archivos y configuración gestionada. Comparar recuentos y totales por local sin registrar datos personales. Exigir autorización de Nicolás para la versión y alcance concretos. Integrar a main activa Render. Programar y confirmar el orden de la base, las funciones autorizadas y la interfaz antes de integrar.

### Comprobación local del expediente

Ejecutar `node scripts/verify-pilot.cjs internal` o `node scripts/verify-pilot.cjs public` desde la raíz. Sin expediente, se imprimen la huella SHA-256 del manifiesto y las claves requeridas. El resultado esperado es un bloqueo. Un segundo argumento opcional identifica el JSON privado del expediente, fuera del repositorio. Debe contener `scope` con el alcance elegido, `fingerprint` con esa huella, `live` con la revisión base verificada, `payments` en falso y `checks` con un objeto por clave requerida. Cada objeto requiere `passed` verdadero y `evidence` con la referencia no vacía a la prueba o decisión. No adjuntar credenciales, correos ni respaldos.

El control verifica integridad y presencia de referencias. La autenticidad de los informes, el estado vivo y la autorización se contrastan por separado. El control no intercepta una fusión de GitHub ni sustituye la protección de ramas.

### Criterios de parada y reversión

Interrumpir ante datos cruzados, diferencias en reparto o historial, duplicación, permisos indebidos, pérdida de acceso, envíos inesperados o métricas incoherentes. Desactivar primero solo la capacidad afectada. Detener emisores nuevos y conciliar estados inciertos antes de volver a encolar. Congelar propuestas y aceptaciones restringiendo el flujo nuevo en el servidor con cambio revisado. Conservar solicitudes, períodos y auditoría. Restaurar juntos los archivos estáticos del último despliegue correcto, comprobar caché y repetir el acceso de propietario y trabajador. Mantener las migraciones aditivas compatibles. Si existe corrupción, restaurar primero a un destino aislado, comparar con las escrituras posteriores y aprobar una reparación dirigida. No ejecutar borrados ni restaurar sobre producción de forma automática.

## Revisión vigente del 22 de diciembre de 2026

Se verifican **117 archivos, 16 migraciones de actualización y 9 funciones**. Se completó la [validación alojada](evidence/staging-20261222.md) de las migraciones 11 a 15 y se probó la 16 en el mismo entorno aislado. La interfaz de dist se mantiene. El plan de publicación sigue bloqueado hasta reunir las evidencias que faltan. No se han contratado servicios, habilitado cobros o comprado un dominio.

Aplicar `20261222052000_pilot_access_indexes.sql` después de la migración 15. Antes, verificar que el esquema privado no contenga otra función homónima, que las funciones de membresía sean las revisadas y que no haya integraciones externas que dependan de la ejecución por service_role. Esta revisión deja los dos puntos de entrada públicos con privilegios del invocador y conserva los controles de identidad en el esquema privado. Probar acceso del propietario, denegación de terceros y no exposición de direcciones de facturación. El despliegue de índices en tablas con datos puede tomar bloqueos de escritura. Revisar tamaño y ventana antes de autorizar la migración.

Si falla durante la instalación, revertir la transacción sin marcar la migración como aplicada. Tras una aplicación confirmada, conservar las tablas y el historial. Si una integración legítima no funciona, detener la capacidad afectada y preparar una corrección de permisos mínima y revisada. No abrir acceso anónimo, restaurar permisos globales ni eliminar índices o períodos automáticamente. La reversión de interfaz continúa siendo independiente.

Faltan comprobar dispositivos físicos, restauración de los servicios gestionados, la copia previa al despliegue, conciliación final, revisión jurídica, observaciones de Supabase y autorización expresa para el alcance. La comprobación del proveedor de correo y CAPTCHA es adicional para formularios públicos. El control de expediente es local. Un código de salida 1 sin expediente significa que no se suministraron referencias al comando. No invalida por sí mismo los ensayos documentados.

## Cierre técnico del 22 de diciembre

Se actualizaron las dos páginas públicas y sus dos controladores para evitar que se restauren autorizaciones anteriores. Se mantiene el conjunto de 16 migraciones y nueve funciones. Usar la huella del [expediente actual](pilot-internal-20261222.json). Los controles anteriores del servidor se mantienen como evidencia de lo probado en aislamiento. La nueva interfaz requiere comprobación física.

Desde la raíz de la revisión, ejecutar `node scripts/verify-pilot.cjs internal docs/release-20261209/pilot-internal-20261222.json`. El resultado esperado es un bloqueo mientras falten referencias. Revisar el [informe del piloto](evidence/piloto-interno-20261222.md) para distinguir las pruebas automáticas, la revisión histórica y los pasos externos pendientes. La lista de comprobaciones no acredita por sí sola la vigencia de una autorización.
