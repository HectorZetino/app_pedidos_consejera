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
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Con letra muy grande, ese espacio lo necesita el texto
                    if (conNombre &&
                        MediaQuery.textScalerOf(context).scale(1) < 1.25) ...[
                      Inicial(p.clienta),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            conNombre ? p.clienta : 'Pedido del $fecha',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            [
                              if (conNombre) fecha,
                              cuenta(
                                p.productos,
                                'producto',
                                'productos',
                              ).replaceAll(' ', '\u00A0'),
                            ].join('  ·  '),
                            style: const TextStyle(
                              fontSize: 15,
                              color: Colores.apagado,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      formatoQ(p.total),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
                if (p.total > 0) ...[
                  const SizedBox(height: 12),
                  BarraPagado(pagado: p.pagado, total: p.total),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (p.porLlegar > 0)
                      Etiqueta(
                        'Por llegar ${p.porLlegar}${_para(p.llegadaPrevista)}',
                        color: Colores.porLlegar,
                        icono: Icons.local_shipping_outlined,
                      ),
                    if (p.porEntregar > 0)
                      Etiqueta(
                        'Por entregar ${p.porEntregar}',
                        color: Colores.porEntregar,
                        icono: Icons.inventory_2_outlined,
                      ),
                    if (p.entregaPrevista != null)
                      Etiqueta(
                        'Entrega ${formatoFecha(p.entregaPrevista!)}',
                        color: Colores.tinta,
                        icono: Icons.event_outlined,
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

  static String _para(DateTime? fecha) =>
      fecha == null ? '' : '  ·  ${formatoFecha(fecha)}';
}
