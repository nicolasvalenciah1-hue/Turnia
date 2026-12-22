# Seguridad y recuperación del piloto · 22 de diciembre de 2026

La carta ya está publicada en la revisión `c5c5bd0`. La propuesta completa continúa en borrador. El manifiesto distingue 1 migración publicada de 16 pendientes y 9 funciones de Reservas y Marketing pendientes de publicación.

## Permisos

Se aplicó la migración `20261222214000_private_rpc_implementations.sql` solo en el proyecto del piloto de Olivo. Supabase la registró con la versión `20261222213730`. Al comparar entornos, identificarla por su nombre y contenido para evitar repetirla.

Se conservaron las comprobaciones de usuario en el esquema privado. Las diez funciones públicas ahora se ejecutan con los permisos de quien las llama. Se comprobaron firmas, tipos de retorno, permisos y volatilidad de los diez pares. Ningún usuario anónimo recibió acceso. El recuento de funciones SECURITY DEFINER de public ejecutables por authenticated pasó de diez a cero en pruebas.

Se iniciaron dos sesiones de prueba después del cambio, una de propietario y una de lectura. Se verificaron cuenta, membresía, restricciones de notificaciones y pagos de prueba. Se cerraron ambas sesiones locales. El control de PostgreSQL también cubrió la denegación entre equipos y los permisos de edición.

Continúa el aviso de [protección de contraseñas filtradas](https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection). El informe de Supabase también incluye [tablas con RLS sin políticas](https://supabase.com/docs/guides/database/database-linter?lint=0008_rls_enabled_no_policy). Conservar las restricciones de las tablas privadas. Revisar las políticas antes de conceder accesos.

## Recuperación

Se compararon 34 conjuntos de datos con producción y se cotejaron las cuatro fotos por ruta y contenido. Se reutilizaron las filas coincidentes del 15 de diciembre, conservando la fecha de origen. El respaldo cifrado actualizado incluye el catálogo, los permisos y el inventario del día 22. Solo cambiaron las dos definiciones de carta al comparar los catálogos. Conservar la llave existente por separado. No adjuntar archivos privados al repositorio.

Desde una carpeta local protegida con la revisión de esta propuesta, Python 3 con cryptography y las dependencias de prueba instaladas, usar las rutas privadas correspondientes.

```bash
set -o pipefail
python scripts/verify-backup.py "$COPIA" "$LLAVE"
python scripts/verify-backup.py "$COPIA" "$LLAVE" --pipe | node scripts/rehearse-upgrade.cjs
```

El verificador autenticó el archivo y rechazó una llave vacía. El ensayo restauró 30 tablas, aplicó 16 migraciones y las revirtió. El cotejo conservó los campos originales de las 625 filas y la conciliación. No había cierres especiales reales para contrastar. Solo se restauraron referencias de Auth. Queda pendiente comprobar la recuperación integral del servicio y actualizar la copia al publicar.

El segundo comando devuelve 1 por dos controles del piloto. La identidad de prueba sigue vinculada y hay un intento de sandbox pendiente. En una transacción local, quitar la asignación resolvió solo el primer control. Se revirtió el ensayo y se compararon nuevamente las filas. Contrastar el estado con el proveedor antes de modificar el intento. No se cambió ningún pago, cuenta ni asignación en producción.

## Servicios externos

En Olivo, seis funciones rechazaron la solicitud de prueba con 403, la baja sin token respondió 400 y la recepción de eventos de correo respondió 503. Esto comprueba la respuesta ante solicitudes incompletas. Falta probar la entrega con remitente verificado y eventos válidos. La configuración desactiva las reservas públicas, el envío y las campañas. No había presupuesto de envío ni colas activas. El control estricto de club devolvió falso por la aplicación de límites de plan en los dos locales de prueba. Se mantuvo esa restricción.

Antes de abrir el acceso público, revisar la versión que se publicará, la recuperación, los avisos y el consentimiento. Probar CAPTCHA, remitente, entrega, rebotes y bajas en un entorno controlado. Dominio y cobros se mantienen fuera de esta entrega.
