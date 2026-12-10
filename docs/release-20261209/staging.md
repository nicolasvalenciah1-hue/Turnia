# Entorno temporal alojado — preparación

Nicolás autorizó hasta tres días de pruebas con el costo de rama previamente cotizado (USD 0,01344/h). Al intentar crearla, Supabase respondió `PaymentRequiredException`: Branching requiere Pro. No se contrató Pro ni se creó una rama pagada. La cotización inicial por hora no acreditaba elegibilidad del plan.

Se cotizó un proyecto separado en la organización Mutavia: USD 0 mensual. Se creó `turnia-staging-temporal`, ref `nyqbftnnbdqiiipvkixo`, región us-east-2, PostgreSQL 17.12.0.002. get_project confirmó ACTIVE_HEALTHY. Inventario inicial: sin tablas de aplicación en public/propina_private. No se copiaron usuarios ni información productiva.

Producción sigue siendo `kfaolqnrqlypoyzkejlt`; no confundir referencias. El nuevo proyecto es solo infraestructura de pruebas para el mismo código Turnia, no un reemplazo de la aplicación. Se instalaron la estructura basal, Marketing, Reservas, hardening y recuperación/revisión comercial. Se desplegaron nueve funciones Edge con autenticación propia, sin configurar proveedores ni habilitar envíos o pagos. La vista web está en preparación.

Se programó una tarea de pausa, conservando datos sintéticos, para 2026-12-12 20:27:28 America/Santiago. La tarea debe comprobar la identidad exacta antes de pausar y verificar el resultado. Una tarea programada no es un límite duro de facturación; en este caso el proyecto está cotizado en cero y no se autorizaron mejoras pagadas.

## Siguiente comprobación

El repositorio no contiene una migración basal única que reconstruya toda producción: las migraciones iniciales parten de tablas preexistentes. Reconciliar la estructura necesaria antes de migrar el entorno vacío. No usar el stub Auth de las pruebas locales como sustituto de Supabase Auth. Conservar el origen de cada definición y evitar copiar cron, secretos, datos reales o servicios habilitados desde producción.

Preparar una instalación reproducible y después aplicar el código y migraciones bajo prueba. Verificar Auth, RLS, Storage, gateway Edge y recorridos con identidades sintéticas. Las pruebas de correo/CAPTCHA y pagos requieren configuración separada y no deben declararse realizadas por disponer de una base activa.

## Instalación y evidencia — 10 de diciembre

Se restauró solo estructura: 30 tablas, 110 funciones, tres vistas, restricciones, índices, triggers y ACL/RLS de la aplicación. Auth, Storage, extensiones y gateway pertenecen al Supabase real. La tabla de cron, secretos, flags y datos productivos no se copiaron. El validador de fotos apunta exclusivamente al proyecto temporal.

Fuentes reproducibles: `scripts/staging/schema-baseline.sql` y `scripts/staging/menu-public-schema.sql`; después las cinco migraciones de ampliación (Marketing, Reservas, hardening de reservas, recuperación y revisión). Bucket público de fotos con límite de 5 MiB y política de inserción por restaurante, equivalente al módulo de carta existente. El bootstrap rechaza una base con restaurantes existentes; nunca aplicarlo sobre producción.

La primera comprobación alojada detectó que faltaba el esquema separado `turnia_menu_public`. Se agregó el lector existente con sus grants restringidos y se amplió la prueba local para ejecutar el lector como anónimo. No era un fallo del lector en producción. La primera solicitud de migración de Reservas fue rechazada sin motivo; tras la autorización explícita del usuario se aplicó correctamente.

Se crearon tres identidades sintéticas usando Auth Admin, confirmadas para pruebas sin enviar correos, y dos restaurantes ficticios. Un puente temporal limitado a esas identidades y a este proyecto se desactivó inmediatamente después; responde HTTP 410. Contraseñas y sesiones quedan fuera del repositorio. Esto no acredita la entrega de verificación de correo ni el alta comercial completa.

`tests/hosted-staging-check.py` pasó seis bloques contra HTTPS real; evidencia en `evidence/staging-hosted.txt`:

1. Login de tres identidades con Supabase Auth.
2. RLS: cada propietario ve su local; trabajador personal y propietario de otro local no administran la carta.
3. Foto real en Storage, rechazo a otros roles, borrador privado, publicación y pausa conservando código QR.
4. Dos solicitudes simultáneas para una mesa: solo una confirmada. Dos reintentos con la misma clave: misma reserva. Rechazo a personal sin permiso y a otro restaurante.
5. Contactos protegidos, RPC de servicio rechazado al propietario y aprobación por versión con rechazo de revisión obsoleta.
6. Gateway real de nueve Edge Functions: rechazo sin permisos/configuración; endpoint temporal de fixtures cerrado.

No equivalen a la prueba completa de los 22 recorridos solicitados. Siguen pendientes interfaz alojada/dispositivos, registro con email y CAPTCHA, campañas y entregabilidad, cupones completos en staging, pagos sandbox y respaldo/restauración de datos productivos.
