import 'dart:convert';

import 'package:sembast/sembast.dart';

import '../../nucleo/error_para_mostrar.dart';
import '../../nucleo/formatos.dart';
import '../archivo.dart';
import '../csv.dart';
import '../calendario.dart';
import '../modelos.dart';
import '../repositorio.dart';
import 'calculos.dart';
import 'respaldo.dart';

/// Guarda todo en este equipo: un archivo en el teléfono, IndexedDB en la web.
/// Las filas llevan las mismas columnas que las tablas de Supabase, así un
/// respaldo se puede pasar allá más adelante.
class RepositorioLocal implements Repositorio, Respaldo {
  RepositorioLocal(this._db);
  final Database _db;

  static final _tablas = {
    for (final t in tablasDelRespaldo) t: stringMapStoreFactory.store(t),
  };
  static final _ajustes = stringMapStoreFactory.store('ajustes');

  Future<List<Fila>> _leer(String tabla, [DatabaseClient? tx]) async => [
    for (final r in await _tablas[tabla]!.find(tx ?? _db)) {...r.value},
  ];

  /// O entra todo, o no entra nada. En la web se puede repetir si otra
  /// pestaña guardó a la vez, así que [cambio] no debe tocar nada de afuera.
  Future<T> _guardar<T>(Future<T> Function(Transaction tx) cambio) async {
    try {
      return await _db.transaction(cambio);
    } on ErrorParaMostrar {
      rethrow;
    } catch (_) {
      throw const ErrorParaMostrar(
        'Este equipo no pudo guardar. Revisa que tenga espacio libre e inténtalo de nuevo.',
      );
    }
  }

  static String _ahora() => DateTime.now().toUtc().toIso8601String();

  static String? _opcional(String? t) {
    final limpio = t?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }

  /// Devuelve `true` si ese id ya estaba guardado.
  Future<bool> _crear(String tabla, Fila datos) => _guardar((tx) async {
    final registro = _tablas[tabla]!.record(datos['id'] as String);
    if (await registro.exists(tx)) return true;
    await registro.put(tx, datos);
    return false;
  });

  Future<void> _cambiar(String tabla, List<String> ids, Fila datos) =>
      _guardar((tx) async {
        for (final id in ids) {
          if (await _tablas[tabla]!.record(id).update(tx, datos) == null) {
            throw const ErrorParaMostrar(
              'No se encontró lo que querías cambiar. Vuelve a abrir la pantalla y revisa.',
            );
          }
        }
      });

  // Clientas y marcas ----------------------------------------------------------

  Future<List<Fila>> _saldos(List<Fila> clientes) async => vistaSaldos(
    clientes: clientes,
    pedidos: await _leer('pedidos'),
    detalle: await _leer('pedido_detalle'),
    abonos: await _leer('abonos'),
  );

  @override
  Future<List<Clienta>> clientas() async {
    final clientes = await _leer('clientes');
    final saldos = {
      for (final s in (await _saldos(clientes)).map(Saldo.deFila))
        s.clienteId: s,
    };
    return [for (final c in clientes) Clienta.deFila(c, saldos[c['id']])]
      ..sort((a, b) => paraBuscar(a.nombre).compareTo(paraBuscar(b.nombre)));
  }

  @override
  Future<bool> crearClienta(
    String id,
    String nombre,
    String? telefono,
    String? notas,
  ) => _crear('clientes', {
    'id': id,
    'nombre': nombre.trim(),
    'telefono': _opcional(telefono),
    'notas': _opcional(notas),
    'activo': true,
    'creado_en': _ahora(),
  });

  @override
  Future<void> editarClienta(
    String id,
    String nombre,
    String? telefono,
    String? notas,
  ) => _cambiar(
    'clientes',
    [id],
    {
      'nombre': nombre.trim(),
      'telefono': _opcional(telefono),
      'notas': _opcional(notas),
    },
  );

  @override
  Future<void> activarClienta(String id, bool activa) =>
      _cambiar('clientes', [id], {'activo': activa});

  @override
  Future<List<Marca>> marcas() async =>
      (await _leer('marcas')).map(Marca.deFila).toList()
        ..sort((a, b) => paraBuscar(a.nombre).compareTo(paraBuscar(b.nombre)));

  Future<void> _marcaSinRepetir(
    Transaction tx,
    String id,
    String nombre,
  ) async {
    final repetida = (await _leer('marcas', tx)).any(
      (m) =>
          m['id'] != id &&
          paraBuscar(m['nombre'] as String) == paraBuscar(nombre),
    );
    if (repetida) throw const MarcaRepetida();
  }

  @override
  Future<bool> crearMarca(String id, String nombre) => _guardar((tx) async {
    final registro = _tablas['marcas']!.record(id);
    if (await registro.exists(tx)) return true;
    await _marcaSinRepetir(tx, id, nombre);
    await registro.put(tx, {'id': id, 'nombre': nombre.trim(), 'activo': true});
    return false;
  });

  @override
  Future<void> renombrarMarca(String id, String nombre) => _guardar((tx) async {
    await _marcaSinRepetir(tx, id, nombre);
    await _tablas['marcas']!.record(id).update(tx, {'nombre': nombre.trim()});
  });

  @override
  Future<void> activarMarca(String id, bool activa) =>
      _cambiar('marcas', [id], {'activo': activa});

  // Pedidos --------------------------------------------------------------------

  Future<List<Fila>> _vistaPedidos() async => vistaPedidos(
    pedidos: await _leer('pedidos'),
    detalle: await _leer('pedido_detalle'),
    abonos: await _leer('abonos'),
  );

  @override
  Future<List<Pedido>> pedidos() async {
    final nombres = {
      for (final c in await _leer('clientes')) c['id']: c['nombre'] as String,
    };
    final lista = [
      for (final p in await _vistaPedidos())
        Pedido.deFila(p, nombres[p['cliente_id']] ?? ''),
    ];
    return lista..sort((a, b) {
      final f = b.fecha.compareTo(a.fecha);
      return f != 0 ? f : a.id.compareTo(b.id);
    });
  }

  @override
  Future<List<PedidoAnulado>> pedidosAnulados(String clienteId) async => [
    for (final p in await _leer('pedidos'))
      if (p['cliente_id'] == clienteId && p['anulado'] == true)
        PedidoAnulado(
          id: p['id'] as String,
          fecha: fechaDesdeBase(p['fecha_pedido'])!,
        ),
  ]..sort((a, b) => b.fecha.compareTo(a.fecha));

  @override
  Future<DetallePedido> pedido(String id) async {
    final p = await _tablas['pedidos']!.record(id).get(_db);
    if (p == null) throw const ErrorParaMostrar('Este pedido no existe.');
    final clienteId = p['cliente_id'] as String;
    final clienta = await _tablas['clientes']!.record(clienteId).get(_db);
    final nombre = clienta?['nombre'] as String? ?? '';
    final marcas = {
      for (final m in await _leer('marcas')) m['id']: m['nombre'] as String,
    };
    final vista = (await _vistaPedidos())
        .where((v) => v['id'] == id)
        .firstOrNull;
    final detalle =
        (await _leer('pedido_detalle'))
            .where((d) => d['pedido_id'] == id)
            .toList()
          ..sort((a, b) => (a['orden'] as int).compareTo(b['orden'] as int));
    return DetallePedido(
      id: id,
      clienteId: clienteId,
      clienta: nombre,
      fecha: fechaDesdeBase(p['fecha_pedido'])!,
      notas: p['notas'] as String?,
      vigente: vista == null ? null : Pedido.deFila(vista, nombre),
      productos: [
        for (final d in detalle)
          ProductoPedido.deFila(d, marcas[d['marca_id']] ?? ''),
      ],
    );
  }

  @override
  Future<List<ProductoUsado>> productosUsados(String marcaId) async {
    final usados =
        vistaProductosUsados(
          pedidos: await _leer('pedidos'),
          detalle: await _leer('pedido_detalle'),
        ).where((u) => u['marca_id'] == marcaId).toList()..sort((a, b) {
          final f = (b['ultima_fecha'] as String).compareTo(
            a['ultima_fecha'] as String,
          );
          return f != 0
              ? f
              : (a['producto'] as String).compareTo(b['producto'] as String);
        });
    return usados.map(ProductoUsado.deFila).toList();
  }

  static String? _fecha(DateTime? f) => f == null ? null : fechaParaBase(f);

  static Fila _filaProducto(DatosProducto d) => {
    'marca_id': d.marcaId,
    'producto': d.producto.trim(),
    'cantidad': d.cantidad,
    'precio': montoEditable(d.precio),
  };

  static Fila _llegada(DateTime? fecha) {
    final paso = pasoConFecha(fecha);
    return {
      'fecha_llegada': _fecha(paso.real),
      'llegada_prevista': _fecha(paso.prevista),
    };
  }

  static Fila _entrega(DateTime? fecha) {
    final paso = pasoConFecha(fecha);
    return {
      'fecha_entrega': _fecha(paso.real),
      'entrega_prevista': _fecha(paso.prevista),
    };
  }

  Future<int> _siguienteOrden(Transaction tx) async {
    final ultimo = await _tablas['pedido_detalle']!.findFirst(
      tx,
      finder: Finder(sortOrders: [SortOrder('orden', false)]),
    );
    return ((ultimo?.value['orden'] as int?) ?? 0) + 1;
  }

  @override
  Future<bool> crearPedido({
    required String id,
    required String clienteId,
    required DateTime fecha,
    required List<DatosProducto> productos,
    String? notas,
    bool reintento = false,
  }) => _guardar((tx) async {
    if (productos.isEmpty) {
      throw const ErrorParaMostrar('El pedido necesita al menos un producto.');
    }
    final registro = _tablas['pedidos']!.record(id);
    if (await registro.exists(tx)) return true;
    await registro.put(tx, {
      'id': id,
      'cliente_id': clienteId,
      'fecha_pedido': fechaParaBase(fecha),
      'notas': _opcional(notas),
      'anulado': false,
      'creado_en': _ahora(),
    });
    final orden = await _siguienteOrden(tx);
    for (final (i, p) in productos.indexed) {
      final idProducto = nuevoId();
      await _tablas['pedido_detalle']!.record(idProducto).put(tx, {
        'id': idProducto,
        'pedido_id': id,
        ..._filaProducto(p),
        ..._llegada(p.fechaLlegada),
        ..._entrega(p.fechaEntrega),
        'cancelado': false,
        'orden': orden + i,
      });
    }
    return false;
  });

  @override
  Future<void> editarPedido(
    String id,
    String clienteId,
    DateTime fecha,
    String? notas,
  ) => _cambiar(
    'pedidos',
    [id],
    {
      'cliente_id': clienteId,
      'fecha_pedido': fechaParaBase(fecha),
      'notas': _opcional(notas),
    },
  );

  @override
  Future<void> anularPedido(String id) =>
      _cambiar('pedidos', [id], {'anulado': true});

  @override
  Future<bool> agregarProducto(
    String id,
    String pedidoId,
    DatosProducto datos,
  ) => _guardar((tx) async {
    final registro = _tablas['pedido_detalle']!.record(id);
    if (await registro.exists(tx)) return true;
    await registro.put(tx, {
      'id': id,
      'pedido_id': pedidoId,
      ..._filaProducto(datos),
      ..._llegada(datos.fechaLlegada),
      ..._entrega(datos.fechaEntrega),
      'cancelado': false,
      'orden': await _siguienteOrden(tx),
    });
    return false;
  });

  @override
  Future<void> editarProducto(String id, DatosProducto datos) =>
      _cambiar('pedido_detalle', [id], _filaProducto(datos));

  @override
  Future<void> marcarLlegada(List<String> ids, DateTime? fecha) =>
      _cambiar('pedido_detalle', ids, _llegada(fecha));

  @override
  Future<void> marcarEntrega(List<String> ids, DateTime? fecha) =>
      _cambiar('pedido_detalle', ids, _entrega(fecha));

  @override
  Future<void> cancelarProducto(String id, bool cancelado) =>
      _cambiar('pedido_detalle', [id], {'cancelado': cancelado});

  // Abonos ---------------------------------------------------------------------

  @override
  Future<List<Abono>> abonos(String clienteId) async {
    final filas =
        (await _leer('abonos'))
            .where((a) => a['cliente_id'] == clienteId)
            .toList()
          ..sort((a, b) {
            final f = (b['fecha'] as String).compareTo(a['fecha'] as String);
            if (f != 0) return f;
            return DateTime.parse(b['creado_en'] as String)
                .compareTo(DateTime.parse(a['creado_en'] as String));
          });
    return filas.map(Abono.deFila).toList();
  }

  @override
  Future<bool> registrarAbono({
    required String id,
    required String clienteId,
    required DateTime fecha,
    required int monto,
    String? notas,
  }) => _crear('abonos', {
    'id': id,
    'cliente_id': clienteId,
    'fecha': fechaParaBase(fecha),
    'monto': montoEditable(monto),
    'notas': _opcional(notas),
    'anulado': false,
    'creado_en': _ahora(),
  });

  @override
  Future<void> anularAbono(String id) =>
      _cambiar('abonos', [id], {'anulado': true});

  // Inicio y exportación -------------------------------------------------------

  @override
  Future<Resumen> resumen() async => Resumen.deFila(
    vistaResumen(
      saldos: await _saldos(await _leer('clientes')),
      pedidos: await _vistaPedidos(),
    ),
  );

  @override
  Future<List<Movimiento>> movimientos() async => movimientosDelCalendario(
    clientas: {
      for (final c in await _leer('clientes')) c['id']: c['nombre'] as String,
    },
    pedidos: await _leer('pedidos'),
    detalle: (await _leer('pedido_detalle'))
      ..sort((a, b) => (a['orden'] as int).compareTo(b['orden'] as int)),
    abonos: await _leer('abonos'),
  );

  @override
  Future<List<Archivo>> exportar() async {
    final clientes = await _leer('clientes');
    return armarCsv(
      clientes: clientes,
      saldos: await _saldos(clientes),
      marcas: await _leer('marcas'),
      pedidos: await _leer('pedidos'),
      detalle: (await _leer('pedido_detalle'))
        ..sort((a, b) => (a['orden'] as int).compareTo(b['orden'] as int)),
      abonos: await _leer('abonos'),
      fecha: hoy(),
    );
  }

  // Respaldo -------------------------------------------------------------------

  @override
  Future<Archivo> crearRespaldo() async {
    // Todo en una transacción: una foto pareja de las cinco tablas
    final tablas = await _db.transaction(
      (tx) async => {for (final t in tablasDelRespaldo) t: await _leer(t, tx)},
    );
    return Archivo(
      nombre: 'respaldo_pedidos_${fechaParaBase(hoy())}.json',
      tipo: 'application/json',
      bytes: utf8.encode(textoDelRespaldo(tablas, DateTime.now())),
    );
  }

  @override
  Future<void> restaurar(ContenidoRespaldo respaldo) => _guardar((tx) async {
    for (final MapEntry(key: tabla, value: filas) in respaldo.tablas.entries) {
      await _tablas[tabla]!.delete(tx);
      for (final f in filas) {
        await _tablas[tabla]!.record(f['id'] as String).put(tx, f);
      }
    }
  });

  @override
  Future<ConteoRespaldo> conteo() async => ConteoRespaldo(
    clientas: await _tablas['clientes']!.count(_db),
    pedidos: await _tablas['pedidos']!.count(_db),
    abonos: await _tablas['abonos']!.count(_db),
  );

  @override
  Future<DateTime?> ultimoRespaldo() async =>
      fechaDesdeBase((await _ajustes.record('respaldo').get(_db))?['fecha']);

  @override
  Future<void> anotarRespaldo() async {
    await _ajustes.record('respaldo').put(_db, {'fecha': fechaParaBase(hoy())});
  }
}
