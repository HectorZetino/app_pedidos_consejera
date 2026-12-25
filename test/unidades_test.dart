import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pedidos_catalogo/datos/archivo.dart';
import 'package:pedidos_catalogo/datos/csv.dart';
import 'package:pedidos_catalogo/datos/modelos.dart';
import 'package:pedidos_catalogo/datos/whatsapp.dart';
import 'package:pedidos_catalogo/nucleo/config.dart';
import 'package:pedidos_catalogo/nucleo/errores.dart';
import 'package:pedidos_catalogo/nucleo/formatos.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Pedido pedido({
  int productos = 1,
  int porLlegar = 0,
  int porEntregar = 0,
  int pendiente = 0,
  DateTime? pagado,
}) => Pedido(
  id: 'p',
  clienteId: 'c',
  clienta: 'Ana',
  fecha: DateTime(2026),
  productos: productos,
  porLlegar: porLlegar,
  porEntregar: porEntregar,
  total: 100,
  pagado: 100 - pendiente,
  pendiente: pendiente,
  fechaPagado: pagado,
);

void main() {
  group('Montos y fechas', () {
    test('entiende como se escriben los montos', () {
      expect(leerMonto('1250'), 125000);
      expect(leerMonto('1,250'), 125000);
      expect(leerMonto('1,250.50'), 125050);
      expect(leerMonto('12.5'), 1250);
      expect(leerMonto('12,50'), 1250);
      expect(leerMonto('Q 35'), 3500);
      expect(leerMonto('0.01'), 1);
    });

    test('rechaza lo que no se entiende en vez de adivinar', () {
      for (final malo in [
        '',
        'abc',
        '1.2.3',
        '12.345',
        '1,25,3',
        '123456789',
      ]) {
        expect(leerMonto(malo), isNull, reason: malo);
      }
    });

    test('muestra quetzales y fechas como en Guatemala', () {
      expect(formatoQ(125050), 'Q1,250.50');
      expect(formatoQ(-2000), '-Q20.00');
      expect(formatoFecha(DateTime(2026, 12, 5)), '05/12/2026');
      expect(fechaParaBase(DateTime(2026, 12, 5)), '2026-12-05');
    });

    test('no pierde centavos al leer de la base', () {
      expect(centavosDesdeBase(0.29), 29);
      expect(centavosDesdeBase('1234.56'), 123456);
      expect(centavosDesdeBase(19.99), 1999);
      expect(centavosDesdeBase(null), 0);
    });

    test('busca sin tildes ni mayúsculas', () {
      expect(paraBuscar(' Óscar Muñoz '), 'oscar munoz');
    });
  });

  group('Filtros de pedidos', () {
    test('un pedido a medias sale en por llegar y por entregar', () {
      final p = pedido(
        productos: 2,
        porLlegar: 1,
        porEntregar: 1,
        pendiente: 50,
      );
      expect(FiltroPedidos.porLlegar.acepta(p), isTrue);
      expect(FiltroPedidos.porEntregar.acepta(p), isTrue);
      expect(FiltroPedidos.entregadoSinPagar.acepta(p), isFalse);
    });

    test('entregado sin pagar y pagado no se mezclan', () {
      final debe = pedido(pendiente: 50);
      final listo = pedido(pagado: DateTime(2026));
      expect(FiltroPedidos.entregadoSinPagar.acepta(debe), isTrue);
      expect(FiltroPedidos.pagado.acepta(debe), isFalse);
      expect(FiltroPedidos.entregadoSinPagar.acepta(listo), isFalse);
      expect(FiltroPedidos.pagado.acepta(listo), isTrue);
    });
  });

  group('WhatsApp', () {
    test('arma el número con código de país', () {
      expect(numeroWhatsApp('5555-0101'), '50255550101');
      expect(numeroWhatsApp('+502 5555 0101'), '50255550101');
      expect(numeroWhatsApp('00502 55550101'), '50255550101');
      expect(numeroWhatsApp('555'), isNull);
      expect(numeroWhatsApp(null), isNull);
    });

    test('el recordatorio dice el saldo y lo ya entregado', () {
      final t = recordatorio(
        nombre: 'Ana Pérez',
        saldo: 25000,
        debeEntregado: 15000,
      );
      expect(t, contains('Hola Ana,'));
      expect(t, contains('Q250.00'));
      expect(t, contains('Q150.00'));
      expect(
        recordatorio(nombre: 'Ana', saldo: 25000, debeEntregado: 0),
        isNot(contains('entregué')),
      );
      final enlace = enlaceWhatsApp('50255550101', t);
      expect(enlace.host, 'wa.me');
      expect(enlace.queryParameters['text'], t);
    });
  });

  test('CSV: comas, comillas, tildes y fórmulas', () {
    final texto = filasACsv([
      ['Pérez, Ana', 'dijo "sí"', '=1+1', '-15.00', 3],
    ]);
    expect(texto, '"Pérez, Ana","dijo ""sí""",\'=1+1,-15.00,3\r\n');
    final bytes = Archivo.csv('a.csv', texto).bytes;
    expect(bytes.take(3), [0xEF, 0xBB, 0xBF]);
    expect(utf8.decode(bytes.skip(3).toList()), texto);
  });

  group('Configuración', () {
    const url = 'https://ejemplo.supabase.co';
    String jwt(String rol) =>
        'x.${base64Url.encode(utf8.encode('{"role":"$rol"}')).replaceAll('=', '')}.x';

    test('acepta las claves públicas', () {
      expect(problemaDeConfiguracion(url, 'sb_publishable_abc'), isNull);
      expect(problemaDeConfiguracion(url, jwt('anon')), isNull);
    });

    test('rechaza la clave secreta y lo que falta', () {
      expect(
        problemaDeConfiguracion(url, 'sb_secret_abc'),
        contains('secreta'),
      );
      expect(
        problemaDeConfiguracion(url, jwt('service_role')),
        contains('secreta'),
      );
      expect(problemaDeConfiguracion('', ''), contains('config.json'));
      expect(
        problemaDeConfiguracion(
          'https://TU-PROYECTO.supabase.co',
          'sb_publishable_...',
        ),
        contains('ejemplo'),
      );
    });
  });

  test('los errores dicen qué pasó y qué hacer', () {
    expect(mensajeDeError(TimeoutException('x')), contains('conexión'));
    expect(
      mensajeDeError(const AuthApiException('x', code: 'invalid_credentials')),
      contains('contraseña'),
    );
    expect(
      mensajeDeError(const PostgrestException(message: 'x', code: 'PGRST205')),
      contains('migraciones'),
    );
  });
}
