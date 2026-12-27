import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pedidos_catalogo/datos/local/abrir_movil.dart';
import 'package:pedidos_catalogo/datos/local/repositorio_local.dart';
import 'package:pedidos_catalogo/datos/local/respaldo.dart';
import 'package:pedidos_catalogo/datos/calendario.dart';
import 'package:pedidos_catalogo/datos/modelos.dart';
import 'package:pedidos_catalogo/nucleo/formatos.dart';
import 'package:pedidos_catalogo/nucleo/errores.dart';

/// Lo mismo que usa el teléfono: un archivo de verdad que se cierra y se abre.
void main() {
  late Directory carpeta;
  late String ruta;
  late DatosAbiertos datos;
  RepositorioLocal repo() => datos.repo;

  setUp(() async {
    carpeta = Directory.systemTemp.createTempSync('pedidos_prueba');
    ruta = '${carpeta.path}/datos.db';
    datos = await DatosAbiertos.abrir(ruta);
    await repo().crearMarca('azul', 'Azul');
    await repo().crearClienta('ana', 'Ana', '5555-0101', null);
  });

  tearDown(() async {
    await datos.cerrar();
    carpeta.deleteSync(recursive: true);
  });

  Future<void> reabrir() async {
    await datos.cerrar();
    datos = await DatosAbiertos.abrir(ruta);
  }

  DatosProducto producto(
    int quetzales, {
    int cantidad = 1,
    bool entregado = false,
  }) => DatosProducto(
    marcaId: 'azul',
    marca: 'Azul',
    producto: 'Producto de $quetzales',
    cantidad: cantidad,
    precio: quetzales * 100,
    fechaEntrega: entregado ? DateTime(2026, 1, 6) : null,
  );

  Future<void> pedir(String id, int dia, List<DatosProducto> productos) async {
    await repo().crearPedido(
      id: id,
      clienteId: 'ana',
      fecha: DateTime(2026, 1, dia),
      productos: productos,
    );
  }

  Future<void> abonar(String id, int dia, int quetzales) async {
    await repo().registrarAbono(
      id: id,
      clienteId: 'ana',
      fecha: DateTime(2026, 1, dia),
      monto: quetzales * 100,
    );
  }

  Future<Saldo> saldo() async =>
      (await repo().clientas()).firstWhere((c) => c.id == 'ana').saldo;
  Future<Pedido> pedido(String id) async => (await repo().pedido(id)).vigente!;

  group('Los seis casos de la sección 7 del plano', () {
    test('1. el abono cubre primero el pedido más antiguo', () async {
      // Se anotan al revés a propósito: manda la fecha, no el orden de captura
      await pedir('b', 5, [producto(100)]);
      await pedir('a', 1, [producto(200)]);
      await abonar('x', 10, 250);
      final a = await pedido('a');
      final b = await pedido('b');
      expect((a.pagado, a.fechaPagado), (20000, DateTime(2026, 1, 10)));
      expect((b.pagado, b.pendiente, b.fechaPagado), (5000, 5000, null));
      expect((await saldo()).saldo, 5000);
    });

    test('2 y 3. el saldo a favor paga solo el siguiente pedido', () async {
      await abonar('x', 1, 100);
      expect((await saldo()).saldo, -10000);
      await pedir('a', 8, [producto(80)]);
      final a = await pedido('a');
      expect((a.pendiente, a.fechaPagado), (0, DateTime(2026, 1, 8)));
      expect((await saldo()).saldo, -2000);
    });

    test(
      '4. un producto cancelado no suma, pero sigue en el historial',
      () async {
        await pedir('a', 1, [producto(100), producto(50)]);
        final segundo = (await repo().pedido('a')).productos.last;
        expect(segundo.producto, 'Producto de 50');
        await repo().cancelarProducto(segundo.id, true);
        expect((await pedido('a')).total, 10000);
        expect((await repo().pedido('a')).productos, hasLength(2));
      },
    );

    test('5. anular un abono sube la deuda', () async {
      await pedir('a', 1, [producto(300)]);
      await abonar('x', 2, 100);
      expect((await saldo()).saldo, 20000);
      await repo().anularAbono('x');
      expect((await saldo()).saldo, 30000);
      expect((await repo().abonos('ana')).single.anulado, isTrue);
    });

    test('6. lo que debe de lo ya entregado', () async {
      await pedir('a', 1, [producto(200, entregado: true), producto(100)]);
      await abonar('x', 7, 50);
      final s = await saldo();
      expect((s.saldo, s.debeEntregado), (25000, 15000));
    });
  });

  test('todo sigue ahí al cerrar la app y volver a abrirla', () async {
    await pedir('a', 1, [producto(200, cantidad: 2), producto(75)]);
    await abonar('x', 3, 60);
    await repo().crearClienta('eva', 'Eva', null, 'Vecina');
    await reabrir();
    expect(datos.recuperados, isFalse);
    expect((await saldo()).saldo, 41500);
    expect((await repo().clientas()).map((c) => c.nombre), ['Ana', 'Eva']);
    expect((await repo().pedido('a')).productos.map((p) => p.producto), [
      'Producto de 200',
      'Producto de 75',
    ]);
    final r = await repo().resumen();
    expect((r.totalDeben, r.clientasDeben, r.porLlegar), (41500, 1, 2));
  });

  test('guardar dos veces lo mismo no duplica', () async {
    await pedir('a', 1, [producto(100)]);
    final otraVez = await repo().crearPedido(
      id: 'a',
      clienteId: 'ana',
      fecha: DateTime(2026),
      productos: [producto(100)],
    );
    expect(otraVez, isTrue);
    expect((await repo().pedido('a')).productos, hasLength(1));
    expect((await saldo()).saldo, 10000);
  });

  test('no deja repetir marcas y avisa si algo no existe', () async {
    expect(repo().crearMarca('otra', ' AZUL '), throwsA(isA<MarcaRepetida>()));
    expect(repo().anularPedido('no-existe'), throwsA(isA<ErrorParaMostrar>()));
    expect(await repo().marcas(), hasLength(1));
  });

  test('si falla a medio guardar, no queda nada a medias', () async {
    await pedir('a', 1, [producto(100), producto(50)]);
    final primero = (await repo().pedido('a')).productos.first.id;
    await expectLater(
      repo().marcarLlegada([primero, 'no-existe'], DateTime(2026, 1, 2)),
      throwsA(isA<ErrorParaMostrar>()),
    );
    expect((await pedido('a')).porLlegar, 2);
  });

  test('sugiere el último precio de cada producto', () async {
    DatosProducto crema(int precio) => DatosProducto(
      marcaId: 'azul',
      marca: 'Azul',
      producto: precio == 4000 ? 'crema ' : 'Crema',
      cantidad: 1,
      precio: precio,
    );
    await pedir('nuevo', 9, [crema(4500)]);
    await pedir('viejo', 2, [crema(4000)]);
    final usados = await repo().productosUsados('azul');
    expect(usados.map((u) => (u.producto, u.precio)), [('Crema', 4500)]);
  });

  group('Fechas de llegada y entrega', () {
    final manana = hoy().add(const Duration(hours: 30));
    final futuro = DateTime(manana.year, manana.month, manana.day);

    test('una fecha futura es prevista y no cuenta como llegada', () async {
      await pedir('a', 1, [
        producto(200).conFechas(llegada: futuro, entrega: futuro),
        producto(75),
      ]);
      var p = await pedido('a');
      expect((p.porLlegar, p.porEntregar), (2, 0));
      expect((p.llegadaPrevista, p.entregaPrevista), (futuro, futuro));
      expect((await saldo()).debeEntregado, 0);

      final id = (await repo().pedido('a')).productos.first.id;
      await repo().marcarLlegada([id], hoy());
      p = await pedido('a');
      expect((p.porLlegar, p.porEntregar), (1, 1));
      expect((p.llegadaPrevista, p.entregaPrevista), (null, futuro));

      await repo().marcarEntrega([id], hoy());
      expect((await pedido('a')).entregaPrevista, isNull);
      expect((await saldo()).debeEntregado, 20000);
    });

    test('se cambia, se quita y no se pierde al editar el producto', () async {
      await pedir('a', 1, [producto(200)]);
      Future<ProductoPedido> leer() async =>
          (await repo().pedido('a')).productos.single;
      final id = (await leer()).id;
      await repo().marcarLlegada([id], DateTime(2026, 1, 5));
      await repo().marcarLlegada([id], DateTime(2026, 1, 7));
      await repo().marcarEntrega([id], futuro);
      await repo().editarProducto(id, producto(210));
      var x = await leer();
      expect((x.precio, x.fechaLlegada), (21000, DateTime(2026, 1, 7)));
      expect((x.fechaEntrega, x.entregaPrevista), (null, futuro));

      await repo().marcarLlegada([id], null);
      x = await leer();
      expect((x.fechaLlegada, x.llegadaPrevista), (null, null));
      expect(x.estado, EstadoProducto.porLlegar);
    });

    test('un respaldo de la versión anterior se puede restaurar', () async {
      await pedir('a', 1, [producto(200, entregado: true)]);
      final datos =
          jsonDecode(utf8.decode((await repo().crearRespaldo()).bytes)) as Map;
      for (final f in (datos['tablas'] as Map)['pedido_detalle'] as List) {
        (f as Map)
          ..remove('llegada_prevista')
          ..remove('entrega_prevista');
      }
      await repo().restaurar(leerRespaldo(jsonEncode(datos)));
      final x = (await repo().pedido('a')).productos.single;
      expect(x.estado, EstadoProducto.entregado);
      expect(x.llegadaPrevista, isNull);
    });
  });

  test('el calendario junta lo de cada día y omite lo anulado', () async {
    final futuro = DateTime(hoy().year + 1, 1, 15);
    await pedir('a', 5, [
      producto(200).conFechas(llegada: DateTime(2026, 1, 8), entrega: futuro),
      producto(75).conFechas(llegada: DateTime(2026, 1, 8)),
      producto(40).conFechas(llegada: futuro),
    ]);
    await pedir('b', 6, [producto(10)]);
    await repo().anularPedido('b');
    await abonar('x', 8, 60);
    await abonar('y', 9, 5);
    await repo().anularAbono('y');

    String linea(Movimiento m) => [
      fechaParaBase(m.fecha),
      m.tipo.name,
      if (m.previsto) 'previsto',
      m.clienta,
      m.productos.length,
      m.monto,
    ].join(' ');
    final f = fechaParaBase(futuro);
    expect((await repo().movimientos()).map(linea), [
      '2026-01-05 pedido Ana 3 31500',
      '2026-01-08 llegada Ana 2 null',
      '2026-01-08 abono Ana 0 6000',
      '$f llegada previsto Ana 1 null',
      '$f entrega previsto Ana 1 null',
    ]);

    // Lo cancelado se quita; lo entregado deja de estar previsto
    final productos = (await repo().pedido('a')).productos;
    await repo().cancelarProducto(productos.last.id, true);
    await repo().marcarEntrega([productos.first.id], DateTime(2026, 1, 9));
    expect((await repo().movimientos()).map(linea), [
      '2026-01-05 pedido Ana 2 27500',
      '2026-01-08 llegada Ana 2 null',
      '2026-01-08 abono Ana 0 6000',
      '2026-01-09 entrega Ana 1 null',
    ]);
  });

  group('Respaldo', () {
    Future<String> respaldar() async =>
        utf8.decode((await repo().crearRespaldo()).bytes);

    test('se restaura en otro equipo y todo cuadra igual', () async {
      await pedir('a', 1, [producto(200, entregado: true), producto(75)]);
      await pedir('b', 2, [producto(40)]);
      await repo().anularPedido('b');
      await abonar('x', 3, 60);
      final texto = await respaldar();

      final otro = await DatosAbiertos.abrir('${carpeta.path}/otro.db');
      await otro.repo.crearClienta('zoe', 'Zoe', null, null);
      final contenido = leerRespaldo(texto);
      expect('${contenido.conteo}', '1 clienta, 2 pedidos y 1 abono');
      await otro.repo.restaurar(contenido);
      final clientas = await otro.repo.clientas();
      expect(clientas.single.nombre, 'Ana');
      expect(clientas.single.saldo.saldo, 21500);
      expect(clientas.single.saldo.debeEntregado, 14000);
      expect((await otro.repo.pedidosAnulados('ana')).single.id, 'b');
      // Y se puede seguir trabajando sobre lo restaurado
      await otro.repo.agregarProducto('p9', 'a', producto(10));
      expect((await otro.repo.pedido('a')).productos.last.id, 'p9');
      await otro.cerrar();
    });

    test('un archivo que no sirve no cambia nada', () async {
      final bueno = await respaldar();
      for (final malo in [
        '',
        'hola',
        '[]',
        '{"app":"otra"}',
        bueno.substring(0, bueno.length - 20),
        bueno.replaceFirst('"version":1', '"version":2'),
        bueno.replaceFirst('"activo":true', '"activo":"sí"'),
        bueno.replaceFirst('"clientes"', '"otra_cosa"'),
      ]) {
        expect(
          () => leerRespaldo(malo),
          throwsA(isA<ErrorParaMostrar>()),
          reason: malo,
        );
      }
      expect((await repo().clientas()).single.nombre, 'Ana');
    });

    test('recuerda cuándo se hizo el último', () async {
      expect(await repo().ultimoRespaldo(), isNull);
      await repo().anotarRespaldo();
      await reabrir();
      expect(await repo().ultimoRespaldo(), isNotNull);
    });
  });

  test('si el archivo se daña, salva lo demás, guarda copia y avisa', () async {
    await pedir('a', 1, [producto(100)]);
    await datos.cerrar();
    // Como si se apagara el teléfono a media escritura
    File(ruta)
        .writeAsStringSync('{"key":"x","store":"abo', mode: FileMode.append);
    datos = await DatosAbiertos.abrir(ruta);
    expect(datos.recuperados, isTrue);
    expect((await saldo()).saldo, 10000);
    final copias = carpeta.listSync().where((f) => f.path.contains('.danado-'));
    expect(copias, hasLength(1));
    leerRespaldo(utf8.decode((await repo().crearRespaldo()).bytes));
    await reabrir();
    expect(datos.recuperados, isFalse);
  });
}

class DatosAbiertos {
  DatosAbiertos(this.repo, this.recuperados, this.cerrar);
  final RepositorioLocal repo;
  final bool recuperados;
  final Future<void> Function() cerrar;

  static Future<DatosAbiertos> abrir(String ruta) async {
    final d = await abrirArchivo(ruta);
    return DatosAbiertos(RepositorioLocal(d.db), d.recuperados, d.db.close);
  }
}
