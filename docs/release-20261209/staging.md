# Entorno temporal alojado — cierre verificado

Nicolás autorizó hasta tres días de pruebas con el costo de rama previamente cotizado (USD 0,01344/h). Al intentar crearla, Supabase respondió `PaymentRequiredException`: Branching requiere Pro. No se contrató Pro ni se creó una rama pagada. La cotización inicial por hora no acreditaba elegibilidad del plan.

Se cotizó un proyecto separado en la organización Mutavia: USD 0 mensual. Se creó `turnia-staging-temporal`, ref `nyqbftnnbdqiiipvkixo`, región us-east-2, PostgreSQL 17.12.0.002. get_project confirmó ACTIVE_HEALTHY. Inventario inicial: sin tablas de aplicación en public/propina_private. No se copiaron usuarios ni información productiva.

Producción sigue siendo `kfaolqnrqlypoyzkejlt`; no confundir referencias. El nuevo proyecto es solo infraestructura de pruebas para el mismo código Turnia, no un reemplazo de la aplicación. Se instalaron la estructura basal, Marketing, Reservas, hardening y recuperación/revisión comercial. Se desplegaron nueve funciones Edge con autenticación propia, sin configurar proveedores ni habilitar envíos o pagos. El sitio estático de QA se desplegó en Render desde a847085 con compilación aislada y despliegue automático desactivado. Se observaron acceso y registro en Chrome sin completar un alta.

El 12 de diciembre de 2026 se verificó la pausa del proyecto temporal (INACTIVE) y la suspensión de turnia-staging-qa-20261210 (suspended). No se eliminaron recursos ni se activaron mejoras de pago.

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

## Validación del 15 y 16 de diciembre de 2026

Se cotizó un proyecto separado a USD 0 mensual en Mutavia y se creó `turnia-validacion-20261215`, ref `ugcmnzhgxxomyzlscfjp`. Se cargaron el esquema aislado, Storage y las diez migraciones de la versión actual. Las tres cuentas son sintéticas y fueron confirmadas mediante Auth Admin sin correo. La función temporal de creación responde HTTP 410.

La [evidencia alojada](evidence/staging-20261216.txt) cubre aislamiento entre restaurantes, publicación y traslado de productos conservando foto/precio/QR, concurrencia e idempotencia de reservas, autorización y revocación de recepción, restricciones de configuración y revisión comercial de campañas. Los nueve endpoints Edge nuevos rechazaron solicitudes anónimas sin configuración. El ensayo transaccional en la base alojada cubrió además propinas especiales, espera y cupones. No hubo envíos ni pagos.

La interfaz del propietario se ejecutó en Chromium a 390 píxeles con HTML local y solicitudes Auth/RPC transmitidas por HTTPS al proyecto alojado. La primera ejecución detectó que una respuesta tardía de membresía abría la guía sobre la agenda elegida. El cambio conserva la navegación y vuelve a comprobar los permisos. La repetición pasó. No se comprobó un nuevo sitio alojado en Render ni Safari o Android físicos.

El proyecto nuevo se pausó el 16 de diciembre conservando sus datos y versiones. Los recursos anteriores permanecen detenidos. No reactivar ningún entorno como efecto de ejecutar las pruebas. `tests/hosted-staging-check.py` ahora identifica exclusivamente el nuevo proyecto y requiere un entorno autorizado activo con fixtures compatibles. El archivo de resultados incluye operaciones ejecutadas en dos sesiones, con el control del gateway completado por separado.

La revisión automática de Supabase señaló tablas privadas sin políticas directas, funciones SECURITY DEFINER ejecutables por authenticated y protección de contraseñas filtradas desactivada. Las tablas privadas están destinadas al acceso mediante funciones con permisos y aislamiento comprobados. Mantener revisión individual de las funciones y configurar la protección de Auth antes del lanzamiento según la disponibilidad del plan. No se contrató una ampliación.

Quedan pendientes CAPTCHA y correo real de extremo a extremo, proveedores, pruebas físicas, revisión jurídica, pagos integrados en sandbox y recuperación completa de los servicios gestionados. La prueba alojada parcial no autoriza publicar todo el PR.

La migración de reintentos del 16 de diciembre se agregó después de pausar el proyecto. Su validación está documentada en [pruebas locales de reintentos y correo](evidence/reintentos-20261216.md).

## Validación alojada del 22 de diciembre de 2026

La [evidencia del piloto](evidence/staging-20261222.md) actualiza el estado anterior de las migraciones 11 a 15 e incluye la migración 16. Se usó exclusivamente el proyecto de prueba `turnia-control-20261222` con identificador `srxwrfzdkyibbnjtxezk`. Se corroboró su estado INACTIVE después de pausar. No se reactivó ninguno de los proyectos anteriores. La herramienta de construcción de pruebas y el validador de integridad rechazan también esta referencia cerrada.

La configuración inicial de Storage reutilizó solo la declaración de bucket y su política de inserción del módulo de carta. El esquema base ya incluía la validación de ruta. Esos preparativos no forman parte de las 16 migraciones de actualización. No reinstalar tablas ni duplicar el bucket en producción.
