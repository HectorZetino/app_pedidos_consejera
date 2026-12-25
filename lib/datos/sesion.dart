import 'package:supabase_flutter/supabase_flutter.dart';

/// Quién está usando la app. Separado para poder probar sin Supabase.
abstract interface class Sesion {
  String? get usuarioId;
  String? get correo;

  /// `false` cuando los datos viven en este equipo y no hay que entrar.
  bool get conCuenta;

  /// Avisa el id del usuario cada vez que alguien entra o sale.
  Stream<String?> get cambios;

  Future<void> entrar(String correo, String contrasena);
  Future<void> salir();
}

class SesionSupabase implements Sesion {
  SesionSupabase(this._auth);
  final GoTrueClient _auth;

  @override
  bool get conCuenta => true;

  @override
  String? get usuarioId => _auth.currentUser?.id;

  @override
  String? get correo => _auth.currentUser?.email;

  @override
  Stream<String?> get cambios => _auth.onAuthStateChange
      .map((e) => e.session?.user.id)
      // Sin señal, la renovación de la sesión avisa un error; no saca a nadie.
      .handleError((Object _) {})
      .distinct();

  @override
  Future<void> entrar(String correo, String contrasena) async {
    await _auth
        .signInWithPassword(email: correo, password: contrasena)
        .timeout(const Duration(seconds: 20));
  }

  @override
  Future<void> salir() => _auth.signOut();
}

/// Sin cuentas: quien tiene el equipo, tiene los datos.
class SesionLocal implements Sesion {
  const SesionLocal();

  @override
  String get usuarioId => 'este-equipo';

  @override
  String? get correo => null;

  @override
  bool get conCuenta => false;

  @override
  Stream<String?> get cambios => const Stream.empty();

  @override
  Future<void> entrar(String correo, String contrasena) async {}

  @override
  Future<void> salir() async {}
}
