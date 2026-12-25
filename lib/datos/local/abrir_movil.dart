import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';

import 'abrir.dart';

Future<DatosLocales> abrir(String nombre) async {
  final carpeta = await getApplicationDocumentsDirectory();
  await carpeta.create(recursive: true);
  return abrirArchivo(p.join(carpeta.path, nombre));
}

Future<DatosLocales> abrirArchivo(String ruta) async {
  try {
    // El modo de fábrica de sembast borra un archivo dañado sin avisar;
    // este en cambio falla, y así se puede guardar una copia primero.
    final db = await databaseFactoryIo.openDatabase(
      ruta,
      mode: DatabaseMode.create,
    );
    return (db: db, recuperados: false);
  } catch (_) {
    final archivo = File(ruta);
    if (!archivo.existsSync()) rethrow;
    final cuando = DateTime.now().millisecondsSinceEpoch;
    await archivo.copy('$ruta.danado-$cuando');
    // Salta las líneas ilegibles y conserva las demás
    final db = await databaseFactoryIo.openDatabase(
      ruta,
      mode: DatabaseMode.neverFails,
    );
    return (db: db, recuperados: true);
  }
}
