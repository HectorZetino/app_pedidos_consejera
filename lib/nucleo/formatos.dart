import 'package:intl/intl.dart';

// `intl` no trae es_GT y su respaldo sería España (1.250,00).
// México usa los mismos separadores que Guatemala: 1,250.00
final _montos = NumberFormat('#,##0.00', 'es_MX');

/// El dinero se maneja en centavos enteros para no arrastrar decimales.
String formatoQ(int centavos) {
  final signo = centavos < 0 ? '-' : '';
  return '${signo}Q${_montos.format(centavos.abs() / 100)}';
}

/// Para escribir un monto en un campo de texto: 1250.50
String montoEditable(int centavos) => (centavos / 100).toStringAsFixed(2);

/// Lo que devuelve la base (número o texto) a centavos.
int centavosDesdeBase(Object? valor) {
  if (valor == null) return 0;
  final numero = valor is num ? valor : num.parse(valor.toString());
  return (numero * 100).round();
}

/// Lee lo que ella escribe: 1250, 1,250, 1,250.50, 12.5 o 12,50.
/// Devuelve `null` si no se entiende o si pasa de Q99,999,999.99.
int? leerMonto(String texto) {
  var t = texto.trim().replaceFirst(RegExp(r'^[Qq]\s*'), '');
  if (RegExp(r'^\d{1,3}(,\d{3})+(\.\d{1,2})?$').hasMatch(t)) {
    t = t.replaceAll(',', '');
  } else if (RegExp(r'^\d+,\d{1,2}$').hasMatch(t)) {
    t = t.replaceAll(',', '.');
  }
  final m = RegExp(r'^(\d{1,8})(?:\.(\d{0,2}))?$').firstMatch(t);
  if (m == null) return null;
  final centavos = (m.group(2) ?? '').padRight(2, '0');
  return int.parse(m.group(1)!) * 100 + int.parse(centavos);
}

String _dos(int n) => n.toString().padLeft(2, '0');

/// dd/mm/aaaa
String formatoFecha(DateTime f) => '${_dos(f.day)}/${_dos(f.month)}/${f.year}';

/// aaaa-mm-dd, como la guarda la base
String fechaParaBase(DateTime f) => '${f.year}-${_dos(f.month)}-${_dos(f.day)}';

DateTime? fechaDesdeBase(Object? valor) =>
    valor == null ? null : DateTime.parse(valor.toString());

/// El día de hoy, sin hora
DateTime hoy() {
  final ahora = DateTime.now();
  return DateTime(ahora.year, ahora.month, ahora.day);
}

/// Para buscar sin importar mayúsculas ni tildes
String paraBuscar(String texto) {
  const de = 'áéíóúüñ';
  const a = 'aeiouun';
  var t = texto.trim().toLowerCase();
  for (var i = 0; i < de.length; i++) {
    t = t.replaceAll(de[i], a[i]);
  }
  return t;
}

/// "1 producto", "3 productos"
String cuenta(int n, String uno, String varios) =>
    '$n ${n == 1 ? uno : varios}';
