import 'package:sembast/sembast.dart';

import 'abrir_movil.dart'
    if (dart.library.js_interop) 'abrir_web.dart'
    as equipo;

/// [recuperados]: el archivo estaba dañado y se salvó lo que se pudo leer.
typedef DatosLocales = ({Database db, bool recuperados});

/// Abre (o crea) los datos guardados en este equipo.
Future<DatosLocales> abrirDatosLocales() => equipo.abrir('pedidos_catalogo.db');
