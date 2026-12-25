/// Un error que ya trae escrito qué pasó y qué hacer.
class ErrorParaMostrar implements Exception {
  const ErrorParaMostrar(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}

class MarcaRepetida extends ErrorParaMostrar {
  const MarcaRepetida()
    : super(
        'Ya tienes una marca con ese nombre. Si no la ves, está desactivada: '
        'actívala en Ajustes > Marcas.',
      );
}
