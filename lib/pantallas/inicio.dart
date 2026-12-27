import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../datos/proveedores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';
import 'hoja_abono.dart';
import 'hoja_fecha.dart';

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
        title: const Logo(alto: 38),
        actions: [
          const BotonActualizar(),
          IconButton(
            tooltip: 'Ajustes',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push('/ajustes'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: VerDatos(
        valor: ref.watch(resumenProvider),
        builder: (r) => ListaActualizable(
          children: [
            _TeDeben(r),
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
                      alTocar: () => verPedidos(FiltroPedidos.porEntregar),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Numero(
                      numero: r.porLlegar,
                      texto: 'Por llegar',
                      icono: Icons.local_shipping_outlined,
                      alTocar: () => verPedidos(FiltroPedidos.porLlegar),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(62),
              ),
              onPressed: () => context.push('/pedidos/nuevo'),
              icon: const Icon(Icons.add),
              label: const Text('Nuevo pedido'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(62),
              ),
              onPressed: () => abrirHoja<bool>(context, const HojaAbono()),
              icon: const Icon(Icons.payments_outlined),
              label: const Text('Registrar abono'),
            ),
            _ProximasFechas(ref.watch(pedidosProvider).value ?? const []),
          ],
        ),
      ),
    );
  }
}

class _TeDeben extends StatelessWidget {
  const _TeDeben(this.resumen);
  final Resumen resumen;

  @override
  Widget build(BuildContext context) {
    final r = resumen;
    return Card(
      child: InkWell(
        onTap: () => context.go('/me-deben'),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Te deben',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colores.apagado),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                child: Text(
                  formatoQ(r.totalDeben),
                  style: Theme.of(context).textTheme.displaySmall
                      ?.copyWith(fontSize: 46),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: r.clientasDeben == 0 ? Colores.claro : Colores.acento,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  r.clientasDeben == 0
                      ? 'Todas están al día'
                      : cuenta(r.clientasDeben, 'clienta', 'clientas'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colores.tinta,
                  ),
                ),
              ),
            ],
          ),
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
    required this.alTocar,
  });
  final int numero;
  final String texto;
  final IconData icono;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => Card(
    color: Colores.recuadro,
    child: InkWell(
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconoAcento(icono),
            const SizedBox(height: 8),
            Text('$numero', style: Theme.of(context).textTheme.displaySmall),
            Text(texto, style: Theme.of(context).textTheme.titleMedium),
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

/// Las llegadas y entregas con fecha prevista, de la más cercana a la última.
class _ProximasFechas extends StatelessWidget {
  const _ProximasFechas(this.pedidos);
  final List<Pedido> pedidos;

  static const _cuantas = 5;

  @override
  Widget build(BuildContext context) {
    final fechas = [
      for (final p in pedidos) ...[
        if (p.llegadaPrevista case final f?) (f, Paso.llegada, p),
        if (p.entregaPrevista case final f?) (f, Paso.entrega, p),
      ],
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (fechas.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TituloSeccion(
          'Próximas fechas',
          accion: TextButton(
            onPressed: () => context.go('/calendario'),
            child: const Text('Ver calendario'),
          ),
        ),
        Card(
          child: Column(
            children: [
              for (final (i, (fecha, paso, p))
                  in fechas.take(_cuantas).indexed) ...[
                if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  minTileHeight: 72,
                  leading: IconoAcento(paso.icono),
                  title: Text(
                    p.clienta,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  subtitle: Text(
                    '${paso.prevista(fecha)} ${formatoFecha(fecha)}',
                    style: TextStyle(
                      fontSize: 16,
                      color: fecha.isBefore(hoy())
                          ? Colores.debe
                          : Colores.apagado,
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/pedidos/${p.id}'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
