import 'dart:async';
import 'dart:js_interop';

import 'package:sembast_web/sembast_web.dart';
import 'package:web/web.dart' as web;

import 'abrir.dart';

Future<DatosLocales> abrir(String nombre) async {
  final db = await databaseFactoryWeb.openDatabase(
    nombre,
    mode: DatabaseMode.create,
  );
  unawaited(_pedirQueNoSeBorre());
  return (db: db, recuperados: false);
}

/// Le pide al navegador no borrar los datos por su cuenta cuando le falte
/// espacio. Es una petición: el navegador decide.
Future<void> _pedirQueNoSeBorre() async {
  try {
    await web.window.navigator.storage.persist().toDart;
  } catch (_) {
    // Navegadores que no lo tienen: la app funciona igual
  }
}
