import 'dart:convert';

import '../../nucleo/error_para_mostrar.dart';
import '../../nucleo/formatos.dart';
import '../archivo.dart';
import '../modelos.dart';

/// Primero las que otras necesitan: un producto apunta a su pedido, etc.
const tablasDelRespaldo = [
  'clientes',
  'marcas',
  'pedidos',
  'pedido_detalle',
  'abonos',
];

/// Copia completa a un archivo. Solo existe cuando los datos viven en el equipo.
abstract interface class Respaldo {
  Future<Archivo> crearRespaldo();

  /// Cambia todo lo que hay por lo del archivo, de un solo golpe.
  Future<void> restaurar(ContenidoRespaldo respaldo);
  Future<ConteoRespaldo> conteo();
  Future<DateTime?> ultimoRespaldo();
  Future<void> anotarRespaldo();
}

class ConteoRespaldo {
  const ConteoRespaldo({
    required this.clientas,
    required this.pedidos,
    required this.abonos,
  });
  final int clientas;
  final int pedidos;
  final int abonos;

  bool get vacio => clientas == 0 && pedidos == 0 && abonos == 0;

  @override
  String toString() =>
      '${cuenta(clientas, 'clienta', 'clientas')}, '
      '${cuenta(pedidos, 'pedido', 'pedidos')} y '
      '${cuenta(abonos, 'abono', 'abonos')}';
}

class ContenidoRespaldo {
  const ContenidoRespaldo({required this.creadoEn, required this.tablas});
  final DateTime creadoEn;
  final Map<String, List<Fila>> tablas;

  ConteoRespaldo get conteo => ConteoRespaldo(
    clientas: tablas['clientes']!.length,
    pedidos: tablas['pedidos']!.length,
    abonos: tablas['abonos']!.length,
  );
}

String textoDelRespaldo(Map<String, List<Fila>> tablas, DateTime cuando) =>
    jsonEncode({
      'app': 'pedidos_catalogo',
      'version': 1,
      'creado_en': cuando.toIso8601String(),
      'tablas': tablas,
    });

/// Lee y revisa el archivo completo antes de tocar nada. Si algo no cuadra,
/// lanza un error y los datos del equipo se quedan como estaban.
ContenidoRespaldo leerRespaldo(String texto) {
  final Object? datos;
  try {
    datos = jsonDecode(texto.startsWith('\uFEFF') ? texto.substring(1) : texto);
  } on FormatException {
    throw const ErrorParaMostrar(
      'Ese archivo no es un respaldo de esta app, o llegó incompleto. '
      'Busca uno que se llame respaldo_pedidos_ y la fecha.',
    );
  }
  if (datos is! Map || datos['app'] != 'pedidos_catalogo') {
    throw const ErrorParaMostrar(
      'Ese archivo no es un respaldo de esta app. '
      'Busca uno que se llame respaldo_pedidos_ y la fecha.',
    );
  }
  if (datos['version'] != 1) {
    throw const ErrorParaMostrar(
      'Ese respaldo es de una versión más nueva. Actualiza la app e inténtalo de nuevo.',
    );
  }
  try {
    final origen = datos['tablas'] as Map;
    final tablas = {
      for (final t in tablasDelRespaldo)
        t: [
          for (final f in origen[t] as List)
            Map<String, dynamic>.from(f as Map),
        ],
    };
    _revisar(tablas);
    return ContenidoRespaldo(
      creadoEn: DateTime.parse(datos['creado_en'] as String),
      tablas: tablas,
    );
  } catch (_) {
    throw const ErrorParaMostrar(
      'Ese respaldo está dañado, así que no se cambió nada. Prueba con otro.',
    );
  }
}

/// Las mismas reglas que pone la base de Supabase, menos una: un producto sin
/// su pedido o sin su marca no invalida el respaldo. Vale más recuperar todo lo
/// demás; la app lo ignora o muestra la marca en blanco.
void _revisar(Map<String, List<Fila>> tablas) {
  void exigir(bool bien) {
    if (!bien) throw const FormatException();
  }

  for (final filas in tablas.values) {
    exigir({for (final f in filas) f['id']}.length == filas.length);
    exigir(
      filas.every((f) => f['id'] is String && (f['id'] as String).isNotEmpty),
    );
  }
  bool texto(Object? t) => t is String && t.trim().isNotEmpty;
  bool opcional(Object? t) => t == null || t is String;
  bool dia(Object? f) =>
      f is String &&
      RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(f) &&
      DateTime.tryParse(f) != null;
  bool momento(Object? f) => f is String && DateTime.tryParse(f) != null;
  int? monto(Object? m) =>
      m is String && RegExp(r'^\d{1,8}\.\d{2}$').hasMatch(m)
      ? centavosDesdeBase(m)
      : null;

  for (final c in tablas['clientes']!) {
    exigir(
      texto(c['nombre']) && c['activo'] is bool && momento(c['creado_en']),
    );
    exigir(opcional(c['telefono']) && opcional(c['notas']));
  }
  for (final m in tablas['marcas']!) {
    exigir(texto(m['nombre']) && m['activo'] is bool);
  }
  for (final p in tablas['pedidos']!) {
    exigir(p['cliente_id'] is String && dia(p['fecha_pedido']));
    exigir(
      p['anulado'] is bool && momento(p['creado_en']) && opcional(p['notas']),
    );
  }
  for (final d in tablas['pedido_detalle']!) {
    exigir(d['pedido_id'] is String && d['marca_id'] is String);
    exigir(
      texto(d['producto']) &&
          d['cantidad'] is int &&
          (d['cantidad'] as int) > 0,
    );
    exigir(
      monto(d['precio']) != null && d['cancelado'] is bool && d['orden'] is int,
    );
    exigir(d['fecha_llegada'] == null || dia(d['fecha_llegada']));
    exigir(d['fecha_entrega'] == null || dia(d['fecha_entrega']));
    // Los respaldos de antes no traen estas dos
    exigir(d['llegada_prevista'] == null || dia(d['llegada_prevista']));
    exigir(d['entrega_prevista'] == null || dia(d['entrega_prevista']));
  }
  for (final a in tablas['abonos']!) {
    exigir(a['cliente_id'] is String && dia(a['fecha']));
    exigir(
      (monto(a['monto']) ?? 0) > 0 &&
          a['anulado'] is bool &&
          momento(a['creado_en']),
    );
    exigir(opcional(a['notas']));
  }
}
