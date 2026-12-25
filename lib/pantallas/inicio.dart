import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';
import 'hoja_abono.dart';

class PantallaInicio extends ConsumerWidget {
  const PantallaInicio({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void verPedidos(FiltroPedidos f) {
      ref.read(filtroPedidosProvider.notifier).elegir(f);
      context.go('/pedidos');
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inicio'),
        actions: [
          const BotonActualizar(),
          IconButton(
            tooltip: 'Ajustes',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/ajustes'),
          ),
        ],
      ),
      body: VerDatos(
        valor: ref.watch(resumenProvider),
        builder: (r) => ListaActualizable(
          children: [
            Card(
              color: Colores.marca,
              child: InkWell(
                onTap: () => context.go('/me-deben'),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(color: Colors.white, fontSize: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Te deben'),
                        const SizedBox(height: 4),
                        FittedBox(
                          child: Text(
                            formatoQ(r.totalDeben),
                            style: const TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          r.clientasDeben == 0
                              ? 'Todas están al día'
                              : '${cuenta(r.clientasDeben, 'clienta', 'clientas')}. Toca para ver quiénes',
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Numero(
                      numero: r.porEntregar,
                      texto: 'Por entregar',
                      icono: Icons.inventory_2_outlined,
                      color: Colores.porEntregar,
                      alTocar: () => verPedidos(FiltroPedidos.porEntregar),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Numero(
                      numero: r.porLlegar,
                      texto: 'Por llegar',
                      icono: Icons.local_shipping_outlined,
                      color: Colores.porLlegar,
                      alTocar: () => verPedidos(FiltroPedidos.porLlegar),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
              ),
              onPressed: () => context.push('/pedidos/nuevo'),
              icon: const Icon(Icons.add_shopping_cart),
              label: const Text('Nuevo pedido'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
                backgroundColor: Colors.white,
              ),
              onPressed: () => abrirHoja<bool>(context, const HojaAbono()),
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Registrar abono'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Numero extends StatelessWidget {
  const _Numero({
    required this.numero,
    required this.texto,
    required this.icono,
    required this.color,
    required this.alTocar,
  });
  final int numero;
  final String texto;
  final IconData icono;
  final Color color;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icono, color: color, size: 28),
            const SizedBox(height: 6),
            Text(
              '$numero',
              style: Theme.of(context).textTheme.displaySmall
                  ?.copyWith(color: color),
            ),
            Text(texto, style: Theme.of(context).textTheme.bodyLarge),
            Text(
              numero == 1 ? 'producto' : 'productos',
              style: const TextStyle(fontSize: 15, color: Colores.apagado),
            ),
          ],
        ),
      ),
    ),
  );
}
