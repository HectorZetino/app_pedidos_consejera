import 'csv.dart';
import 'descargar_movil.dart'
    if (dart.library.js_interop) 'descargar_web.dart'
    as equipo;

/// En la web descarga los archivos; en el teléfono abre "Compartir" para
/// guardarlos en Drive, mandarlos por correo, etc.
Future<void> entregarArchivos(List<ArchivoCsv> archivos) =>
    equipo.entregar(archivos);
