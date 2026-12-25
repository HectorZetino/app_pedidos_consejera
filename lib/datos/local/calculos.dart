import '../../nucleo/formatos.dart';
import '../modelos.dart';

// Las mismas cuentas que hacen las vistas de Supabase (migraciones 0001 y
// 0002), para la versión que guarda todo en el equipo. Reciben filas con las
// mismas columnas que las tablas y devuelven las mismas columnas que las vistas.
//
// Si cambia una regla, hay que cambiarla aquí y en una migración nueva.

int _subtotal(Fila d) =>
    centavosDesdeBase(d['precio']) * (d['cantidad'] as int);

int _porFechaYCreacion(Fila a, Fila b, String fecha) {
  final f = (a[fecha] as String).compareTo(b[fecha] as String);
  if (f != 0) return f;
  final c = DateTime.parse(a['creado_en'] as String)
      .compareTo(DateTime.parse(b['creado_en'] as String));
  return c != 0 ? c : (a['id'] as String).compareTo(b['id'] as String);
}

Map<Object?, List<Fila>> _agrupar(Iterable<Fila> filas, String campo) {
  final grupos = <Object?, List<Fila>>{};
  for (final f in filas) {
    (grupos[f[campo]] ??= []).add(f);
  }
  return grupos;
}

/// `v_pedidos`: cada pedido vigente con lo pagado. Los abonos de la clienta
/// cubren primero el pedido más antiguo.
List<Fila> vistaPedidos({
  required List<Fila> pedidos,
  required List<Fila> detalle,
  required List<Fila> abonos,
}) {
  final detalleDe = _agrupar(
    detalle.where((d) => d['cancelado'] != true),
    'pedido_id',
  );
  final abonosDe = _agrupar(
    abonos.where((a) => a['anulado'] != true),
    'cliente_id',
  );
  final salida = <Fila>[];

  for (final MapEntry(key: cliente, value: suyos) in _agrupar(
    pedidos.where((p) => p['anulado'] != true),
    'cliente_id',
  ).entries) {
    suyos.sort((a, b) => _porFechaYCreacion(a, b, 'fecha_pedido'));
    final susAbonos = [...?abonosDe[cliente]]
      ..sort((a, b) => _porFechaYCreacion(a, b, 'fecha'));
    final abonado = susAbonos.fold(
      0,
      (s, a) => s + centavosDesdeBase(a['monto']),
    );

    var acumulado = 0;
    for (final p in suyos) {
      final productos = detalleDe[p['id']] ?? const <Fila>[];
      final total = productos.fold(0, (s, d) => s + _subtotal(d));
      final libre = abonado - acumulado;
      final pagado = libre <= 0 ? 0 : (libre < total ? libre : total);
      acumulado += total;

      String? fechaPagado;
      if (total > 0 && pagado == total) {
        // El día en que los abonos alcanzaron para cubrir hasta este pedido
        var suma = 0;
        for (final a in susAbonos) {
          suma += centavosDesdeBase(a['monto']);
          if (suma >= acumulado) {
            fechaPagado = a['fecha'] as String;
            break;
          }
        }
        final pedido = p['fecha_pedido'] as String;
        if (fechaPagado!.compareTo(pedido) < 0) fechaPagado = pedido;
      }

      final sinEntregar = productos.where((d) => d['fecha_entrega'] == null);
      salida.add({
        'id': p['id'],
        'cliente_id': cliente,
        'fecha_pedido': p['fecha_pedido'],
        'notas': p['notas'],
        'productos': productos.length,
        'por_llegar': sinEntregar
            .where((d) => d['fecha_llegada'] == null)
            .length,
        'por_entregar': sinEntregar
            .where((d) => d['fecha_llegada'] != null)
            .length,
        'llegada_prevista': _masCercana([
          for (final d in sinEntregar)
            if (d['fecha_llegada'] == null) d['llegada_prevista'],
        ]),
        'entrega_prevista': _masCercana([
          for (final d in sinEntregar) d['entrega_prevista'],
        ]),
        'total': montoEditable(total),
        'pagado': montoEditable(pagado),
        'pendiente': montoEditable(total - pagado),
        'fecha_pagado': fechaPagado,
      });
    }
  }
  return salida;
}

/// Las fechas van como aaaa-mm-dd, así que el orden del texto es el del tiempo.
Object? _masCercana(List<Object?> fechas) =>
    (fechas.nonNulls.cast<String>().toList()..sort()).firstOrNull;

/// `v_saldos`: positivo = debe, negativo = saldo a favor.
List<Fila> vistaSaldos({
  required List<Fila> clientes,
  required List<Fila> pedidos,
  required List<Fila> detalle,
  required List<Fila> abonos,
}) {
  final clienteDe = {
    for (final p in pedidos)
      if (p['anulado'] != true) p['id']: p['cliente_id'],
  };
  final pedido = <Object?, int>{};
  final entregado = <Object?, int>{};
  for (final d in detalle) {
    final cliente = clienteDe[d['pedido_id']];
    if (cliente == null || d['cancelado'] == true) continue;
    pedido.update(
      cliente,
      (v) => v + _subtotal(d),
      ifAbsent: () => _subtotal(d),
    );
    if (d['fecha_entrega'] != null) {
      entregado.update(
        cliente,
        (v) => v + _subtotal(d),
        ifAbsent: () => _subtotal(d),
      );
    }
  }
  final abonado = <Object?, int>{};
  final ultimo = <Object?, String>{};
  for (final a in abonos) {
    if (a['anulado'] == true) continue;
    final cliente = a['cliente_id'];
    final monto = centavosDesdeBase(a['monto']);
    abonado.update(cliente, (v) => v + monto, ifAbsent: () => monto);
    final fecha = a['fecha'] as String;
    if ((ultimo[cliente] ?? '').compareTo(fecha) < 0) ultimo[cliente] = fecha;
  }

  return [
    for (final c in clientes)
      () {
        final id = c['id'];
        final totalPedido = pedido[id] ?? 0;
        final totalAbonado = abonado[id] ?? 0;
        final deLoEntregado = (entregado[id] ?? 0) - totalAbonado;
        return <String, dynamic>{
          'cliente_id': id,
          'nombre': c['nombre'],
          'telefono': c['telefono'],
          'total_pedido': montoEditable(totalPedido),
          'total_abonado': montoEditable(totalAbonado),
          'saldo': montoEditable(totalPedido - totalAbonado),
          'debe_entregado': montoEditable(
            deLoEntregado > 0 ? deLoEntregado : 0,
          ),
          'ultimo_abono': ultimo[id],
        };
      }(),
  ];
}

/// `v_resumen`: los números de Inicio, sacados de las otras dos vistas.
Fila vistaResumen({required List<Fila> saldos, required List<Fila> pedidos}) {
  final deben = saldos
      .map((s) => centavosDesdeBase(s['saldo']))
      .where((s) => s > 0);
  int suma(String campo) => pedidos.fold(0, (s, p) => s + (p[campo] as int));
  return {
    'total_deben': montoEditable(deben.fold(0, (s, x) => s + x)),
    'clientas_deben': deben.length,
    'por_entregar': suma('por_entregar'),
    'por_llegar': suma('por_llegar'),
  };
}

/// `v_productos_usados`: cada producto de cada marca con su último precio.
List<Fila> vistaProductosUsados({
  required List<Fila> pedidos,
  required List<Fila> detalle,
}) {
  final pedidoDe = {
    for (final p in pedidos)
      if (p['anulado'] != true) p['id']: p,
  };
  final ultimo = <(Object?, String), Fila>{};
  for (final d in detalle) {
    if (!pedidoDe.containsKey(d['pedido_id'])) continue;
    final clave = (
      d['marca_id'],
      (d['producto'] as String).trim().toLowerCase(),
    );
    final previo = ultimo[clave];
    if (previo == null || _masNuevo(d, previo, pedidoDe)) ultimo[clave] = d;
  }
  return [
    for (final d in ultimo.values)
      {
        'marca_id': d['marca_id'],
        'producto': (d['producto'] as String).trim(),
        'precio': d['precio'],
        'ultima_fecha': pedidoDe[d['pedido_id']]!['fecha_pedido'],
      },
  ];
}

bool _masNuevo(Fila d, Fila previo, Map<Object?, Fila> pedidoDe) {
  final a = pedidoDe[d['pedido_id']]!;
  final b = pedidoDe[previo['pedido_id']]!;
  final f = (a['fecha_pedido'] as String).compareTo(
    b['fecha_pedido'] as String,
  );
  if (f != 0) return f > 0;
  final c = DateTime.parse(a['creado_en'] as String)
      .compareTo(DateTime.parse(b['creado_en'] as String));
  if (c != 0) return c > 0;
  return (d['orden'] as int) > (previo['orden'] as int);
}
