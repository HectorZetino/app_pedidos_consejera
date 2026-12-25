import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../nucleo/formatos.dart';
import '../widgets/comunes.dart';
import 'hoja_clienta.dart';

Future<Clienta?> elegirClienta(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<Clienta>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const _ElegirClienta(),
      ),
    );

class _ElegirClienta extends ConsumerStatefulWidget {
  const _ElegirClienta();

  @override
  ConsumerState<_ElegirClienta> createState() => _ElegirClientaState();
}

class _ElegirClientaState extends ConsumerState<_ElegirClienta> {
  String _busqueda = '';

  Future<void> _crear() async {
    final nueva = await abrirHoja<Clienta>(
      context,
      HojaClienta(nombreInicial: _busqueda.trim()),
    );
    if (nueva != null && mounted) Navigator.pop(context, nueva);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('¿Quién es la clienta?')),
    body: Contenido(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: CampoBuscar(
              pista: 'Buscar por nombre',
              autofocus: true,
              alCambiar: (t) => setState(() => _busqueda = t),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.person_add_alt_1),
            title: Text(
              _busqueda.trim().isEmpty
                  ? 'Crear clienta nueva'
                  : 'Crear a "${_busqueda.trim()}"',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            onTap: _crear,
          ),
          const Divider(height: 1),
          Expanded(
            child: VerDatos(
              valor: ref.watch(clientasProvider),
              builder: (todas) {
                final lista = [
                  for (final c in todas)
                    if (c.activa &&
                        paraBuscar(c.nombre).contains(paraBuscar(_busqueda)))
                      c,
                ];
                return ListView.builder(
                  itemCount: lista.length,
                  itemBuilder: (context, i) => ListTile(
                    minTileHeight: 64,
                    leading: Inicial(lista[i].nombre),
                    title: Text(
                      lista[i].nombre,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    trailing: TextoSaldo(lista[i].saldo.saldo),
                    onTap: () => Navigator.pop(context, lista[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

/// Campo que muestra la clienta elegida y abre la lista al tocarlo.
class CampoClienta extends StatelessWidget {
  const CampoClienta({
    super.key,
    required this.nombre,
    required this.alElegir,
    this.error,
  });
  final String? nombre;
  final ValueChanged<Clienta> alElegir;
  final String? error;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16),
    onTap: () async {
      final c = await elegirClienta(context);
      if (c != null) alElegir(c);
    },
    child: InputDecorator(
      isEmpty: nombre == null,
      decoration: InputDecoration(
        labelText: 'Clienta',
        errorText: error,
        suffixIcon: const Icon(Icons.chevron_right),
      ),
      child: Text(nombre ?? '', style: Theme.of(context).textTheme.bodyLarge),
    ),
  );
}
