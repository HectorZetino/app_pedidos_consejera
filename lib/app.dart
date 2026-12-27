import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'datos/proveedores.dart';
import 'nucleo/tema.dart';
import 'pantallas/ajustes.dart';
import 'pantallas/calendario.dart';
import 'pantallas/clientas.dart';
import 'pantallas/detalle_pedido.dart';
import 'pantallas/entrar.dart';
import 'pantallas/ficha_clienta.dart';
import 'pantallas/inicio.dart';
import 'pantallas/me_deben.dart';
import 'pantallas/menu.dart';
import 'pantallas/nuevo_pedido.dart';
import 'pantallas/pedidos.dart';

/// Las rutas llevan `#` en la web (así viene Flutter de fábrica), que es lo
/// que necesita GitHub Pages.
final routerProvider = Provider<GoRouter>((ref) {
  final raiz = GlobalKey<NavigatorState>();
  final usuario = ValueNotifier(ref.read(usuarioProvider));
  ref.listen(usuarioProvider, (_, nuevo) => usuario.value = nuevo);

  final router = GoRouter(
    navigatorKey: raiz,
    initialLocation: '/inicio',
    refreshListenable: usuario,
    // Sin sesión, cualquier dirección lleva a Entrar
    redirect: (context, estado) {
      final dentro = usuario.value != null;
      final entrando = estado.matchedLocation == '/entrar';
      if (!dentro) return entrando ? null : '/entrar';
      return entrando || estado.matchedLocation == '/' ? '/inicio' : null;
    },
    errorBuilder: (context, _) => Fondo(
      child: Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: () => context.go('/inicio'),
            child: const Text('Ir a Inicio'),
          ),
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: '/entrar',
        builder: (_, _) => const Fondo(child: PantallaEntrar()),
      ),
      StatefulShellRoute.indexedStack(
        builder: (_, _, contenido) => Fondo(child: Menu(contenido: contenido)),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/inicio',
                builder: (_, _) => const PantallaInicio(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/pedidos',
                builder: (_, _) => const PantallaPedidos(),
                routes: [
                  GoRoute(
                    path: 'nuevo',
                    parentNavigatorKey: raiz,
                    builder: (_, e) => Fondo(
                      child: PantallaNuevoPedido(
                        clienteId: e.uri.queryParameters['clienta'],
                      ),
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: raiz,
                    builder: (_, e) => Fondo(
                      child: PantallaDetallePedido(id: e.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/calendario',
                builder: (_, _) => const PantallaCalendario(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/clientas',
                builder: (_, _) => const PantallaClientas(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: raiz,
                    builder: (_, e) => Fondo(
                      child: PantallaFichaClienta(id: e.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/me-deben',
                builder: (_, _) => const PantallaMeDeben(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/ajustes',
        builder: (_, _) => const Fondo(child: PantallaAjustes()),
        routes: [
          GoRoute(
            path: 'marcas',
            builder: (_, _) => const Fondo(child: PantallaMarcas()),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  ref.onDispose(usuario.dispose);
  return router;
});

class AppPedidos extends ConsumerStatefulWidget {
  const AppPedidos({super.key, this.aviso});

  /// Algo que ella tiene que saber al abrir la app.
  final String? aviso;

  @override
  ConsumerState<AppPedidos> createState() => _AppPedidosState();
}

class _AppPedidosState extends ConsumerState<AppPedidos> {
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    // Al volver a la app se releen los datos: pudo cambiarlos en otro equipo
    _ciclo = AppLifecycleListener(
      onResume: () => ref.read(versionProvider.notifier).actualizar(),
    );
    if (widget.aviso != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _avisar());
    }
  }

  Future<void> _avisar() async {
    final contexto = ref
        .read(routerProvider)
        .routerDelegate
        .navigatorKey
        .currentContext;
    if (contexto == null) return;
    await showDialog<void>(
      context: contexto,
      builder: (context) => AlertDialog(
        title: const Text('Revisa tus datos'),
        content: Text(
          widget.aviso!,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'PediDelita',
    debugShowCheckedModeBanner: false,
    theme: temaDeLaApp(),
    locale: const Locale('es', 'GT'),
    supportedLocales: const [Locale('es', 'GT'), Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    routerConfig: ref.watch(routerProvider),
  );
}

/// Se muestra cuando la app no puede arrancar.
class AppConProblema extends StatelessWidget {
  const AppConProblema(this.problema, {super.key});
  final String problema;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: temaDeLaApp(),
    home: Fondo(
      child: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 48,
                    color: Colores.marca,
                  ),
                  const SizedBox(height: 16),
                  Text(problema, style: const TextStyle(fontSize: 18)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
