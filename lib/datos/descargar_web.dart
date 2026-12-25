import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'csv.dart';

Future<void> entregar(List<ArchivoCsv> archivos) async {
  for (final a in archivos) {
    final contenido = web.Blob(
      [a.bytes.toJS].toJS,
      web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
    );
    final direccion = web.URL.createObjectURL(contenido);
    final enlace = web.HTMLAnchorElement()
      ..href = direccion
      ..download = a.nombre;
    web.document.body!.append(enlace);
    enlace.click();
    enlace.remove();
    // Un respiro entre descargas; si no, el navegador puede saltarse alguna
    await Future<void>.delayed(const Duration(milliseconds: 400));
    web.URL.revokeObjectURL(direccion);
  }
}
