# Reservas internas en producción

25 de diciembre de 2026, hora de Chile

La [entrega #56](https://github.com/nicolasvalenciah1-hue/Turnia/pull/56) está publicada en [Turnia](https://turnia-kkbm.onrender.com/). Render sirvió la revisión `559e70bcf37a9b13044ae7acc6dd434df9698c35`. Se verificó el contenido de 13 rutas de la aplicación y la carta. La [validación de la rama](https://github.com/nicolasvalenciah1-hue/Turnia/actions/runs/51880517739) y las pruebas locales finalizaron correctamente.

## Primer uso

1. Como propietario, abre **Reservas** y busca **Salones y mesas**.
2. Crea el salón, añade las mesas y define su capacidad. Elige **Nueva reserva** para registrar la primera atención.
3. En **Accesos y ajustes**, usa **Permisos de recepción** para habilitar a un trabajador vinculado. Revoca el permiso cuando deje de atender reservas.

La agenda admite cambios de estado, plano, horarios, bloqueos y espera. Las solicitudes web, el correo automático y los cobros siguen desactivados.

## Verificación y recuperación

- Se validó en una restauración local el registro de salón, mesa y reserva, sin correo pendiente. En Chromium se probó el formulario con respuestas simuladas a 375 y 1280 píxeles. Se comprobaron aislamiento, revocación y cierre de sesión. No se insertaron reservas de prueba en producción.
- Supabase aplicó los seis archivos de reservas en una transacción con versión `20261226020021` UTC. Las 19 tablas privadas tienen RLS y deniegan la lectura y escritura directas a los roles de visitante y usuario autenticado. El enlace de carta sigue sin habilitar solicitudes públicas.
- Se cotejaron los datos anteriores antes y después de aplicar la transacción. El respaldo lógico cifrado posterior incluye las tablas de reservas, referencias de usuarios y cuatro imágenes verificadas. La restauración local y la reversión de las doce migraciones restantes conservaron los campos originales y los repartos. El respaldo lógico no recupera credenciales ni sustituye la restauración administrada.
- Si hay que retirar la interfaz, restaurar la versión de Render anterior a #56, conservar el historial en Supabase y verificar el acceso a carta y propinas. No volver a ejecutar las entradas de `appliedSQL`.

## Apertura comercial pendiente

La prueba de la entrega completa conserva dos bloqueos de base de datos, `sandbox_identity_clear` y `checkout_clear`. Antes de retirar una asignación de prueba o cerrar su intento pendiente, comprobar el resultado con el proveedor. El ensayo de restauración devuelve código 1 mientras subsistan esos bloqueos. Los controles de correo, CAPTCHA, consentimiento y recuperación continúan en la revisión de #54.
