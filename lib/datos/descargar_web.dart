import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'archivo.dart';
import 'navegador_web.dart';

Future<bool> entregar(List<Archivo> archivos) async {
  // En iPhone y iPad descargar varios archivos falla; allí se comparte,
  // con la opción "Guardar en Archivos".
  if (esAppleMovil) {
    final datos = web.ShareData(
      files: [
        for (final a in archivos)
          web.File(
            [a.bytes.toJS].toJS,
            a.nombre,
            web.FilePropertyBag(type: a.tipo),
          ),
      ].toJS,
    );
    if (_puedeCompartir(datos)) {
      try {
        await web.window.navigator.share(datos).toDart;
        return true;
      } catch (e) {
        // Lo cerró sin elegir nada
        if ('$e'.contains('AbortError')) return false;
        // Cualquier otra cosa: se intenta la descarga normal
      }
    }
  }
  for (final a in archivos) {
    final contenido = web.Blob(
      [a.bytes.toJS].toJS,
      web.BlobPropertyBag(type: a.tipo),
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
  return true;
}

bool _puedeCompartir(web.ShareData datos) {
  try {
    return web.window.navigator.canShare(datos);
  } catch (_) {
    return false; // Safari viejo no lo tiene
  }
}
