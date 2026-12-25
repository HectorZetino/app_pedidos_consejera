import 'dart:convert';

/// Dónde se guardan los datos. Sin configurar nada, en el propio equipo.
/// Para usar Supabase se compila con `--dart-define-from-file=config.json`
/// (ver docs/SUPABASE.md).
abstract final class Config {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const clavePublica = String.fromEnvironment('SUPABASE_CLAVE_PUBLICA');

  static const usaSupabase = url != '' || clavePublica != '';
}

/// Devuelve qué está mal en la configuración, o `null` si está bien.
///
/// Rechaza la clave secreta: quien la tuviera podría leer y cambiar todo,
/// y la web es pública.
String? problemaDeConfiguracion(String url, String clave) {
  if (url.isEmpty || clave.isEmpty) {
    return 'Falta conectar la app con Supabase. Copia config.example.json como '
        'config.json, escribe ahí la URL y la clave pública, y arranca la app '
        'con --dart-define-from-file=config.json.';
  }
  if (url.contains('TU-PROYECTO') || clave.endsWith('...')) {
    return 'config.json todavía tiene los datos de ejemplo. Cámbialos por la '
        'URL y la clave pública de tu proyecto de Supabase.';
  }
  final direccion = Uri.tryParse(url);
  if (direccion == null || !direccion.hasScheme || direccion.host.isEmpty) {
    return 'La URL de Supabase no está bien escrita. Debe verse así: '
        'https://tu-proyecto.supabase.co';
  }
  if (_esClaveSecreta(clave)) {
    return 'Esa es la clave secreta (service_role) y nunca debe ir en la app. '
        'Usa la clave pública: publishable o anon.';
  }
  return null;
}

bool _esClaveSecreta(String clave) {
  if (clave.startsWith('sb_secret_')) return true;
  final partes = clave.split('.');
  if (partes.length != 3) return false;
  try {
    final datos = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(partes[1]))),
    );
    return datos is Map && datos['role'] == 'service_role';
  } on FormatException {
    return false;
  }
}
