import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pedidos_catalogo/app.dart';
import 'package:pedidos_catalogo/datos/modelos.dart';
import 'package:pedidos_catalogo/datos/proveedores.dart';
import 'package:pedidos_catalogo/datos/repositorio.dart';
import 'package:pedidos_catalogo/datos/sesion.dart';

class SesionFalsa implements Sesion {
  SesionFalsa(this.usuarioId);
  final _cambios = StreamController<String?>.broadcast();

  @override
  String? usuarioId;
  @override
  bool get conCuenta => true;
  @override
  String? get correo => 'prueba@example.com';
  @override
  Stream<String?> get cambios => _cambios.stream;
  @override
  Future<void> entrar(String correo, String contrasena) async =>
      _cambios.add(usuarioId = 'u1');
  @override
  Future<void> salir() async => _cambios.add(usuarioId = null);
}

Clienta clienta(String id, String nombre, int saldo, {int entregado = 0}) =>
    Clienta(
      id: id,
      nombre: nombre,
      telefono: '55550101',
      saldo: Saldo(clienteId: id, saldo: saldo, debeEntregado: entregado),
    );

/// Datos fijos. Lo que una prueba no espera usar, falla.
class RepositorioFalso extends Fake implements Repositorio {
  int lecturas = 0;
  bool sinSenal = false;
  final intentos = <({String id, bool reintento})>[];
  final abonosGuardados = <int>[];

  @override
  Future<Resumen> resumen() async {
    lecturas++;
    return const Resumen(
      totalDeben: 35000,
      clientasDeben: 2,
      porEntregar: 1,
      porLlegar: 3,
    );
  }

  @override
  Future<List<Clienta>> clientas() async {
    lecturas++;
    return [
      clienta('a', 'Ana', 5000),
      clienta('b', 'Berta', -2000),
      clienta('m', 'Marta', 30000, entregado: 10000),
    ];
  }

  @override
  Future<List<Marca>> marcas() async => const [Marca(id: 'x', nombre: 'Azul')];

  @override
  Future<List<ProductoUsado>> productosUsados(String marcaId) async => const [
    ProductoUsado(producto: 'Crema', precio: 4500),
  ];

  @override
  Future<bool> crearPedido({
    required String id,
    required String clienteId,
    required DateTime fecha,
    required List<DatosProducto> productos,
    String? notas,
    bool reintento = false,
  }) async {
    intentos.add((id: id, reintento: reintento));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (sinSenal) throw TimeoutException('sin señal');
    return false;
  }

  @override
  Future<bool> registrarAbono({
    required String id,
    required String clienteId,
    required DateTime fecha,
    required int monto,
    String? notas,
  }) async {
    abonosGuardados.add(monto);
    return false;
  }

  @override
  Future<DetallePedido> pedido(String id) async => DetallePedido(
    id: id,
    clienteId: 'a',
    clienta: 'Ana',
    fecha: DateTime(2026, 12, 1),
    productos: const [],
  );
}

Future<void> abrir(
  WidgetTester t,
  RepositorioFalso repo, {
  String? usuario = 'u1',
}) async {
  t.view.physicalSize = const Size(400, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sesionProvider.overrideWithValue(SesionFalsa(usuario)),
        repositorioProvider.overrideWithValue(repo),
      ],
      child: const AppPedidos(),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tocar(WidgetTester t, Finder f) async {
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('sin sesión no se pide ni se ve ningún dato', (t) async {
    final repo = RepositorioFalso();
    await abrir(t, repo, usuario: null);
    expect(find.text('Contraseña'), findsOneWidget);
    expect(find.text('Te deben'), findsNothing);
    expect(repo.lecturas, 0);

    await t.enterText(find.byType(TextFormField).first, 'prueba@example.com');
    await t.enterText(find.byType(TextFormField).last, 'secreta');
    await tocar(t, find.text('Entrar'));
    expect(find.text('Q350.00'), findsOneWidget);
  });

  testWidgets('Me deben va de mayor a menor y deja fuera los saldos a favor', (
    t,
  ) async {
    await abrir(t, RepositorioFalso());
    await tocar(t, find.text('Me deben'));
    expect(find.text('Q350.00'), findsOneWidget);
    expect(find.text('Berta'), findsNothing);
    expect(
      t.getTopLeft(find.text('Marta')).dy,
      lessThan(t.getTopLeft(find.text('Ana')).dy),
    );
  });

  testWidgets(
    'sin señal: avisa, conserva el pedido y reintenta con el mismo id',
    (t) async {
      final repo = RepositorioFalso()..sinSenal = true;
      await abrir(t, repo);
      await tocar(t, find.text('Nuevo pedido'));
      await tocar(t, find.text('Guardar pedido'));
      expect(find.text('Elige la clienta'), findsOneWidget);
      expect(repo.intentos, isEmpty);

      await tocar(t, find.byIcon(Icons.chevron_right));
      await tocar(t, find.text('Ana'));
      await tocar(t, find.text('Agregar producto'));
      await tocar(t, find.byType(DropdownButtonFormField<String>));
      await tocar(t, find.text('Azul').last);
      await tocar(t, find.text('Crema · Q45.00'));
      await tocar(t, find.text('Agregar · Q45.00'));
      expect(find.text('Crema'), findsOneWidget);

      // Dos toques seguidos solo guardan una vez
      await t.tap(find.text('Guardar pedido'));
      await t.pump();
      await t.tap(find.text('Guardar pedido'), warnIfMissed: false);
      await t.pumpAndSettle();
      expect(repo.intentos, hasLength(1));
      expect(
        find.textContaining('Lo que escribiste sigue aquí'),
        findsOneWidget,
      );
      expect(find.text('Crema'), findsOneWidget);
      expect(find.text('Pedido guardado'), findsNothing);

      repo.sinSenal = false;
      await tocar(t, find.text('Guardar pedido'));
      expect(find.text('Pedido guardado'), findsOneWidget);
      expect(repo.intentos.last.id, repo.intentos.first.id);
      expect(repo.intentos.last.reintento, isTrue);
    },
  );

  testWidgets('un abono en cero no se guarda; "Pagó todo" pone el saldo', (
    t,
  ) async {
    final repo = RepositorioFalso();
    await abrir(t, repo);
    await tocar(t, find.text('Me deben'));
    await tocar(t, find.text('Abono').first);
    await t.enterText(find.widgetWithText(TextFormField, 'Monto'), '0');
    await tocar(t, find.text('Guardar abono'));
    expect(find.text('El monto debe ser mayor que cero'), findsOneWidget);
    expect(repo.abonosGuardados, isEmpty);

    await tocar(t, find.text('Pagó todo'));
    await tocar(t, find.text('Guardar abono'));
    expect(repo.abonosGuardados, [30000]);
  });
}
