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

La migración aditiva nueva es `20261209140654_release_reservation_hardening.sql`. No reescribe filas ni habilita servicios. Los escenarios de PostgreSQL usan identidad Auth y tablas Storage sintéticas; no son una restauración completa de Supabase. Deno local no acredita el gateway alojado, CAPTCHA, entrega al buzón ni pagos de Mercado Pago.

## Estado real de módulos

| Módulo | Clasificación de esta entrega | Pendiente para esta ampliación |
|---|---|---|
| Turnos, propinas, Excel, soporte | Implementado; regresión local/PGlite y PostgreSQL nativo | Smoke alojado y respaldo productivo restaurable antes del lanzamiento |
| Carta y QR | Ya publicado; regresión automatizada | Subcategorías; carga real de fotos y móviles físicos |
| Registro y consentimiento | Implementado; probado con simulación y PostgreSQL local | Recuperación de confirmaciones caducadas, nueva suscripción, política aprobada, CAPTCHA/buzón real |
| Campañas y automatizaciones | Implementado; pruebas simuladas/locales | Interfaz de aprobación, cuotas globales del proveedor, operación y entregabilidad |
| Cupones | Implementado; canje concurrente en PostgreSQL local | Recorrido de garzón con Auth real y piloto |
| Reservas internas | Implementado; PostgreSQL local, concurrencia y UI simulada | Roles de recepción, prueba alojada, dispositivos |
| Solicitudes y correo de reservas | Implementado; simulación y puertas HTTP Deno | CAPTCHA, correo, cron y conciliación reales |
| Plano interactivo | Pendiente | Editor y accesibilidad; no confundir tarjetas de mesas con plano |
| Garantías/Mercado Pago | Probado en simulación, NO operativo | Holds, checkout y webhook integrados, sandbox real, conciliación y devoluciones |
| Planes | Catálogo y límites parciales implementados | Renovación/facturación, derechos completos, precios aprobados |
| Administración MUTAVIA | Paneles existentes conservados | Consola SaaS integral, consumo e ingresos conciliados |
| Legal | Borradores para revisión | Identidad contractual, responsables, plazos, menores y revisión jurídica |
| Staging alojado | Pendiente | No se identificó un proyecto separado activo |

## Infraestructura y seguridad observadas

Render sirve `dist` desde main y despliega automáticamente al integrar. Su comando observado solo revisa app.js y sw.js; no sustituye CI. No fusionar #54 sin autorización. Supabase productivo usa PostgreSQL 17.11; pruebas locales usan 17.12. El historial remoto de migraciones difiere de los nombres locales: no ejecutar reset ni aplicar todo el directorio a producción.

La consulta posterior a la solicitud de staging mostró únicamente la rama predeterminada `main`, cuyo project_ref es el productivo. **No usarla como staging.** No se obtuvo un resultado final verificable de aquella solicitud; comprobar facturación y estado antes de repetir una creación.

Asesores productivos: protección de contraseñas filtradas deshabilitada; 11 funciones públicas SECURITY DEFINER requieren revisión individual; pg_net en public; 4 advertencias de políticas permisivas múltiples; índices de claves foráneas pendientes. Tablas privadas sin políticas pueden ser intencionales cuando no hay grants directos. No eliminar índices ni permisos por una advertencia sin probar sus consumidores.

Referencias: https://supabase.com/docs/guides/auth/password-security#password-strength-and-leaked-password-protection y https://supabase.com/docs/guides/database/database-linter .

## Respaldos y límites

El primer bundle provenía de un clon superficial y su restauración detectó un commit faltante. Se descargó el historial completo y se generó un nuevo bundle; restaurado en repositorio bare, HEAD 5a50a768724c951ef34e2fcfe477a16323b1771e y git fsck --full sin objetos faltantes. SHA-256 del bundle completo: a71c83e1920770d13a61ea8433a1663a0ea5dcb84d4b0ffbb652cb801c019593. El historial original permanece en GitHub. Esto respalda código, **no** usuarios, base de datos ni fotos. Falta obtener respaldo de base y Storage con retención y restauración comprobadas en staging. No se extrajeron datos personales al repositorio. No declarar listo para producción sin ese control.

## Ejecución

`npm ci --ignore-scripts`, `npm test`, `npm run test:postgres`, `npm run check:edge`, `npm run test:edge-runtime`, `npm audit --audit-level=high`.

La CI incorpora los controles nuevos. Los resultados de una ejecución final deben consultarse en el PR, no inferirse del texto de esta auditoría. Los archivos de evidencia se generan localmente; los logs públicos no deben incluir secretos o datos de clientes.

Consultar [manuales](manuales.md), [despliegue y reversión](despliegue.md), [borradores legales](legal-borradores.md) y [costos](costos.md).
