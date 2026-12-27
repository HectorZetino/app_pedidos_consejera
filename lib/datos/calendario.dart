import '../nucleo/formatos.dart';
import 'modelos.dart';

enum TipoMovimiento {
  llegada('Llegadas', 'llegada', 'llegadas'),
  entrega('Entregas', 'entrega', 'entregas'),
  pedido('Pedidos', 'pedido', 'pedidos'),
  abono('Abonos', 'abono', 'abonos');

  const TipoMovimiento(this.titulo, this.uno, this.varios);
  final String titulo;
  final String uno;
  final String varios;
}

/// Algo que pasó, o que se espera, un día del calendario.
class Movimiento {
  const Movimiento({
    required this.tipo,
    required this.fecha,
    required this.clienteId,
    required this.clienta,
    this.previsto = false,
    this.pedidoId,
    this.productos = const [],
    this.monto,
  });

  final TipoMovimiento tipo;
  final DateTime fecha;
  final String clienteId;
  final String clienta;

  /// Todavía no se marca como llegado o entregado.
  final bool previsto;

  /// `null` en los abonos, que son de la clienta y no de un pedido.
  final String? pedidoId;
  final List<String> productos;

  /// Solo en pedidos y abonos.
  final int? monto;
}

/// Todo lo que va en el calendario, a partir de las tablas. Lo anulado y lo
/// cancelado no sale. Los productos de un mismo pedido que llegan o se entregan
/// el mismo día van juntos.
List<Movimiento> movimientosDelCalendario({
  required Map<Object?, String> clientas,
  required List<Fila> pedidos,
  required List<Fila> detalle,
  required List<Fila> abonos,
}) {
  final salida = <Movimiento>[];
  final productosDe = <Object?, List<Fila>>{};
  for (final d in detalle) {
    if (d['cancelado'] != true) (productosDe[d['pedido_id']] ??= []).add(d);
  }

  for (final p in pedidos) {
    if (p['anulado'] == true) continue;
    final id = p['id'] as String;
    final clienteId = p['cliente_id'] as String;
    final clienta = clientas[clienteId] ?? '';
    final productos = productosDe[id] ?? const <Fila>[];
    List<String> nombres(Iterable<Fila> filas) => [
      for (final d in filas) d['producto'] as String,
    ];

    salida.add(
      Movimiento(
        tipo: TipoMovimiento.pedido,
        fecha: fechaDesdeBase(p['fecha_pedido'])!,
        clienteId: clienteId,
        clienta: clienta,
        pedidoId: id,
        productos: nombres(productos),
        monto: productos.fold<int>(
          0,
          (s, d) => s + centavosDesdeBase(d['precio']) * (d['cantidad'] as int),
        ),
      ),
    );

    void juntar(
      TipoMovimiento tipo,
      Object? Function(Fila d) fecha, {
      required bool previsto,
    }) {
      final porDia = <Object, List<Fila>>{};
      for (final d in productos) {
        if (fecha(d) case final dia?) (porDia[dia] ??= []).add(d);
      }
      for (final MapEntry(key: dia, value: filas) in porDia.entries) {
        salida.add(
          Movimiento(
            tipo: tipo,
            fecha: fechaDesdeBase(dia)!,
            clienteId: clienteId,
            clienta: clienta,
            previsto: previsto,
            pedidoId: id,
            productos: nombres(filas),
          ),
        );
      }
    }

    // Lo previsto deja de contar cuando ya pasó de verdad
    juntar(TipoMovimiento.llegada, (d) => d['fecha_llegada'], previsto: false);
    juntar(
      TipoMovimiento.llegada,
      (d) => d['fecha_llegada'] == null && d['fecha_entrega'] == null
          ? d['llegada_prevista']
          : null,
      previsto: true,
    );
    juntar(TipoMovimiento.entrega, (d) => d['fecha_entrega'], previsto: false);
    juntar(
      TipoMovimiento.entrega,
      (d) => d['fecha_entrega'] == null ? d['entrega_prevista'] : null,
      previsto: true,
    );
  }

  for (final a in abonos) {
    if (a['anulado'] == true) continue;
    final clienteId = a['cliente_id'] as String;
    salida.add(
      Movimiento(
        tipo: TipoMovimiento.abono,
        fecha: fechaDesdeBase(a['fecha'])!,
        clienteId: clienteId,
        clienta: clientas[clienteId] ?? '',
        monto: centavosDesdeBase(a['monto']),
      ),
    );
  }

  return salida..sort((a, b) {
    final f = a.fecha.compareTo(b.fecha);
    if (f != 0) return f;
    final t = a.tipo.index.compareTo(b.tipo.index);
    if (t != 0) return t;
    return paraBuscar(a.clienta).compareTo(paraBuscar(b.clienta));
  });
}
