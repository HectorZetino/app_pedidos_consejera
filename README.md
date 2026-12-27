# app_pedidos_consejera

**PediDelita**: app para llevar pedidos por catálogo. Quién pidió qué, qué falta
entregar y quién debe. Hecha en Flutter para Android y web.

![Pantallas de la app con datos inventados](docs/pantallas.png)

## Dónde se guardan los datos

En el propio equipo: en el teléfono, dentro de la app; en la web, dentro del
navegador. No hay cuentas ni contraseñas y nada se sube a internet. Eso implica:

- **El teléfono y la web no comparten datos.** Cada uno lleva los suyos.
- **Quitar la app o borrar los datos del navegador los elimina.**
- Por eso está **Ajustes > Respaldo**: guarda todo en un archivo y lo restaura en
  el mismo equipo o en otro. Restaurar reemplaza lo que haya; no mezcla.

- **En iPhone**, Safari puede borrar los datos de una página si pasa una semana
  sin usarse. Antes de anotar pedidos, toca Compartir > **Agregar a inicio** y abre
  la app siempre desde ese ícono, que guarda sus datos aparte de los de Safari.

La página se puede abrir con solo tener el enlace, pero quien la abra ve una app
vacía, con sus propios datos.

## Publicar en GitHub

Cada vez que se sube algo a `main`, GitHub revisa la app, corre las pruebas,
publica la web y crea el APK. Se ve en la pestaña **Actions**.

**Una sola vez**, para activar la página: **Settings > Pages > Build and
deployment > Source**, elige **GitHub Actions**. Luego, en **Actions > Publicar**,
toca **Run workflow**.

La web queda en `https://hectorzetino.github.io/app_pedidos_consejera/`.

## Instalar el APK

1. En **Actions**, abre la última ejecución de **Publicar** que terminó bien.
2. Abajo, en **Artifacts**, descarga el archivo `.apk`. Hay que haber entrado a GitHub.
3. Pásalo al teléfono, ábrelo y acepta instalar apps de ese origen.

### La llave para poder actualizar

Android solo instala una versión nueva encima de la anterior si las dos llevan la
misma firma. Mientras no pongas una llave propia, cada APK sale con una firma
distinta (su nombre termina en `SIN-LLAVE`). Para actualizar habría que guardar un
respaldo, quitar la app, instalar la nueva y restaurar.

Para una prueba rápida está bien así. **Antes de que se use con pedidos reales, crea la llave:**

1. En PowerShell, crea la llave fuera del proyecto. Te pide una contraseña:

   ```powershell
   mkdir "$HOME\llaves"
   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -keystore "$HOME\llaves\mis-pedidos.jks" -alias mispedidos -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Mis pedidos"
   ```

2. Copia la llave como texto al portapapeles:

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\llaves\mis-pedidos.jks")) | Set-Clipboard
   ```

3. En GitHub, **Settings > Secrets and variables > Actions > New repository secret**,
   crea dos:
   - `LLAVE_BASE64`: pega lo que copiaste.
   - `LLAVE_CLAVE`: la contraseña que elegiste.

Guarda una copia del archivo `.jks` y de la contraseña en un lugar seguro. Si se
pierden, ya no se puede actualizar la app instalada. Nunca los subas al repositorio.

## Trabajar en tu computadora

Hace falta Flutter **3.47 o más nuevo** (`flutter --version`).

```bash
flutter pub get
flutter run -d chrome
flutter analyze
flutter test
```

`flutter run -d chrome` abre un navegador temporal: los datos se borran al cerrarlo.

## Detalles que el plano no decía

- **Llegada y entrega** se tocan en cada producto para elegir el día. Hoy o antes
  cuenta como llegado o entregado; un día futuro es solo una fecha prevista, sale en
  Inicio como "Próximas fechas" y no cambia nada hasta tocar "Ya llegó" o "Ya lo entregué".
- **Calendario** muestra cada día las llegadas, entregas, pedidos y abonos. Un punto
  hueco es algo previsto que todavía no se marca. Lo anulado y lo cancelado no sale.
- **"Te deben"** suma solo a quienes deben; un saldo a favor de otra clienta no lo rebaja.
- **"Entregué todo"** marca lo que ya llegó, no lo que sigue por llegar.
- **"Entregado sin pagar"** son los pedidos entregados completos que aún tienen algo pendiente.
- **"De lo ya entregado"** es lo entregado menos todos los abonos, como en el caso 6
  del plano. Puede salir Q0 aunque un pedido entregado aparezca pendiente: los
  abonos cubrieron antes otro pedido más viejo que no se ha recibido.
- Una clienta desactivada que todavía debe sigue saliendo en "Me deben".

## Dónde está cada cosa

| Carpeta | Qué tiene |
|---|---|
| `lib/pantallas` | Las pantallas y los formularios |
| `lib/datos/local` | Guardado en el equipo, cuentas de saldos y respaldo |
| `lib/datos/supabase` | La misma app contra Supabase, apagada (ver [docs/SUPABASE.md](docs/SUPABASE.md)) |
| `lib/nucleo` | Montos, fechas, errores, diseño y configuración |
| `assets/marca`, `docs/marca` | El logo; de ahí salen los íconos de Android y de la web |
| `assets/letra` | La letra Figtree, de licencia libre (OFL) |
| `test` | Pruebas |

Las reglas del negocio están en [PLANO.md](PLANO.md).
