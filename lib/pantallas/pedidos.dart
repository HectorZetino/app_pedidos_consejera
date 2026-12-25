import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';
import 'tarjeta_pedido.dart';

class PantallaPedidos extends ConsumerStatefulWidget {
  const PantallaPedidos({super.key});

  @override
  ConsumerState<PantallaPedidos> createState() => _PantallaPedidosState();
}

class _PantallaPedidosState extends ConsumerState<PantallaPedidos> {
  String _busqueda = '';

  @override
  Widget build(BuildContext context) {
    final filtro = ref.watch(filtroPedidosProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pedidos'),
        actions: const [BotonActualizar()],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null,
        onPressed: () => context.push('/pedidos/nuevo'),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo pedido'),
      ),
      body: Column(
        children: [
          FijoArriba(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CampoBuscar(
                  pista: 'Buscar por clienta',
                  alCambiar: (t) => setState(() => _busqueda = t),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final f in FiltroPedidos.values)
                      ChoiceChip(
                        label: Text(f.titulo),
                        selected: f == filtro,
                        showCheckmark: false,
                        selectedColor: Colores.marca,
                        labelStyle: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: f == filtro
                              ? Colors.white
                              : const Color(0xFF3A2F34),
                        ),
                        onSelected: (_) =>
                            ref.read(filtroPedidosProvider.notifier).elegir(f),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: VerDatos(
              valor: ref.watch(pedidosProvider),
              builder: (todos) {
                final lista = [
                  for (final p in todos)
                    if (filtro.acepta(p) &&
                        paraBuscar(p.clienta).contains(paraBuscar(_busqueda)))
                      p,
                ];
                return ListaActualizable(
                  espacioAbajo: 96,
                  children: [
                    if (lista.isEmpty)
                      ListaVacia(
                        icono: Icons.shopping_bag_outlined,
                        texto: todos.isEmpty
                            ? 'Todavía no hay pedidos. Agrega el primero con "Nuevo pedido".'
                            : 'No hay pedidos aquí.',
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          _resumen(filtro, lista),
                          style: const TextStyle(
                            fontSize: 16,
                            color: Colores.apagado,
                          ),
                        ),
                      ),
                    for (final p in lista) TarjetaPedido(p),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// En "Por llegar" y "Por entregar" cuenta productos, igual que Inicio.
  String _resumen(FiltroPedidos filtro, List<Pedido> lista) {
    final pedidos = cuenta(lista.length, 'pedido', 'pedidos');
    final productos = switch (filtro) {
      FiltroPedidos.porLlegar => lista.fold(0, (s, p) => s + p.porLlegar),
      FiltroPedidos.porEntregar => lista.fold(0, (s, p) => s + p.porEntregar),
      _ => 0,
    };
    if (productos == 0) return pedidos;
    return '${cuenta(productos, 'producto', 'productos')} en $pedidos';
  }
}
