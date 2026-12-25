import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/semantics.dart' show SemanticsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'datos/local/abrir.dart';
import 'datos/local/repositorio_local.dart';
import 'datos/proveedores.dart';
import 'datos/sesion.dart';
import 'datos/supabase/repositorio_supabase.dart';
import 'nucleo/config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // En la web, que la dirección cambie al abrir un pedido o una clienta
  GoRouter.optionURLReflectsImperativeAPIs = true;
  // En la web los lectores de pantalla no ven nada hasta que se pide esto
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();

  Config.usaSupabase ? await _conSupabase() : await _enEsteEquipo();
}

Future<void> _enEsteEquipo() async {
  final DatosLocales datos;
  try {
    datos = await abrirDatosLocales();
  } catch (_) {
    runApp(
      const AppConProblema(
        'No se pudieron abrir los datos guardados en este equipo. Cierra la app '
        'y vuelve a abrirla. En el navegador, no uses una ventana privada o de '
        'incógnito.',
      ),
    );
    return;
  }
  final repositorio = RepositorioLocal(datos.db);
  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sesionProvider.overrideWithValue(const SesionLocal()),
        repositorioProvider.overrideWithValue(repositorio),
        respaldoProvider.overrideWithValue(repositorio),
      ],
      child: AppPedidos(
        aviso: datos.recuperados
            ? 'El archivo donde se guardan tus datos estaba dañado y se '
                  'recuperó lo que se pudo. Revisa tus últimos pedidos y abonos. '
                  'Si falta algo, restaura tu último respaldo en Ajustes.'
            : null,
      ),
    ),
  );
}

Future<void> _conSupabase() async {
  final problema = problemaDeConfiguracion(Config.url, Config.clavePublica);
  if (problema != null) {
    runApp(AppConProblema(problema));
    return;
  }
  await Supabase.initialize(
    url: Config.url,
    publishableKey: Config.clavePublica,
    postgrestOptions: opcionesDeConsulta,
  );
  final cliente = Supabase.instance.client;
  runApp(
    ProviderScope(
      // Los reintentos los decide ella con el botón "Reintentar"
      retry: (_, _) => null,
      overrides: [
        sesionProvider.overrideWithValue(SesionSupabase(cliente.auth)),
        repositorioProvider.overrideWithValue(RepositorioSupabase(cliente)),
      ],
      child: const AppPedidos(),
    ),
  );
}
