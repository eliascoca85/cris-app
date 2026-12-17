# CRISOY App

App móvil (Flutter, Android) de CRISOY para el trabajo en calle y en planta: **vendedores, distribuidores y almacén**. Consume la API `/api/v1` del backend Next.js desplegado en Vercel por el canal APP (`Authorization: Bearer`, con refresh de sesión).

Las reglas de negocio están todas en el backend; la app solo muestra y envía lo que la API permite según los permisos del usuario.

## Ejecutar

Por defecto la app usa el backend de producción, `https://crisoy-web.vercel.app` (en `lib/config.dart`):

```bash
flutter pub get
flutter run
```

Para probar contra otro servidor (por ejemplo `next dev` en tu PC, desde el teléfono en la misma red):

```bash
flutter run --dart-define=API_URL=http://192.168.0.10:3000
```

## Generar el APK

```bash
flutter build apk --release
```

El archivo queda en `build/app/outputs/flutter-apk/app-release.apk`.

## Qué ve cada rol

Las pestañas y botones dependen de los **permisos** que devuelve el inicio de sesión, no del nombre del rol. Si el Administrador cambia los permisos de un rol en el panel web, la app se adapta en el siguiente inicio de sesión.

| Pestaña | Permiso | Uso |
|---|---|---|
| Mi jornada / Jornadas | `jornadas.ver` | Jornada del vehículo: carga, transbordo, cambio de vehículo, ventas del día y cierre con conteo. Abrir jornada requiere `jornadas.gestionar`; cerrar, `jornadas.cerrar`. |
| Ventas | `ventas.ver` | Lista con filtro «Solo hoy» activo por defecto (se quita para ver todas) y por estado. Nueva venta desde el stock del vehículo (con GPS), cliente en un solo campo (al escribir aparecen los registrados que coinciden; si no existe se registra), cobro en efectivo o QR (con el nombre del titular del depósito, obligatorio), retiros aunque ya esté pagada (avisa cuánto efectivo devolver). Mientras la venta esté abierta se pueden agregar o quitar productos aunque ya esté cobrada; al cobrarla, la app pregunta si se cierra. |
| Clientes | `clientes.ver` | Solo los clientes propios del vendedor (el Administrador los asigna en el panel): búsqueda, ficha, alta y edición con foto y ubicación (`clientes.gestionar`). |
| Almacén | `inventario.ver`, `produccion.ver`, `granel.ver` o `insumos.ver` | Existencias por lote con ajuste y reproceso, ajustes, producción con vista previa y turriles, botellas en proceso, aceite a granel (recepción y medición) e ingreso de insumos. |

Permisos por defecto:

- **Vendedor / Distribuidor:** su jornada, ventas, cobros y clientes. El botón **Vender** del menú inferior abre una venta en su jornada abierta. No cierran la jornada: la cierra el Administrador (no tienen `jornadas.cerrar`).
- **Almacenero:** abrir jornadas y cargar vehículos, inventario, producción, granel e insumos.
- **Administrador:** todo. **Socio:** solo consulta.

Los pagos QR quedan «por verificar» hasta que el Administrador encuentra en el extracto el depósito del titular indicado y lo confirma en el panel web.

## Contraseña olvidada

En el ingreso, «¿Olvidó su contraseña?» pide el usuario o el correo y solicita el enlace al backend (`POST /auth/recuperar`). El enlace llega por correo, vence en 15 minutos y abre la página web donde se crea la nueva contraseña, que sirve para la app y la web. Sin correo registrado, la restablece el Administrador en el panel.

## Estructura

```
lib/
  config.dart            API_URL
  api/                   cliente HTTP (tokens, errores, subida a Cloudinary) y sesión
  util/                  formato (Bs, litros, fechas) y dispositivo (GPS, cámara)
  widgets/               componentes comunes y lista de cantidades
  pantallas/
    jornadas/            jornada, apertura, carga/transbordo, cierre
    ventas/              ventas, nueva venta, detalle, cobro
    clientes/            lista, ficha, formulario, selector
    almacen/             existencias, ajustes, producción, granel, insumos
```

## Documentación del backend

En el repositorio `crisoy`:

- `docs/flujos.md`: flujos del negocio (jornada, venta, cobro, cierre, producción).
- `docs/stack.md`: stack, API y canales WEB/APP.
- `docs/panel-administrativo.md`: lo que hace el Administrador en la web.
