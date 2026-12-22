# Olivo · Pruebas manuales de dispositivos y navegadores

El 22 de diciembre de 2026 se completó la cobertura de dispositivos prevista por el [plan de publicación](../preparacion-20261215.md).

| Entorno | Resultado del usuario | Detalle disponible |
| --- | --- | --- |
| iPhone con Safari | Satisfactorio | Cuatro pasos completados, sin pendientes ni fallos |
| Android | Satisfactorio | Confirmación general, sin navegador ni versión informados |
| Microsoft Edge | Satisfactorio | Confirmación general, sin sistema operativo ni versión informados |

## Detalle de iPhone con Safari

El usuario compartió el resultado de la guía de Olivo. Las cuatro comprobaciones se marcaron como «Funciona», sin fallos ni pasos pendientes en este equipo. El modelo de iPhone y las versiones de iOS y Safari no se informaron.

| Perfil | Recorrido de la guía | Resultado informado |
| --- | --- | --- |
| Cliente | Carta y QR | Funciona |
| Propietario | Agenda de mesas | Funciona |
| Propietario | Nueva reserva | Funciona |
| Garzón | Mis propinas | Funciona |

## Alcance

El resultado corresponde a la [guía del piloto](../../../scripts/staging/pilot.js). El paso de nueva reserva comprueba la advertencia de capacidad y la conservación del nombre al actualizar. Termina cancelando el borrador sin guardarlo. El resultado de «Mis propinas» corresponde al ejemplo del piloto. La conciliación de datos reales se controla por separado.

La versión activa del piloto al recibir el informe era [3c57fd1](https://github.com/nicolasvalenciah1-hue/Turnia/commit/3c57fd109f31a0d31770fb509095d1bc289a3799), con [validación automática #373](https://github.com/nicolasvalenciah1-hue/Turnia/actions/runs/51171522194). El informe manual no incluye un identificador de compilación.

## Cierre del control de dispositivos

Se registraron las confirmaciones generales de Android y Edge por separado del desglose de iPhone. La prueba manual cubre la experiencia del piloto. La apertura de Reservas en producción sigue sujeta a los demás controles del [expediente interno](../pilot-internal-20261222.json).
