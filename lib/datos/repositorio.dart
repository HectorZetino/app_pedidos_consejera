import 'package:uuid/uuid.dart';

import 'archivo.dart';
import 'calendario.dart';
import 'modelos.dart';

String nuevoId() => const Uuid().v4();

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

  /// No toca las fechas: esas se cambian con [marcarLlegada] y [marcarEntrega].
  Future<void> editarProducto(String id, DatosProducto datos);

  /// Una fecha futura queda como prevista; `null` quita la fecha.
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

  Future<List<Movimiento>> movimientos();
  Future<Resumen> resumen();
  Future<List<Archivo>> exportar();
}
