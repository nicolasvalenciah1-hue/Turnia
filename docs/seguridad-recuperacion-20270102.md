# Turnia · Comprobación del 2 de enero de 2027

La migración isolate_turnia_privileged_rpc_implementations se aplicó al proyecto existente. Las 11 funciones públicas delegan con los privilegios de quien llama. La implementación mantiene sus verificaciones en propina_private y ese esquema debe permanecer fuera de los esquemas expuestos en la API. Verificar tras cada migración los avisos de Supabase, las firmas, los permisos de ejecución y los flujos de sesión. No se cambiaron las reglas de acceso a tablas.

El asesor sigue marcando pg_net en public. No admite traslado directo y hay una tarea activa que usa llamadas HTTP. Coordinar con Supabase una ventana de mantenimiento antes de una eventual reinstalación, comprobar dependencias, permisos y cola y validar el envío tras el cambio. La protección contra contraseñas filtradas requiere un plan compatible. Los avisos informativos de RLS sin políticas no justifican abrir el acceso.

## Ensayo aislado de agenda

Desde la raíz, como usuario sin privilegios, usar Linux, PostgreSQL 17 en PATH, OpenSSL, Node y pg 8.23.1. Para instalar el cliente fuera del repositorio y ejecutar:

    deps=$(mktemp -d)
    npm install --prefix "$deps" --ignore-scripts --no-audit pg@8.23.1
    NODE_PATH="$deps/node_modules" bash tests/booking-recovery.sh

El script crea un clúster temporal en loopback con una clave aleatoria, usa el esquema de pruebas sin datos de clientes y lo borra al salir. Verifica 20 solicitudes superpuestas, 20 reintentos, capacidad de 19 mesas y 72 plazas, rechazo de otras 19 solicitudes y comparación tras pg_dump y pg_restore en una segunda base. Las solicitudes pendientes ocupan plazas temporalmente. No mide la latencia real de red o CAPTCHA.

## Respaldo lógico de aplicación en un equipo autorizado

El script scripts/backup-turnia.sh requiere Linux, age 1.2 o superior, pg_dump y pg_restore del servidor o compatibles. Usar un servicio libpq con conexión directa o de sesión a la base correcta, SSL con verificación y credenciales protegidas fuera de Git. Revisar que la cuenta de respaldo pueda leer todas las tablas del alcance. Preparar una identidad age dedicada fuera del proyecto y conservar una copia de la clave separada del archivo. Sin ella no se recupera el respaldo.

    umask 077
    mkdir -p "$HOME/turnia-copias" "$HOME/turnia-claves"
    age-keygen -o "$HOME/turnia-claves/respaldo.agekey"
    export PGSERVICE=turnia_respaldo
    export TURNIA_BACKUP_DIR="$HOME/turnia-copias"
    export TURNIA_AGE_IDENTITY="$HOME/turnia-claves/respaldo.agekey"
    bash scripts/backup-turnia.sh

Crear la clave una sola vez. El script cifra el volcado antes de escribirlo, comprueba que se puede descifrar y que el índice incluye las tablas de reservas. Solo cubre public, propina_private, turnia_* y el historial de migraciones. No incluye cuentas de Auth, archivos de Storage, secretos, tareas de cron ni configuración de servicios. Mantener respaldo independiente de esos componentes. No guardar copias en Git ni publicarlas en Render.

Programar solo en un equipo autorizado después de validar la primera copia. Comprobar cada ejecución y conservar copias cifradas en almacenamiento separado. Para ensayar la recuperación usar una instancia aislada que tenga los roles, extensiones, Auth y Storage necesarios, sin envíos ni cobros activos. La base de ensayo debe incluir los usuarios ficticios o recuperados de Auth y sus claves referenciadas antes de restaurar las tablas que dependen de ellos. Si el esquema public ya existe vacío, omitir solo su creación con la lista de abajo. Si no existe, conservar esa entrada. Revisar la lista, los propietarios y los permisos antes de aplicar. No restaurar encima de producción.

    set -o pipefail
    lista=$(mktemp)
    age -d -i "$TURNIA_AGE_IDENTITY" "$ARCHIVO" | pg_restore --list | sed '/ SCHEMA - public /d' > "$lista"
    less "$lista"
    age -d -i "$TURNIA_AGE_IDENTITY" "$ARCHIVO" | pg_restore -L "$lista" --exit-on-error --single-transaction --dbname=service=turnia_ensayo

Validar recuentos, políticas, titulares, permisos, agenda y acceso entre restaurantes antes de dar por recuperada una copia. Al cierre de la revisión solo se probó el respaldo con datos sintéticos. No hay una conexión de exportación ni destino privado externo configurados en este entorno.
