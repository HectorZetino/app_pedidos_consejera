import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';
import 'hoja_clienta.dart';

class PantallaClientas extends ConsumerStatefulWidget {
  const PantallaClientas({super.key});

  @override
  ConsumerState<PantallaClientas> createState() => _PantallaClientasState();
}

class _PantallaClientasState extends ConsumerState<PantallaClientas> {
  String _busqueda = '';
  bool _verDesactivadas = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Clientas'),
      actions: const [BotonActualizar()],
    ),
    floatingActionButton: FloatingActionButton.extended(
      heroTag: null,
      onPressed: () async {
        final nueva = await abrirHoja<Clienta>(context, const HojaClienta());
        if (nueva != null && context.mounted) {
          await context.push('/clientas/${nueva.id}');
        }
      },
      icon: const Icon(Icons.person_add_alt_1),
      label: const Text('Nueva clienta'),
    ),
    body: Column(
      children: [
        FijoArriba(
          child: CampoBuscar(
            pista: 'Buscar por nombre',
            alCambiar: (t) => setState(() => _busqueda = t),
          ),
        ),
        Expanded(
          child: VerDatos(
            valor: ref.watch(clientasProvider),
            builder: (todas) {
              final desactivadas = todas.where((c) => !c.activa).length;
              final lista = [
                for (final c in todas)
                  if ((c.activa || _verDesactivadas) &&
                      paraBuscar(c.nombre).contains(paraBuscar(_busqueda)))
                    c,
              ];
              return ListaActualizable(
                espacioAbajo: 96,
                children: [
                  if (lista.isEmpty)
                    ListaVacia(
                      icono: Icons.people_outline,
                      texto: todas.isEmpty
                          ? 'Todavía no hay clientas. Agrega la primera con "Nueva clienta".'
                          : 'No hay clientas con ese nombre.',
                    ),
                  for (final c in lista)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          minTileHeight: 76,
                          leading: Inicial(c.nombre),
                          title: Text(
                            c.nombre,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          subtitle: c.activa
                              ? TextoSaldo(c.saldo.saldo)
                              : Wrap(
                                  spacing: 10,
                                  children: [
                                    TextoSaldo(c.saldo.saldo),
                                    const Text(
                                      'Desactivada',
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: Colores.apagado,
                                      ),
                                    ),
                                  ],
                                ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => context.push('/clientas/${c.id}'),
                        ),
                      ),
                    ),
                  if (desactivadas > 0)
                    TextButton(
                      onPressed: () =>
                          setState(() => _verDesactivadas = !_verDesactivadas),
                      child: Text(
                        _verDesactivadas
                            ? 'Ocultar desactivadas'
                            : 'Ver desactivadas ($desactivadas)',
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}
