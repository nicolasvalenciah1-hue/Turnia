# Turnia — auditoría de preparación, 9 diciembre 2026

**Entrega parcial; NO autoriza publicar.** Fuente auditada: `5a50a768724c951ef34e2fcfe477a16323b1771e`, rama `feature/turnia-marketing`, PR #54. Producción observada: `cddbfd2625abcc63556e08fed6850cb11f784d50`. No se aplicaron estas migraciones a producción, no se enviaron mensajes y no se activaron cobros.

## Correcciones y pruebas nuevas

| Hallazgo | Corrección | Evidencia reproducible |
|---|---|---|
| Editar reserva lanzaba ReferenceError: idsFor fuera de alcance | Helper compartido por render y manejador de edición | `tests/reservations-ui-check.cjs` abre, modifica y guarda una reserva existente |
| Permisos comprobados antes de esperar bloqueo de restaurante | Revalidación después de adquirir bloqueo | Dos conexiones; revocación mientras el segundo operador espera |
| Hora repetida de Chile podía elegirse silenciosamente | Rechazo de horarios ambiguos de inicio/fin y exclusión de resultados de disponibilidad | Prueba PostgreSQL encuentra próxima hora repetida y verifica rechazo |
| Error unknown de TypeScript en soporte | Extraer message solo de Error | Deno check de todas las funciones y regresión de soporte |
| ws vulnerable en dependencia de pruebas | Actualización del lockfile | npm audit; no implica que la web estática sirviera un servidor ws |
| Activos de prueba apuntaban a producción | Generador staging con rechazo de proyecto/clave productiva y salida separada | tests/staging-build-check.cjs |
| Suite solo PGlite/Node no probaba carreras reales | PostgreSQL nativo, dos conexiones, Deno HTTP con salida de red bloqueada | npm run test:postgres / test:edge-runtime |

La primera migración aditiva de la auditoría es `20261209140654_release_reservation_hardening.sql`. No reescribe filas ni habilita servicios. Los escenarios de PostgreSQL usan identidad Auth y tablas Storage sintéticas; no son una restauración completa de Supabase. Deno local no acredita el gateway alojado, CAPTCHA, entrega al buzón ni pagos de Mercado Pago.

## Continuación: consentimiento y revisión comercial

Se añadieron dos migraciones aditivas: `20261209194835_marketing_consent_recovery.sql` y `20261209195211_marketing_review_console.sql`. No se aplicaron a producción.

- Registro repetido: recupera enlaces caducados o fallidos mediante solicitud explícita; nueva suscripción exige confirmar de nuevo. Máximo tres solicitudes por contacto/24 horas y 50 por restaurante/10 minutos; espera mínima de diez minutos. No reenvía mientras hay un enlace vigente o trabajo en curso. Las respuestas por cuota/contacto son genéricas.
- El formulario público no sobrescribe nombre/cumpleaños de un contacto existente ni levanta supresión por rebote. Conserva los enlaces de baja y archiva intentos previos; los webhooks tardíos siguen resolviendo el contacto correcto. Cada intento explícito tiene clave de idempotencia propia.
- Campañas y reglas: botón Revisar abre el contenido guardado en servidor, condiciones del cupón y programación. Propietario/administrador puede aprobar o retirar aprobación. La revisión queda ligada a la versión; la base rechaza contenido cambiado mientras el revisor esperaba. Cambiar descuento o anticipación de cumpleaños retira su aprobación automáticamente. Registro de actor y snapshot privado. No exige dos personas distintas; no se presenta como segregación de funciones.
- Aprobar no habilita servicios externos. Retirar aprobación no puede retirar correos ya entregados ni detener con certeza una llamada al proveedor en curso.
- Evidencia adicional: `tests/marketing-recovery-check.cjs`, `tests/marketing-review-check.cjs`, ampliación de pruebas SQL/Edge y carreras en PostgreSQL nativo. `evidence/*-current.txt` contiene la ejecución de esta continuación; revisar su salida y CI del commit final.

## Estado real de módulos

| Módulo | Clasificación de esta entrega | Pendiente para esta ampliación |
|---|---|---|
| Turnos, propinas, Excel, soporte | Implementado; regresión local/PGlite y PostgreSQL nativo | Smoke alojado y respaldo productivo restaurable antes del lanzamiento |
| Carta y QR | Base publicada; subcategorías implementadas y probadas localmente | Validación alojada de subcategorías; interfaz y móviles físicos |
| Registro y consentimiento | Implementado; probado con simulación y PostgreSQL local | Política aprobada, CAPTCHA/buzón real, gestión de derechos y retención |
| Campañas y automatizaciones | Implementado; cuotas compartidas probadas en PostgreSQL local | Operación, configuración de cuotas y entregabilidad alojadas |
| Cupones | Implementado; canje concurrente en PostgreSQL local | Recorrido de garzón con Auth real y piloto |
| Reservas internas | Base probada por API en staging; recepción delegada implementada y probada localmente | Validación alojada de recepción, recorrido completo de interfaz y dispositivos |
| Solicitudes y correo de reservas | Implementado; simulación y puertas HTTP Deno | CAPTCHA, correo, cron y conciliación reales |
| Plano interactivo | Implementado por casillas y probado localmente | Validación alojada y dispositivos; no incluye arrastre |
| Garantías/Mercado Pago | Probado en simulación, NO operativo | Holds, checkout y webhook integrados, sandbox real, conciliación y devoluciones |
| Planes | Catálogo y límites parciales implementados | Renovación/facturación, derechos completos, precios aprobados |
| Administración MUTAVIA | Paneles existentes conservados | Consola SaaS integral, consumo e ingresos conciliados |
| Legal | Borradores para revisión | Identidad contractual, responsables, plazos, menores y revisión jurídica |
| Staging alojado | Pausado tras seis bloques de pruebas API aprobados | Interfaz autenticada, recorridos completos y proveedores pendientes |

## Infraestructura y seguridad observadas

Render sirve `dist` desde main y despliega automáticamente al integrar. Su comando observado solo revisa app.js y sw.js; no sustituye CI. No fusionar #54 sin autorización. Supabase productivo usa PostgreSQL 17.11; pruebas locales usan 17.12. El historial remoto de migraciones difiere de los nombres locales: no ejecutar reset ni aplicar todo el directorio a producción.

La rama temporal no pudo crearse: Supabase requiere Pro para Branching. Tras autorización de hasta tres días, se comprobó una alternativa cotizada en USD 0 y se creó un proyecto aislado saludable: `nyqbftnnbdqiiipvkixo`. No se contrató Pro ni se creó la rama pagada. La estructura y los módulos nuevos están instalados; seis bloques de API/Auth/Storage/gateway pasaron con datos sintéticos. El 12 de diciembre se verificaron la pausa de Supabase y la suspensión del sitio QA en Render. Ver [estado y límites de staging](staging.md).

Asesores productivos: protección de contraseñas filtradas deshabilitada; 11 funciones públicas SECURITY DEFINER requieren revisión individual; pg_net en public; 4 advertencias de políticas permisivas múltiples; índices de claves foráneas pendientes. Tablas privadas sin políticas pueden ser intencionales cuando no hay grants directos. No eliminar índices ni permisos por una advertencia sin probar sus consumidores.

Referencias: https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection y https://supabase.com/docs/guides/database/database-linter .

## Respaldos y límites

El primer bundle provenía de un clon superficial y su restauración detectó un commit faltante. Se descargó el historial completo y se generó un nuevo bundle; restaurado en repositorio bare, HEAD 5a50a768724c951ef34e2fcfe477a16323b1771e y git fsck --full sin objetos faltantes. SHA-256 del bundle completo: a71c83e1920770d13a61ea8433a1663a0ea5dcb84d4b0ffbb652cb801c019593. El historial original permanece en GitHub. Esto respalda código, **no** usuarios, base de datos ni fotos. Falta obtener respaldo de base y Storage con retención y restauración comprobadas en staging. No se extrajeron datos personales al repositorio. No declarar listo para producción sin ese control.

## Ejecución

`npm ci --ignore-scripts`, `npm test`, `npm run test:postgres`, `npm run check:edge`, `npm run test:edge-runtime`, `npm audit --audit-level=high`.

La CI incorpora los controles nuevos. Los resultados de una ejecución final deben consultarse en el PR, no inferirse del texto de esta auditoría. Los archivos de evidencia se generan localmente; los logs públicos no deben incluir secretos o datos de clientes.

Consultar [manuales](manuales.md), [despliegue y reversión](despliegue.md), [borradores legales](legal-borradores.md) y [costos](costos.md).


## Demostración del 15 de diciembre

Ejecutar `node scripts/presentacion/build.cjs ../Turnia-Demo.html` desde la raíz para generar un archivo autónomo. El exportador usa el cliente de esta rama y reemplaza la conexión por datos ficticios en memoria. La política de contenido impide las conexiones y no se registra el service worker. El artefacto generado se mantiene fuera de dist. Probar con `node tests/presentacion-check.cjs` o `npm test`.

El botón Siguiente recorre la liquidación de $120.000, el cierre semanal, la carta de Olivo, la agenda, los contactos, una campaña y el canje OLIVO15. Reiniciar descarta los cambios. El QR contiene el menú como texto de ejemplo. Para mostrar el formulario opcional, elegir Ver como cliente y abrir el club. Solo admite correos ficticios @example.invalid. La inscripción queda pendiente. La agenda admite cambios locales y los cupones se simulan en memoria. No usar estas cifras como datos comerciales ni esta prueba como validación de servicios, pagos, control de concurrencia o RLS.

En Chrome se revisaron el recorrido de escritorio y vistas a 360, 375 y 390 px. Se corrigió en la rama la falta de separación del nombre y el tamaño del grupo en Reservas y se adaptó la agenda móvil a tarjetas. Falta probar en equipos físicos. El PR sigue separado de producción.

## Incorporaciones del 14 de diciembre de 2026

La agenda incorpora filtros, plano por casillas y estado de correos de reservas. Marketing añade control compartido de envíos. La carta incorpora subcategorías opcionales con conservación de productos y QR. Estas ampliaciones pertenecen a la rama de desarrollo y tienen pruebas locales; no están incluidas en la evidencia del entorno alojado pausado. Consultar las últimas secciones de los documentos de carta, Marketing y Reservas para migraciones y límites. El estado de esta tabla no acredita publicación de las ampliaciones.
