import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'calendario.dart';
import 'local/respaldo.dart';
import 'modelos.dart';
import 'repositorio.dart';
import 'sesion.dart';

/// Se definen en main.dart (y en las pruebas, con datos de mentira).
final sesionProvider = Provider<Sesion>((ref) => throw UnimplementedError());
final repositorioProvider = Provider<Repositorio>(
  (ref) => throw UnimplementedError(),
);

/// Copias de seguridad; solo hay cuando los datos viven en este equipo.
final respaldoProvider = Provider<Respaldo?>((ref) => null);

final ultimoRespaldoProvider = FutureProvider.autoDispose<DateTime?>((ref) {
  ref.watch(versionProvider);
  return ref.watch(respaldoProvider)?.ultimoRespaldo();
});

/// Id de quien entró, o `null` sin sesión.
class Usuario extends Notifier<String?> {
  @override
  String? build() {
    final sesion = ref.watch(sesionProvider);
    final escucha = sesion.cambios.listen((id) => state = id);
    ref.onDispose(escucha.cancel);
    return sesion.usuarioId;
  }
}

final usuarioProvider = NotifierProvider<Usuario, String?>(Usuario.new);

/// Sube cada vez que algo se guarda; todas las listas se vuelven a leer.
class Version extends Notifier<int> {
  @override
  int build() => 0;
  void actualizar() => state++;
}

final versionProvider = NotifierProvider<Version, int>(Version.new);

/// Las lecturas dependen del usuario: al salir, no queda nada en memoria.
Repositorio _repo(Ref ref) {
  ref.watch(usuarioProvider);
  ref.watch(versionProvider);
  return ref.watch(repositorioProvider);
}

final clientasProvider = FutureProvider.autoDispose<List<Clienta>>(
  (ref) => _repo(ref).clientas(),
);

final marcasProvider = FutureProvider.autoDispose<List<Marca>>(
  (ref) => _repo(ref).marcas(),
);

final pedidosProvider = FutureProvider.autoDispose<List<Pedido>>(
  (ref) => _repo(ref).pedidos(),
);

final pedidoProvider = FutureProvider.autoDispose.family<DetallePedido, String>(
  (ref, id) => _repo(ref).pedido(id),
);

final pedidosAnuladosProvider = FutureProvider.autoDispose
    .family<List<PedidoAnulado>, String>(
      (ref, clienteId) => _repo(ref).pedidosAnulados(clienteId),
    );

final productosUsadosProvider = FutureProvider.autoDispose
    .family<List<ProductoUsado>, String>(
      (ref, marcaId) => _repo(ref).productosUsados(marcaId),
    );

final abonosProvider = FutureProvider.autoDispose.family<List<Abono>, String>(
  (ref, clienteId) => _repo(ref).abonos(clienteId),
);

final movimientosProvider = FutureProvider.autoDispose<List<Movimiento>>(
  (ref) => _repo(ref).movimientos(),
);

final resumenProvider = FutureProvider.autoDispose<Resumen>(
  (ref) => _repo(ref).resumen(),
);

/// Filtro elegido en Pedidos; Inicio también lo cambia.
class FiltroElegido extends Notifier<FiltroPedidos> {
  @override
  FiltroPedidos build() => FiltroPedidos.todos;
  void elegir(FiltroPedidos f) => state = f;
}

final filtroPedidosProvider = NotifierProvider<FiltroElegido, FiltroPedidos>(
  FiltroElegido.new,
);
