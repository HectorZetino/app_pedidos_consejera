# Mis pedidos

App de pedidos por catálogo para Android y web (Flutter + Supabase). El detalle
de las reglas está en [PLANO.md](PLANO.md); aquí está cómo ponerla a andar.

Hechas: etapas 1 a 5 del plano. Falta la 6 (APK firmado y web publicada).

## 1. Revisar Flutter

```bash
flutter --version
```

Hace falta **3.47 o más nueva**. Si tienes una anterior: `flutter upgrade`.

## 2. Preparar Supabase (una sola vez)

1. Crea un proyecto en supabase.com.
2. En **SQL Editor**, pega y ejecuta estos dos archivos, en este orden:
   - `supabase/migrations/0001_inicial.sql`
   - `supabase/migrations/0002_permisos_y_ajustes.sql`
3. En **Authentication > Users**, crea tu usuario de prueba. Crea aparte el de ella:
   cada cuenta ve solo sus propios datos.
4. En la configuración de **Authentication**, desactiva el registro de cuentas nuevas.
5. Copia la **URL del proyecto** y la **clave publishable** (o anon).

No ejecutes en Supabase nada de `supabase/pruebas/`: es solo para probar en una
base local.

## 3. Conectar la app

Copia `config.example.json` con el nombre `config.json` y pon ahí la URL y la
clave pública. Ese archivo no se sube a GitHub.

La `service_role` nunca va aquí. Si la pones por error, la app no arranca y te avisa.

## 4. Correrla

```bash
flutter pub get
flutter run -d chrome --dart-define-from-file=config.json
```

En el teléfono, conectado por USB con la depuración activada:

```bash
flutter devices
flutter run -d ID_DEL_TELEFONO --dart-define-from-file=config.json
```

## 5. Crear el APK

```bash
flutter build apk --release --dart-define-from-file=config.json
```

Queda en `build/app/outputs/flutter-apk/app-release.apk`.

Por ahora sale firmado con la llave de pruebas de tu computadora: sirve para
probar, no para entregárselo a ella. En la etapa 6 se firma con una llave propia.
Android no deja actualizar una app firmada con otra llave: habría que
desinstalarla y volverla a instalar. Los datos no se pierden, porque están en Supabase.

## 6. Pruebas

```bash
flutter analyze
flutter test
```

Los seis casos de saldos del plano están en `supabase/pruebas/casos_saldos.sql`.
Para correrlos hace falta un Postgres local **vacío**:

```bash
createdb prueba_pedidos
psql -d prueba_pedidos -f supabase/pruebas/00_supabase_simulado.sql
psql -d prueba_pedidos -f supabase/migrations/0001_inicial.sql
psql -d prueba_pedidos -f supabase/migrations/0002_permisos_y_ajustes.sql
psql -d prueba_pedidos -f supabase/pruebas/casos_saldos.sql
```

## Qué cambió respecto al plano

La migración 0001 es la del plano, sin tocar. Lo demás va en la 0002:

- **Permisos.** Desde 2026 Supabase ya no abre a la app las tablas nuevas. Sin
  estos permisos, la app no podría leer ni guardar nada. No se da permiso de
  borrar, porque pedidos y abonos se anulan.
- **Reintentos.** `crear_pedido` recibe el id del pedido. Si la señal se corta
  justo después de guardar y ella toca Guardar otra vez, no se duplica.
- **`v_resumen` y `v_productos_usados`.** Los números de Inicio y las sugerencias
  con el último precio.
- **`orden`** en `pedido_detalle`, para que los productos salgan como los escribió.

Lo que interpreté donde el plano no decía:

- **"Te deben"** suma solo a quienes deben; un saldo a favor de otra clienta no lo rebaja.
- **"Entregué todo"** marca lo que ya llegó, no lo que sigue por llegar.
- **"Entregado sin pagar"** son los pedidos entregados completos que aún tienen algo pendiente.
- **"Debe de lo entregado"** es lo entregado menos todos sus abonos, como en el
  caso 6. Por eso puede salir Q0 aunque un pedido entregado aparezca pendiente:
  sus abonos cubrieron antes otro pedido más viejo que no ha recibido.
- Una clienta desactivada que todavía debe sigue saliendo en "Me deben".

## Dónde está cada cosa

| Carpeta | Qué tiene |
|---|---|
| `lib/pantallas` | Las pantallas y los formularios |
| `lib/datos` | Lectura y guardado en Supabase, CSV y WhatsApp |
| `lib/nucleo` | Montos, fechas, errores, colores y configuración |
| `supabase/migrations` | Lo que se ejecuta en Supabase |
| `test` | Pruebas de la app |
