import 'navegador_movil.dart'
    if (dart.library.js_interop) 'navegador_web.dart'
    as equipo;

/// La página está abierta dentro de Safari en un iPhone o iPad, sin haberla
/// agregado a la pantalla de inicio. Ahí Safari puede borrar los datos si pasa
/// una semana sin usarse.
bool get safariPuedeBorrar => equipo.esAppleMovil && !equipo.estaInstalada;
