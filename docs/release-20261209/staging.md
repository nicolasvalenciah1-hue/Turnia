# Entorno temporal alojado — preparación

Nicolás autorizó hasta tres días de pruebas con el costo de rama previamente cotizado (USD 0,01344/h). Al intentar crearla, Supabase respondió `PaymentRequiredException`: Branching requiere Pro. No se contrató Pro ni se creó una rama pagada. La cotización inicial por hora no acreditaba elegibilidad del plan.

Se cotizó un proyecto separado en la organización Mutavia: USD 0 mensual. Se creó `turnia-staging-temporal`, ref `nyqbftnnbdqiiipvkixo`, región us-east-2, PostgreSQL 17.12.0.002. get_project confirmó ACTIVE_HEALTHY. Inventario inicial: sin tablas de aplicación en public/propina_private. No se copiaron usuarios ni información productiva.

Producción sigue siendo `kfaolqnrqlypoyzkejlt`; no confundir referencias. El nuevo proyecto es solo infraestructura de pruebas para el mismo código Turnia, no un reemplazo de la aplicación. No se desplegó frontend, no se habilitaron correos ni pagos, y todavía no están aplicadas las migraciones de la aplicación. Su creación NO equivale a pruebas funcionales aprobadas en staging.

Se programó una tarea de pausa, conservando datos sintéticos, para 2026-12-12 20:27:28 America/Santiago. La tarea debe comprobar la identidad exacta antes de pausar y verificar el resultado. Una tarea programada no es un límite duro de facturación; en este caso el proyecto está cotizado en cero y no se autorizaron mejoras pagadas.

## Siguiente comprobación

El repositorio no contiene una migración basal única que reconstruya toda producción: las migraciones iniciales parten de tablas preexistentes. Reconciliar la estructura necesaria antes de migrar el entorno vacío. No usar el stub Auth de las pruebas locales como sustituto de Supabase Auth. Conservar el origen de cada definición y evitar copiar cron, secretos, datos reales o servicios habilitados desde producción.

Preparar una instalación reproducible y después aplicar el código y migraciones bajo prueba. Verificar Auth, RLS, Storage, gateway Edge y recorridos con identidades sintéticas. Las pruebas de correo/CAPTCHA y pagos requieren configuración separada y no deben declararse realizadas por disponer de una base activa.
