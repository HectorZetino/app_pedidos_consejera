import 'dart:convert';
import 'dart:typed_data';

/// Un archivo listo para descargar o compartir.
class Archivo {
  const Archivo({
    required this.nombre,
    required this.tipo,
    required this.bytes,
  });

  /// Con la marca BOM para que Excel muestre bien tildes y eñes.
  factory Archivo.csv(String nombre, String texto) => Archivo(
    nombre: nombre,
    tipo: 'text/csv',
    bytes: Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(texto)]),
  );

  final String nombre;
  final String tipo;
  final Uint8List bytes;
}
