import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../datos/calendario.dart';
import '../datos/proveedores.dart';
import '../nucleo/formatos.dart';
import '../nucleo/tema.dart';
import '../widgets/comunes.dart';

extension on TipoMovimiento {
  Color get color => switch (this) {
    TipoMovimiento.llegada => Colores.porLlegar,
    TipoMovimiento.entrega => Colores.marca,
    TipoMovimiento.pedido => Colores.porEntregar,
    TipoMovimiento.abono => Colores.aFavor,
  };

  IconData get icono => switch (this) {
    TipoMovimiento.llegada => Icons.local_shipping_outlined,
    TipoMovimiento.entrega => Icons.shopping_bag_outlined,
    TipoMovimiento.pedido => Icons.receipt_long_outlined,
    TipoMovimiento.abono => Icons.payments_outlined,
  };
}

extension on Movimiento {
  bool get atrasado => previsto && fecha.isBefore(hoy());

  String get estado => switch (tipo) {
    TipoMovimiento.llegada when atrasado => 'Se esperaba',
    TipoMovimiento.llegada when previsto => 'Por llegar',
    TipoMovimiento.llegada => 'Llegó',
    TipoMovimiento.entrega when atrasado => 'Falta entregar',
    TipoMovimiento.entrega when previsto => 'Por entregar',
    TipoMovimiento.entrega => 'Entregado',
    TipoMovimiento.pedido => 'Pidió',
    TipoMovimiento.abono => 'Abonó',
  };
}

class PantallaCalendario extends ConsumerStatefulWidget {
  const PantallaCalendario({super.key});

  @override
  ConsumerState<PantallaCalendario> createState() => _PantallaCalendarioState();
}

class _PantallaCalendarioState extends ConsumerState<PantallaCalendario> {
  DateTime _dia = hoy();
  late DateTime _mes = DateTime(_dia.year, _dia.month);
  final _ocultos = <TipoMovimiento>{};

  void _elegir(DateTime dia) => setState(() {
    _dia = dia;
    _mes = DateTime(dia.year, dia.month);
  });

  /// Al cambiar de mes se queda en el mismo día, si ese mes lo tiene.
  void _otroMes(int cuantos) {
    final mes = DateTime(_mes.year, _mes.month + cuantos);
    final ultimo = DateTime(mes.year, mes.month + 1, 0).day;
    _elegir(
      DateTime(mes.year, mes.month, _dia.day > ultimo ? ultimo : _dia.day),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Calendario'),
      actions: [
        const BotonActualizar(),
        if (_dia != hoy())
          TextButton(
            onPressed: () => _elegir(hoy()),
            child: const Text('Ir a hoy'),
          ),
        const SizedBox(width: 8),
      ],
    ),
    body: VerDatos(
      valor: ref.watch(movimientosProvider),
      builder: (todos) {
        final porDia = <DateTime, List<Movimiento>>{};
        for (final m in todos) {
          if (!_ocultos.contains(m.tipo)) (porDia[m.fecha] ??= []).add(m);
        }
        final delDia = porDia[_dia] ?? const <Movimiento>[];
        return ListaActualizable(
          children: [
            _Mes(
              mes: _mes,
              elegido: _dia,
              porDia: porDia,
              alElegir: _elegir,
              alCambiarMes: _otroMes,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final t in TipoMovimiento.values)
                  FilterChip(
                    avatar: Icon(
                      _ocultos.contains(t)
                          ? Icons.circle_outlined
                          : Icons.circle,
                      size: 14,
                      color: t.color,
                    ),
                    label: Text(t.titulo),
                    selected: !_ocultos.contains(t),
                    selectedColor: Colores.rosa,
                    backgroundColor: Colores.claro,
                    labelStyle: TextStyle(
                      color: _ocultos.contains(t) ? Colores.apagado : null,
                    ),
                    onSelected: (ver) => setState(
                      () => ver ? _ocultos.remove(t) : _ocultos.add(t),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Punto hueco: está previsto, todavía no se marca.',
              style: TextStyle(fontSize: 15, color: Colores.apagado),
            ),
            TituloSeccion(_nombreDelDia(context)),
            if (delDia.isEmpty)
              Text(
                _ocultos.isEmpty
                    ? 'No hay nada este día.'
                    : 'No hay nada este día con lo que elegiste ver.',
                style: const TextStyle(fontSize: 16, color: Colores.apagado),
              )
            else
              Card(
                child: Column(
                  children: [
                    for (final (i, m) in delDia.indexed) ...[
                      if (i > 0)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                      _FilaMovimiento(m),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );

  String _nombreDelDia(BuildContext context) {
    // El año solo hace falta si no es este
    final t = MaterialLocalizations.of(context)
        .formatFullDate(_dia)
        .replaceFirst(' de ${hoy().year}', '');
    if (_dia == hoy()) return 'Hoy, $t';
    return '${t[0].toUpperCase()}${t.substring(1)}';
  }
}

class _Mes extends StatelessWidget {
  const _Mes({
    required this.mes,
    required this.elegido,
    required this.porDia,
    required this.alElegir,
    required this.alCambiarMes,
  });
  final DateTime mes;
  final DateTime elegido;
  final Map<DateTime, List<Movimiento>> porDia;
  final ValueChanged<DateTime> alElegir;
  final ValueChanged<int> alCambiarMes;

  @override
  Widget build(BuildContext context) {
    final textos = MaterialLocalizations.of(context);
    final nombre = textos.formatMonthYear(mes);
    // La semana empieza en lunes, como en los calendarios de Guatemala
    final antes = mes.weekday - DateTime.monday;
    final dias = DateTime(mes.year, mes.month + 1, 0).day;
    final semanas = ((antes + dias) / 7).ceil();

    return Card(
      color: Colores.claro,
      child: GestureDetector(
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v.abs() > 200) alCambiarMes(v < 0 ? 1 : -1);
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Mes anterior',
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => alCambiarMes(-1),
                  ),
                  Expanded(
                    child: Text(
                      '${nombre[0].toUpperCase()}${nombre.substring(1)}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Mes siguiente',
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => alCambiarMes(1),
                  ),
                ],
              ),
              ExcludeSemantics(
                child: Row(
                  children: [
                    for (var i = 1; i <= 7; i++)
                      Expanded(
                        child: Text(
                          textos.narrowWeekdays[i % 7],
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colores.apagado,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              for (var s = 0; s < semanas; s++)
                Row(
                  children: [
                    for (var d = 0; d < 7; d++)
                      Expanded(child: _celda(s * 7 + d - antes + 1, dias)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _celda(int numero, int dias) {
    if (numero < 1 || numero > dias) return const SizedBox.shrink();
    final dia = DateTime(mes.year, mes.month, numero);
    return _Dia(
      dia: dia,
      elegido: dia == elegido,
      movimientos: porDia[dia] ?? const [],
      alTocar: () => alElegir(dia),
    );
  }
}

class _Dia extends StatelessWidget {
  const _Dia({
    required this.dia,
    required this.elegido,
    required this.movimientos,
    required this.alTocar,
  });
  final DateTime dia;
  final bool elegido;
  final List<Movimiento> movimientos;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final esHoy = dia == hoy();
    final letra = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4);
    final tipos = [
      for (final t in TipoMovimiento.values)
        if (movimientos.where((m) => m.tipo == t).toList() case final suyos
            when suyos.isNotEmpty)
          (t, suyos),
    ];
    return Semantics(
      button: true,
      selected: elegido,
      label: [
        MaterialLocalizations.of(context).formatFullDate(dia),
        if (esHoy) 'hoy',
        for (final (t, suyos) in tipos) cuenta(suyos.length, t.uno, t.varios),
      ].join(', '),
      excludeSemantics: true,
      onTap: alTocar,
      child: InkWell(
        onTap: alTocar,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 26 + letra.scale(20),
          margin: const EdgeInsets.all(1),
          decoration: BoxDecoration(
            color: elegido ? Colores.marca : null,
            borderRadius: BorderRadius.circular(16),
            border: esHoy && !elegido
                ? Border.all(color: Colores.marca, width: 1.5)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${dia.day}',
                textScaler: letra,
                style: TextStyle(
                  fontSize: 17,
                  height: 1.15,
                  fontWeight: esHoy || elegido
                      ? FontWeight.w700
                      : FontWeight.w500,
                  color: elegido ? Colors.white : Colores.tinta,
                ),
              ),
              const SizedBox(height: 5),
              SizedBox(
                height: 7,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final (t, suyos) in tipos)
                      _Punto(
                        color: elegido ? Colors.white : t.color,
                        // Hueco cuando todo lo de ese tipo está por pasar
                        hueco: suyos.every((m) => m.previsto),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Punto extends StatelessWidget {
  const _Punto({required this.color, required this.hueco});
  final Color color;
  final bool hueco;

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    margin: const EdgeInsets.symmetric(horizontal: 1),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: hueco ? null : color,
      border: Border.all(color: color, width: 1.6),
    ),
  );
}

class _FilaMovimiento extends StatelessWidget {
  const _FilaMovimiento(this.movimiento);
  final Movimiento movimiento;

  @override
  Widget build(BuildContext context) {
    final m = movimiento;
    return InkWell(
      onTap: () => context.push(
        m.pedidoId == null
            ? '/clientas/${m.clienteId}'
            : '/pedidos/${m.pedidoId}',
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            Icon(m.tipo.icono, size: 28, color: m.tipo.color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.clienta,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: m.monto == null
                              ? m.estado
                              : '${m.estado} ${formatoQ(m.monto!)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: m.atrasado ? Colores.debe : m.tipo.color,
                          ),
                        ),
                        if (m.productos.isNotEmpty)
                          TextSpan(text: '  ·  ${m.productos.join(', ')}'),
                      ],
                    ),
                    style: const TextStyle(
                      fontSize: 16,
                      color: Colores.apagado,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Colores.apagado),
          ],
        ),
      ),
    );
  }
}
