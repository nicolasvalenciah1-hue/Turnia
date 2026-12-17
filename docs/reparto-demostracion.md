# Explicación del reparto y demostración

En Reparto, selecciona una jornada clásica guardada y abre «¿Cómo se calculó el reparto?». El panel suma los importes guardados por área y muestra las horas de cada persona sobre el total del área. Si la participación cambia, se muestran horas ponderadas. Si la proporción difiere del pago guardado por un peso o más, se conserva el pago histórico y se omite esa proporción. Las propinas especiales siguen separadas. Esta vista no modifica el reparto flexible ni los permisos de Mi propina.

La compilación de pruebas con `npm run build:staging` añade «Explorar Turnia sin cuenta» al acceso y genera demo.html en la salida de pruebas. Abre una pestaña independiente con datos ficticios en memoria, sin llamadas al servidor. Recargar reinicia la sesión de ejemplo. El sitio de producción no incorpora este acceso.

Para ensayar localmente ejecuta `node scripts/presentacion/build.cjs ../Turnia-Reparto-Demo.html`. Abre el archivo en el navegador y pulsa «Siguiente · Reparto». En Olivo, Camila recibe $15.600 por 4 de las 20 horas de garzones. El área recibe $78.000. El código QR del ejemplo contiene texto.

Pruebas locales con `node tests/presentacion-check.cjs`, `node tests/staging-build-check.cjs` y `npm test`. Antes de publicar, verificar visualmente en móvil y escritorio y comprobar el detalle con una cuenta autorizada de pruebas.
