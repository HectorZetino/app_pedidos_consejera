import 'dart:convert';
import 'dart:typed_data';

import '../nucleo/formatos.dart';
import 'modelos.dart';

class ArchivoCsv {
  const ArchivoCsv(this.nombre, this.texto);
  final String nombre;
  final String texto;

  /// Con la marca BOM para que Excel muestre bien tildes y eñes
  Uint8List get bytes =>
      Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(texto)]);
}

String _campo(Object? valor) {
  var t = valor?.toString() ?? '';
  // Excel ejecuta como fórmula lo que empieza así; el apóstrofo lo deja en texto
  if (valor is! num &&
      t.isNotEmpty &&
      '=+-@\t\r'.contains(t[0]) &&
      num.tryParse(t) == null) {
    t = "'$t";
  }
  return RegExp('[",\r\n]').hasMatch(t) ? '"${t.replaceAll('"', '""')}"' : t;
}

String filasACsv(List<List<Object?>> filas) =>
    '${filas.map((f) => f.map(_campo).join(',')).join('\r\n')}\r\n';

List<ArchivoCsv> armarCsv({
  required List<Fila> clientes,
  required List<Fila> saldos,
  required List<Fila> marcas,
  required List<Fila> pedidos,
  required List<Fila> detalle,
  required List<Fila> abonos,
  required DateTime fecha,
}) {
  String dia(Object? f) => f == null ? '' : formatoFecha(fechaDesdeBase(f)!);
  String monto(Object? m) => montoEditable(centavosDesdeBase(m));
  String siNo(Object? b) => b == true ? 'Sí' : 'No';
  int porFecha(Fila a, Fila b, String campo) =>
      '${a[campo]}'.compareTo('${b[campo]}');

  final nombreClienta = {for (final c in clientes) c['id']: c['nombre']};
  final nombreMarca = {for (final m in marcas) m['id']: m['nombre']};
  final saldoDe = {for (final s in saldos) s['cliente_id']: s};
  final detalleDe = <Object?, List<Fila>>{};
  for (final d in detalle) {
    (detalleDe[d['pedido_id']] ??= []).add(d);
  }
  final sufijo = fechaParaBase(fecha);

  return [
    ArchivoCsv(
      'clientas_$sufijo.csv',
      filasACsv([
        [
          'Clienta',
          'Teléfono',
          'Notas',
          'Activa',
          'Total pedido',
          'Total abonado',
          'Saldo',
          'Debe de lo entregado',
          'Último abono',
        ],
        for (final c in [...clientes]..sort((a, b) => porFecha(a, b, 'nombre')))
          [
            c['nombre'],
            c['telefono'],
            c['notas'],
            siNo(c['activo']),
            monto(saldoDe[c['id']]?['total_pedido']),
            monto(saldoDe[c['id']]?['total_abonado']),
            monto(saldoDe[c['id']]?['saldo']),
            monto(saldoDe[c['id']]?['debe_entregado']),
            dia(saldoDe[c['id']]?['ultimo_abono']),
          ],
      ]),
    ),
    ArchivoCsv(
      'pedidos_$sufijo.csv',
      filasACsv([
        [
          'Fecha del pedido',
          'Clienta',
          'Marca',
          'Producto',
          'Cantidad',
          'Precio',
          'Subtotal',
          'Llegó',
          'Entregado',
          'Producto cancelado',
          'Pedido anulado',
          'Notas del pedido',
          'Código del pedido',
        ],
        for (final p in [
          ...pedidos,
        ]..sort((a, b) => porFecha(a, b, 'fecha_pedido')))
          for (final d in detalleDe[p['id']] ?? const <Fila>[])
            [
              dia(p['fecha_pedido']),
              nombreClienta[p['cliente_id']],
              nombreMarca[d['marca_id']],
              d['producto'],
              d['cantidad'],
              monto(d['precio']),
              montoEditable(
                centavosDesdeBase(d['precio']) * (d['cantidad'] as int),
              ),
              dia(d['fecha_llegada']),
              dia(d['fecha_entrega']),
              siNo(d['cancelado']),
              siNo(p['anulado']),
              p['notas'],
              p['id'],
            ],
      ]),
    ),
    ArchivoCsv(
      'abonos_$sufijo.csv',
      filasACsv([
        ['Fecha', 'Clienta', 'Monto', 'Notas', 'Anulado'],
        for (final a in [...abonos]..sort((a, b) => porFecha(a, b, 'fecha')))
          [
            dia(a['fecha']),
            nombreClienta[a['cliente_id']],
            monto(a['monto']),
            a['notas'],
            siNo(a['anulado']),
          ],
      ]),
    ),
  ];
}
