import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../nucleo/errores.dart';
import '../nucleo/formatos.dart';
import 'csv.dart';
import 'modelos.dart';

/// Todo lo que la app lee y guarda.
///
/// Los métodos que crean algo reciben el `id` ya hecho y devuelven `true` si
/// eso YA estaba guardado de un intento anterior (se cortó la señal justo
/// después de guardar). Así, tocar "Guardar" otra vez nunca duplica.
abstract interface class Repositorio {
  Future<List<Clienta>> clientas();
  Future<bool> crearClienta(
    String id,
    String nombre,
    String? telefono,
    String? notas,
  );
  Future<void> editarClienta(
    String id,
    String nombre,
    String? telefono,
    String? notas,
  );
  Future<void> activarClienta(String id, bool activa);

  Future<List<Marca>> marcas();
  Future<bool> crearMarca(String id, String nombre);
  Future<void> renombrarMarca(String id, String nombre);
  Future<void> activarMarca(String id, bool activa);

  Future<List<Pedido>> pedidos();
  Future<List<PedidoAnulado>> pedidosAnulados(String clienteId);
  Future<DetallePedido> pedido(String id);
  Future<List<ProductoUsado>> productosUsados(String marcaId);
  Future<bool> crearPedido({
    required String id,
    required String clienteId,
    required DateTime fecha,
    required List<DatosProducto> productos,
    String? notas,
    bool reintento = false,
  });
  Future<void> editarPedido(
    String id,
    String clienteId,
    DateTime fecha,
    String? notas,
  );
  Future<void> anularPedido(String id);
  Future<bool> agregarProducto(String id, String pedidoId, DatosProducto datos);
  Future<void> editarProducto(String id, DatosProducto datos);
  Future<void> marcarLlegada(List<String> ids, DateTime? fecha);
  Future<void> marcarEntrega(List<String> ids, DateTime? fecha);
  Future<void> cancelarProducto(String id, bool cancelado);

  Future<List<Abono>> abonos(String clienteId);
  Future<bool> registrarAbono({
    required String id,
    required String clienteId,
    required DateTime fecha,
    required int monto,
    String? notas,
  });
  Future<void> anularAbono(String id);

  Future<Resumen> resumen();
  Future<List<ArchivoCsv>> exportar();
}

/// Con mala señal, avisar pronto en vez de dejarla esperando.
const opcionesDeConsulta = PostgrestClientOptions(
  retryCount: 1,
  requestTimeout: Duration(seconds: 15),
);

class RepositorioSupabase implements Repositorio {
  RepositorioSupabase(this._db);
  final SupabaseClient _db;

  static const _pagina = 1000;

  /// Supabase entrega como máximo 1000 filas por consulta; esto las pide
  /// por tandas para que con los años no falte nada en las sumas ni las listas.
  Future<List<Fila>> _todo(
    PostgrestTransformBuilder<PostgrestList> Function() consulta,
  ) async {
    final filas = <Fila>[];
    while (true) {
      final tanda = await consulta().range(
        filas.length,
        filas.length + _pagina - 1,
      );
      filas.addAll(tanda);
      if (tanda.length < _pagina) return filas;
    }
  }

  Future<bool> _crear(String tabla, Fila datos) async {
    try {
      await _db.from(tabla).insert(datos);
      return false;
    } on PostgrestException catch (e) {
      // Choca el id, no el nombre: es el mismo registro de un intento anterior
      if (e.code == '23505' && '${e.message} ${e.details}'.contains('_pkey')) {
        return true;
      }
      if (e.code == '23505' && '${e.details}'.contains('(id)=')) return true;
      rethrow;
    }
  }

  /// Cambia filas y comprueba que de verdad cambiaron.
  Future<void> _cambiar(String tabla, List<String> ids, Fila datos) async {
    final cambiadas = await _db
        .from(tabla)
        .update(datos)
        .inFilter('id', ids)
        .select('id');
    if (cambiadas.length != ids.length) {
      throw const ErrorParaMostrar(
        'No se encontró lo que querías cambiar. Actualiza la pantalla y revisa.',
      );
    }
  }

  static String? _opcional(String? t) {
    final limpio = t?.trim() ?? '';
    return limpio.isEmpty ? null : limpio;
  }

  // Clientas y marcas ----------------------------------------------------------

  @override
  Future<List<Clienta>> clientas() async {
    final (filas, saldos) = await (
      _todo(
        () => _db
            .from('clientes')
            .select()
            .order('nombre', ascending: true)
            .order('id', ascending: true),
      ),
      _todo(
        () =>
            _db.from('v_saldos').select().order('cliente_id', ascending: true),
      ),
    ).wait.sinEnvolver;
    final porId = {for (final s in saldos.map(Saldo.deFila)) s.clienteId: s};
    final lista = [for (final f in filas) Clienta.deFila(f, porId[f['id']])];
    return lista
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
  Future<List<Marca>> marcas() async {
    final filas = await _todo(
      () => _db
          .from('marcas')
          .select()
          .order('nombre', ascending: true)
          .order('id', ascending: true),
    );
    return filas.map(Marca.deFila).toList()
      ..sort((a, b) => paraBuscar(a.nombre).compareTo(paraBuscar(b.nombre)));
  }

  @override
  Future<bool> crearMarca(String id, String nombre) =>
      _crear('marcas', {'id': id, 'nombre': nombre.trim()});

  @override
  Future<void> renombrarMarca(String id, String nombre) =>
      _cambiar('marcas', [id], {'nombre': nombre.trim()});

  @override
  Future<void> activarMarca(String id, bool activa) =>
      _cambiar('marcas', [id], {'activo': activa});

  // Pedidos --------------------------------------------------------------------

  Future<Map<String, String>> _nombres(String tabla) async => {
    for (final f in await _todo(
      () => _db.from(tabla).select('id,nombre').order('id', ascending: true),
    ))
      f['id'] as String: f['nombre'] as String,
  };

  @override
  Future<List<Pedido>> pedidos() async {
    final (filas, nombres) = await (
      _todo(
        () => _db
            .from('v_pedidos')
            .select()
            .order('fecha_pedido', ascending: false)
            .order('id', ascending: true),
      ),
      _nombres('clientes'),
    ).wait.sinEnvolver;
    return [
      for (final f in filas) Pedido.deFila(f, nombres[f['cliente_id']] ?? ''),
    ];
  }

  @override
  Future<List<PedidoAnulado>> pedidosAnulados(String clienteId) async {
    final filas = await _todo(
      () => _db
          .from('pedidos')
          .select('id,fecha_pedido')
          .eq('cliente_id', clienteId)
          .eq('anulado', true)
          .order('fecha_pedido', ascending: false)
          .order('id', ascending: true),
    );
    return [
      for (final f in filas)
        PedidoAnulado(
          id: f['id'] as String,
          fecha: fechaDesdeBase(f['fecha_pedido'])!,
        ),
    ];
  }

  @override
  Future<DetallePedido> pedido(String id) async {
    final (pedidos, vigentes, detalle, marcas) = await (
      _todo(
        () => _db
            .from('pedidos')
            .select()
            .eq('id', id)
            .order('id', ascending: true),
      ),
      _todo(
        () => _db
            .from('v_pedidos')
            .select()
            .eq('id', id)
            .order('id', ascending: true),
      ),
      _todo(
        () => _db
            .from('pedido_detalle')
            .select()
            .eq('pedido_id', id)
            .order('orden', ascending: true),
      ),
      _nombres('marcas'),
    ).wait.sinEnvolver;
    if (pedidos.isEmpty) throw const ErrorParaMostrar('Este pedido no existe.');
    final p = pedidos.single;
    final clienta = await _db
        .from('clientes')
        .select('nombre')
        .eq('id', p['cliente_id'] as String)
        .single();
    final nombre = clienta['nombre'] as String;
    return DetallePedido(
      id: id,
      clienteId: p['cliente_id'] as String,
      clienta: nombre,
      fecha: fechaDesdeBase(p['fecha_pedido'])!,
      notas: p['notas'] as String?,
      vigente: vigentes.isEmpty ? null : Pedido.deFila(vigentes.single, nombre),
      productos: [
        for (final f in detalle)
          ProductoPedido.deFila(f, marcas[f['marca_id']] ?? ''),
      ],
    );
  }

  @override
  Future<List<ProductoUsado>> productosUsados(String marcaId) async {
    final filas = await _todo(
      () => _db
          .from('v_productos_usados')
          .select()
          .eq('marca_id', marcaId)
          .order('ultima_fecha', ascending: false)
          .order('producto', ascending: true),
    );
    return filas.map(ProductoUsado.deFila).toList();
  }

  @override
  Future<bool> crearPedido({
    required String id,
    required String clienteId,
    required DateTime fecha,
    required List<DatosProducto> productos,
    String? notas,
    bool reintento = false,
  }) async {
    if (reintento) {
      final previo = await _db.from('pedidos').select('id').eq('id', id);
      if (previo.isNotEmpty) return true;
    }
    await _db.rpc<Object?>(
      'crear_pedido',
      params: {
        'p_id': id,
        'p_cliente_id': clienteId,
        'p_fecha': fechaParaBase(fecha),
        'p_notas': _opcional(notas),
        'p_productos': [
          for (final p in productos)
            {
              'marca_id': p.marcaId,
              'producto': p.producto,
              'cantidad': p.cantidad,
              'precio': montoEditable(p.precio),
            },
        ],
      },
    );
    return false;
  }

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

  static String? _fecha(DateTime? f) => f == null ? null : fechaParaBase(f);

  static Fila _filaProducto(DatosProducto d) => {
    'marca_id': d.marcaId,
    'producto': d.producto.trim(),
    'cantidad': d.cantidad,
    'precio': montoEditable(d.precio),
    'fecha_llegada': _fecha(d.fechaLlegada),
    'fecha_entrega': _fecha(d.fechaEntrega),
  };

  @override
  Future<bool> agregarProducto(
    String id,
    String pedidoId,
    DatosProducto datos,
  ) => _crear('pedido_detalle', {
    'id': id,
    'pedido_id': pedidoId,
    ..._filaProducto(datos),
  });

  @override
  Future<void> editarProducto(String id, DatosProducto datos) =>
      _cambiar('pedido_detalle', [id], _filaProducto(datos));

  @override
  Future<void> marcarLlegada(List<String> ids, DateTime? fecha) =>
      _cambiar('pedido_detalle', ids, {'fecha_llegada': _fecha(fecha)});

  @override
  Future<void> marcarEntrega(List<String> ids, DateTime? fecha) =>
      _cambiar('pedido_detalle', ids, {'fecha_entrega': _fecha(fecha)});

  @override
  Future<void> cancelarProducto(String id, bool cancelado) =>
      _cambiar('pedido_detalle', [id], {'cancelado': cancelado});

  // Abonos ---------------------------------------------------------------------

  @override
  Future<List<Abono>> abonos(String clienteId) async {
    final filas = await _todo(
      () => _db
          .from('abonos')
          .select()
          .eq('cliente_id', clienteId)
          .order('fecha', ascending: false)
          .order('creado_en', ascending: false)
          .order('id', ascending: true),
    );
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
  });

  @override
  Future<void> anularAbono(String id) =>
      _cambiar('abonos', [id], {'anulado': true});

  // Inicio y exportación -------------------------------------------------------

  @override
  Future<Resumen> resumen() async =>
      Resumen.deFila(await _db.from('v_resumen').select().single());

  @override
  Future<List<ArchivoCsv>> exportar() async {
    Future<List<Fila>> tabla(String nombre, [String orden = 'id']) =>
        _todo(() => _db.from(nombre).select().order(orden, ascending: true));
    final (clientes, saldos, marcas, pedidos) = await (
      tabla('clientes'),
      tabla('v_saldos', 'cliente_id'),
      tabla('marcas'),
      tabla('pedidos'),
    ).wait.sinEnvolver;
    final (detalle, abonos) = await (
      tabla('pedido_detalle', 'orden'),
      tabla('abonos'),
    ).wait.sinEnvolver;
    return armarCsv(
      clientes: clientes,
      saldos: saldos,
      marcas: marcas,
      pedidos: pedidos,
      detalle: detalle,
      abonos: abonos,
      fecha: hoy(),
    );
  }
}

extension<T> on Future<T> {
  /// `.wait` envuelve los errores en ParallelWaitError; esto devuelve el
  /// original para poder explicar qué pasó.
  Future<T> get sinEnvolver async {
    try {
      return await this;
    } on ParallelWaitError catch (e) {
      final errores = switch (e.errors) {
        (AsyncError? a, AsyncError? b) => [a, b],
        (AsyncError? a, AsyncError? b, AsyncError? c, AsyncError? d) => [
          a,
          b,
          c,
          d,
        ],
        _ => <AsyncError?>[],
      };
      throw errores.whereType<AsyncError>().firstOrNull?.error ?? e;
    }
  }
}
