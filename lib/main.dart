import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'datos/proveedores.dart';
import 'datos/repositorio.dart';
import 'datos/sesion.dart';
import 'nucleo/config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final problema = problemaDeConfiguracion(Config.url, Config.clavePublica);
  if (problema != null) {
    runApp(AppSinConfigurar(problema));
    return;
  }

  // En la web, que la dirección cambie al abrir un pedido o una clienta
  GoRouter.optionURLReflectsImperativeAPIs = true;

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
