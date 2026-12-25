import '../nucleo/formatos.dart';

typedef Fila = Map<String, dynamic>;

/// Saldo tal como lo calcula la vista `v_saldos`.
/// Positivo = debe; negativo = saldo a favor.
class Saldo {
  const Saldo({
    required this.clienteId,
    required this.saldo,
    required this.debeEntregado,
    this.totalPedido = 0,
    this.totalAbonado = 0,
    this.ultimoAbono,
  });

  factory Saldo.deFila(Fila f) => Saldo(
    clienteId: f['cliente_id'] as String,
    saldo: centavosDesdeBase(f['saldo']),
    debeEntregado: centavosDesdeBase(f['debe_entregado']),
    totalPedido: centavosDesdeBase(f['total_pedido']),
    totalAbonado: centavosDesdeBase(f['total_abonado']),
    ultimoAbono: fechaDesdeBase(f['ultimo_abono']),
  );

  final String clienteId;
  final int saldo;
  final int debeEntregado;
  final int totalPedido;
  final int totalAbonado;
  final DateTime? ultimoAbono;
}

class Clienta {
  const Clienta({
    required this.id,
    required this.nombre,
    required this.saldo,
    this.telefono,
    this.notas,
    this.activa = true,
  });

  factory Clienta.deFila(Fila f, Saldo? saldo) => Clienta(
    id: f['id'] as String,
    nombre: f['nombre'] as String,
    telefono: f['telefono'] as String?,
    notas: f['notas'] as String?,
    activa: f['activo'] as bool,
    saldo:
        saldo ??
        Saldo(clienteId: f['id'] as String, saldo: 0, debeEntregado: 0),
  );

  final String id;
  final String nombre;
  final String? telefono;
  final String? notas;
  final bool activa;
  final Saldo saldo;
}

class Marca {
  const Marca({required this.id, required this.nombre, this.activa = true});

  factory Marca.deFila(Fila f) => Marca(
    id: f['id'] as String,
    nombre: f['nombre'] as String,
    activa: f['activo'] as bool,
  );

  final String id;
  final String nombre;
  final bool activa;
}

/// Un pedido vigente con lo que calcula la vista `v_pedidos`.
class Pedido {
  const Pedido({
    required this.id,
    required this.clienteId,
    required this.clienta,
    required this.fecha,
    required this.productos,
    required this.porLlegar,
    required this.porEntregar,
    required this.total,
    required this.pagado,
    required this.pendiente,
    this.fechaPagado,
    this.llegadaPrevista,
    this.entregaPrevista,
    this.notas,
  });

  factory Pedido.deFila(Fila f, String clienta) => Pedido(
    id: f['id'] as String,
    clienteId: f['cliente_id'] as String,
    clienta: clienta,
    fecha: fechaDesdeBase(f['fecha_pedido'])!,
    notas: f['notas'] as String?,
    productos: f['productos'] as int,
    porLlegar: f['por_llegar'] as int,
    porEntregar: f['por_entregar'] as int,
    total: centavosDesdeBase(f['total']),
    pagado: centavosDesdeBase(f['pagado']),
    pendiente: centavosDesdeBase(f['pendiente']),
    fechaPagado: fechaDesdeBase(f['fecha_pagado']),
    llegadaPrevista: fechaDesdeBase(f['llegada_prevista']),
    entregaPrevista: fechaDesdeBase(f['entrega_prevista']),
  );

  final String id;
  final String clienteId;
  final String clienta;
  final DateTime fecha;
  final String? notas;

  /// Productos sin contar los cancelados
  final int productos;
  final int porLlegar;
  final int porEntregar;
  final int total;
  final int pagado;
  final int pendiente;
  final DateTime? fechaPagado;

  /// La fecha prevista más cercana entre lo que falta que llegue
  final DateTime? llegadaPrevista;

  /// La fecha prevista más cercana entre lo que falta entregar
  final DateTime? entregaPrevista;

  bool get entregadoCompleto =>
      productos > 0 && porLlegar == 0 && porEntregar == 0;
}

enum FiltroPedidos {
  todos('Todos'),
  porLlegar('Por llegar'),
  porEntregar('Por entregar'),
  entregadoSinPagar('Entregado sin pagar'),
  pagado('Pagado');

  const FiltroPedidos(this.titulo);
  final String titulo;

  bool acepta(Pedido p) => switch (this) {
    todos => true,
    porLlegar => p.porLlegar > 0,
    porEntregar => p.porEntregar > 0,
    entregadoSinPagar => p.entregadoCompleto && p.pendiente > 0,
    pagado => p.fechaPagado != null,
  };
}

enum EstadoProducto { porLlegar, porEntregar, entregado, cancelado }

/// Un producto dentro de un pedido (`pedido_detalle`).
class ProductoPedido {
  const ProductoPedido({
    required this.id,
    required this.marcaId,
    required this.marca,
    required this.producto,
    required this.cantidad,
    required this.precio,
    this.fechaLlegada,
    this.fechaEntrega,
    this.llegadaPrevista,
    this.entregaPrevista,
    this.cancelado = false,
  });

  factory ProductoPedido.deFila(Fila f, String marca) => ProductoPedido(
    id: f['id'] as String,
    marcaId: f['marca_id'] as String,
    marca: marca,
    producto: f['producto'] as String,
    cantidad: f['cantidad'] as int,
    precio: centavosDesdeBase(f['precio']),
    fechaLlegada: fechaDesdeBase(f['fecha_llegada']),
    fechaEntrega: fechaDesdeBase(f['fecha_entrega']),
    llegadaPrevista: fechaDesdeBase(f['llegada_prevista']),
    entregaPrevista: fechaDesdeBase(f['entrega_prevista']),
    cancelado: f['cancelado'] as bool,
  );

  final String id;
  final String marcaId;
  final String marca;
  final String producto;
  final int cantidad;
  final int precio;
  final DateTime? fechaLlegada;
  final DateTime? fechaEntrega;

  /// Cuándo se espera; no cuenta como llegado ni entregado hasta marcarlo.
  final DateTime? llegadaPrevista;
  final DateTime? entregaPrevista;
  final bool cancelado;

  int get subtotal => cantidad * precio;

  EstadoProducto get estado {
    if (cancelado) return EstadoProducto.cancelado;
    if (fechaEntrega != null) return EstadoProducto.entregado;
    if (fechaLlegada != null) return EstadoProducto.porEntregar;
    return EstadoProducto.porLlegar;
  }
}

/// Reparte la fecha elegida: hoy o antes es algo que ya pasó; después de hoy es
/// solo una fecha prevista.
({DateTime? real, DateTime? prevista}) pasoConFecha(DateTime? fecha) =>
    fecha != null && fecha.isAfter(hoy())
    ? (real: null, prevista: fecha)
    : (real: fecha, prevista: null);

/// Lo que ella llena al agregar o corregir un producto.
class DatosProducto {
  const DatosProducto({
    required this.marcaId,
    required this.marca,
    required this.producto,
    required this.cantidad,
    required this.precio,
    this.fechaLlegada,
    this.fechaEntrega,
  });

  final String marcaId;
  final String marca;
  final String producto;
  final int cantidad;
  final int precio;

  /// Un día futuro se guarda como fecha prevista: ver [pasoConFecha].
  final DateTime? fechaLlegada;
  final DateTime? fechaEntrega;

  int get subtotal => cantidad * precio;

  DatosProducto conFechas({DateTime? llegada, DateTime? entrega}) =>
      DatosProducto(
        marcaId: marcaId,
        marca: marca,
        producto: producto,
        cantidad: cantidad,
        precio: precio,
        fechaLlegada: llegada,
        fechaEntrega: entrega,
      );
}

class DetallePedido {
  const DetallePedido({
    required this.id,
    required this.clienteId,
    required this.clienta,
    required this.fecha,
    required this.productos,
    this.notas,
    this.vigente,
  });

  final String id;
  final String clienteId;
  final String clienta;
  final DateTime fecha;
  final String? notas;
  final List<ProductoPedido> productos;

  /// Totales de `v_pedidos`; `null` cuando el pedido está anulado.
  final Pedido? vigente;

  bool get anulado => vigente == null;
}

class PedidoAnulado {
  const PedidoAnulado({required this.id, required this.fecha});
  final String id;
  final DateTime fecha;
}

/// Un producto que ya se pidió antes, con su último precio.
class ProductoUsado {
  const ProductoUsado({required this.producto, required this.precio});

  factory ProductoUsado.deFila(Fila f) => ProductoUsado(
    producto: f['producto'] as String,
    precio: centavosDesdeBase(f['precio']),
  );

  final String producto;
  final int precio;
}

class Abono {
  const Abono({
    required this.id,
    required this.fecha,
    required this.monto,
    this.notas,
    this.anulado = false,
  });

  factory Abono.deFila(Fila f) => Abono(
    id: f['id'] as String,
    fecha: fechaDesdeBase(f['fecha'])!,
    monto: centavosDesdeBase(f['monto']),
    notas: f['notas'] as String?,
    anulado: f['anulado'] as bool,
  );

  final String id;
  final DateTime fecha;
  final int monto;
  final String? notas;
  final bool anulado;
}

/// Los números de Inicio (`v_resumen`).
class Resumen {
  const Resumen({
    required this.totalDeben,
    required this.clientasDeben,
    required this.porEntregar,
    required this.porLlegar,
  });

  factory Resumen.deFila(Fila f) => Resumen(
    totalDeben: centavosDesdeBase(f['total_deben']),
    clientasDeben: (f['clientas_deben'] as num).toInt(),
    porEntregar: (f['por_entregar'] as num).toInt(),
    porLlegar: (f['por_llegar'] as num).toInt(),
  );

  final int totalDeben;
  final int clientasDeben;
  final int porEntregar;
  final int porLlegar;
}
