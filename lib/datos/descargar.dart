import 'archivo.dart';
import 'descargar_movil.dart'
    if (dart.library.js_interop) 'descargar_web.dart'
    as equipo;

/// En la web descarga los archivos; en el teléfono abre "Compartir" para
/// guardarlos en Drive, mandárselos por WhatsApp, etc.
///
/// Devuelve `false` si ella cerró "Compartir" sin elegir nada.
Future<bool> entregarArchivos(List<Archivo> archivos) =>
    equipo.entregar(archivos);
