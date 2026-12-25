import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/modelos.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';

class TarjetaPedido extends StatelessWidget {
  const TarjetaPedido(this.pedido, {super.key, this.conNombre = true});
  final Pedido pedido;
  final bool conNombre;

  @override
  Widget build(BuildContext context) {
    final p = pedido;
    final fecha = formatoFecha(p.fecha);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: InkWell(
          onTap: () => context.push('/pedidos/${p.id}'),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        conNombre ? p.clienta : 'Pedido del $fecha',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      formatoQ(p.total),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (conNombre) fecha,
                    cuenta(p.productos, 'producto', 'productos'),
                  ].join('  ·  '),
                  style: const TextStyle(fontSize: 16, color: Colores.apagado),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (p.porLlegar > 0)
                      Etiqueta(
                        'Por llegar ${p.porLlegar}',
                        color: Colores.porLlegar,
                        icono: Icons.local_shipping_outlined,
                      ),
                    if (p.porEntregar > 0)
                      Etiqueta(
                        'Por entregar ${p.porEntregar}',
                        color: Colores.porEntregar,
                        icono: Icons.inventory_2_outlined,
                      ),
                    if (p.entregadoCompleto)
                      const Etiqueta(
                        'Entregado',
                        color: Colores.apagado,
                        icono: Icons.done_all,
                      ),
                    if (p.fechaPagado != null)
                      Etiqueta(
                        'Pagado ${formatoFecha(p.fechaPagado!)}',
                        color: Colores.aFavor,
                        icono: Icons.check_circle_outline,
                      )
                    else if (p.pendiente > 0)
                      Etiqueta(
                        'Pendiente ${formatoQ(p.pendiente)}',
                        color: Colores.debe,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
