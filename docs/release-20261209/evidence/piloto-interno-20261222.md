# Turnia · Comprobación del piloto interno

22 de diciembre de 2026 · MUTAVIA GROUP · PR #54

**Se mantiene la versión publicada.** La corrección del consentimiento está en [la rama de desarrollo](https://github.com/nicolasvalenciah1-hue/Turnia/commit/ccc2d109a0c1341b75c186b4f0042424b968117f). El manifiesto cubre 117 archivos. La base publicada de referencia es `cddbfd2625abcc63556e08fed6850cb11f784d50`. No fusionar automáticamente al pasar las pruebas.

## Resultado por área

| Área | Resultado verificado | Límite |
| --- | --- | --- |
| Membresías | En el [ensayo alojado](staging-20261222.md) se probaron invitación de 90 días, aceptación concurrente, cambio y renovación de evaluación. | Contratos y cobros excluidos. |
| MUTAVIA | El acceso delegado a notificaciones y el rechazo a otros perfiles pasaron en PostgreSQL aislado. La consulta de consumo pasó en Supabase de pruebas. | La cola no confirma recepción en el buzón. |
| Carta, club y reservas | Se corrigió la restauración de la casilla comercial al recargar en Firefox. El aviso de reservas se vuelve a pedir al buscar horarios. Ambas decisiones se limpian al abandonar la página o volver desde la caché de navegación. | Esta revisión de las páginas públicas se probó localmente. La validación alojada anterior cubre el servidor sin cambios. |
| Móvil | 15 combinaciones de motor y tamaño de pantalla con interacción táctil emulada. | Faltan teléfonos físicos, Safari de iPhone, Android, Edge y escaneo real de QR. |
| Privacidad y permisos | Se probaron los diez puntos de entrada públicos privilegiados previstos para usuarios autenticados, incluidos creación de equipo, áreas y perfil comercial. | La prueba local usa roles y usuarios de ensayo. Sigue pendiente la revisión de políticas heredadas, configuración de Auth y avisos de Supabase. |
| Calidad | PostgreSQL nativo, Deno, suite de la aplicación, conciliación, restauración histórica y reversión de las migraciones. | Faltan restauración gestionada y aceptación operativa de datos actuales. |
| Preparación | [Expediente interno](../pilot-internal-20261222.json) y [procedimiento](../preparacion-20261215.md). | Publicación bloqueada. El acceso público requiere controles adicionales. |

## Reproducir la prueba de la carta

En un entorno aislado con Python, Playwright 1.62.0 y sus navegadores instalados, ejecutar `python3 tests/public-browser-check.py`. Para usar un ejecutable compatible ya instalado se puede indicar `TURNIA_CHROMIUM_PATH`, `TURNIA_WEBKIT_PATH` o `TURNIA_FIREFOX_PATH`. Las solicitudes se interceptan en el navegador. Los datos, las respuestas de la API y el CAPTCHA son de prueba. La prueba usa los archivos originales de dist.

| Motor | Anchos en píxeles | Pasaron |
| --- | --- | --- |
| WebKit 26.5 | 320, 360, 390, 768, 1440 | 5 de 5 |
| Firefox 153.0 | 320, 360, 390, 768, 1440 | 5 de 5 |
| Chromium 143.0.7499.0 | 320, 360, 390, 768, 1440 | 5 de 5 |

Con el club y las solicitudes desactivados, la carta se pudo filtrar sin mostrar esos accesos. Al habilitarlos en las respuestas de prueba, se marcó el consentimiento y se recargó. Antes del cambio Firefox lo conservaba. Después quedó desmarcado en los tres motores. Omitir el club no envió el formulario. Dos horarios idénticos produjeron una opción. La solicitud con aviso de privacidad quedó pendiente y no incluyó autorización comercial. No hubo desbordamiento horizontal ni errores de página en los pasos comprobados.

## Respaldo y reversión en aislamiento

Se contrastaron las huellas de 25 archivos del respaldo cifrado del 15 de diciembre, incluidas cuatro fotografías. Se restauraron 625 filas de 30 tablas en PostgreSQL 17 local, con referencias mínimas de usuarios. Se reconstruyeron 50 claves externas y cuatro disparadores. Se cotejaron los valores de los campos originales y el número de repeticiones de cada fila en ambas direcciones al restaurar, después de las 16 migraciones y después de deshacer la transacción. No se detectaron diferencias.

Para repetir, verificar el origen, la clave y el inventario del respaldo en un espacio privado. Desde la raíz, suministrar el archivo verificado `data.json` por la entrada estándar privada de `node scripts/rehearse-upgrade.cjs`. No pasar secretos como argumentos, no adjuntar el respaldo a GitHub ni usar datos reales en CI. La base temporal se elimina al terminar. El script devuelve un código distinto de cero ante diferencias o controles pendientes, aunque el ensayo de restauración haya terminado correctamente.

Esta prueba cubre la transacción SQL antes de confirmar cambios. No acredita la recuperación de contraseñas, sesiones, MFA, políticas de Storage, objetos en el servicio gestionado ni cambios posteriores al 15 de diciembre. Tras una migración ya confirmada, seguir el procedimiento de reversión de la versión y preservar escrituras posteriores.

## Conciliación y servicios externos

- [Conciliación](../../../scripts/reconcile-tip-ledger.sql) de solo lectura en el respaldo local y en la base publicada. Los importes calculados cuadraron con los fondos registrados por local, día y modalidad. AM y PM se agrupan cuando comparten la distribución diaria. En ambos casos hubo registros históricos y **ningún cierre especial**. Las columnas de control de cierres sin datos no acreditan un reparto especial real. La prueba sintética detectó un peso trasladado entre beneficiarios aunque el total no variara, y otro cambio de un peso en el fondo del día.
- [Control interno](../../../scripts/check-internal-pilot.sql) de ocho resultados booleanos para ejecutar con visibilidad completa después de las 16 migraciones en una copia aislada. Siete pasaron sobre la copia histórica. El indicador `sandbox_identity_clear` detectó una identidad de prueba asignada. La consulta limitada a indicadores existentes en producción confirmó que hay una comprobación previa disponible para una cuenta de prueba y que los interruptores de checkout y activaciones están apagados. La consulta devolvió únicamente indicadores y no inició operaciones de pago. Revisar la asignación con el responsable antes de abrir el piloto. El script no altera la configuración.
- Verificar aparte los ejecutores programados, las funciones externas y la configuración de correo. El control SQL excluye el correo de soporte preexistente. Conservar la posibilidad de darse de baja. No activar envíos, cobros ni solicitudes públicas por el resultado de este informe.

## Controles para la ventana de publicación

El responsable operativo debe registrar fecha, revisión, dispositivo y resultado de las pruebas físicas. Comprobar la carta con cámara, volver desde el navegador, revisar filtros, confirmar que las casillas estén vacías y contrastar jornada, historial y Excel con un cierre conocido. Usar datos sintéticos para reservas y club.

Antes de solicitar autorización, revisar los [borradores](../legal-borradores.md) con asesoría jurídica y completar las identidades, canales, finalidades y plazos aplicables. Confirmar el destino y la línea base, obtener un respaldo actualizado y restaurar los servicios gestionados en aislamiento. Contrastar totales y asignaciones con los responsables. Actualizar el expediente con referencias verificables. Mantener la protección de la rama principal durante todo el proceso.

## Verificación automática del código

La ejecución [#363 de GitHub Actions](https://github.com/nicolasvalenciah1-hue/Turnia/actions/runs/50981172442) terminó correctamente en la revisión de código `ccc2d109a0c1341b75c186b4f0042424b968117f`. También se repitieron desde la raíz `npm test`, `npm run test:postgres`, `npm run check:edge`, `npm run test:edge-runtime` y `npm audit --audit-level=high`. Los cinco comandos finalizaron con código cero. La auditoría de dependencias informó cero vulnerabilidades conocidas en esa ejecución. Los nueve endpoints se probaron en Deno local con conexiones externas bloqueadas.

La prueba de navegadores, la lectura de totales publicados y la recuperación privada se ejecutaron aparte de GitHub Actions. El estado de la revisión documental posterior se consulta en los [controles del PR](https://github.com/nicolasvalenciah1-hue/Turnia/pull/54/checks).
