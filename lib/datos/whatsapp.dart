import '../nucleo/formatos.dart';

/// Número para wa.me: solo dígitos y con código de país.
/// Un número de 8 dígitos se toma como de Guatemala (502).
String? numeroWhatsApp(String? telefono) {
  var n = (telefono ?? '').replaceAll(RegExp(r'\D'), '');
  if (n.startsWith('00')) n = n.substring(2);
  if (n.length == 8) return '502$n';
  return n.length >= 10 && n.length <= 15 ? n : null;
}

String recordatorio({
  required String nombre,
  required int saldo,
  required int debeEntregado,
}) {
  final entregado = debeEntregado > 0 && debeEntregado < saldo
      ? ' De eso, ${formatoQ(debeEntregado)} es de productos que ya te entregué.'
      : '';
  return 'Hola ${nombre.trim().split(' ').first}, ¿cómo estás? Te escribo para '
      'recordarte que tienes un saldo pendiente de ${formatoQ(saldo)} de tus '
      'pedidos de catálogo.$entregado '
      'Cuando puedas, me avisas para ponernos de acuerdo. ¡Muchas gracias!';
}

Uri enlaceWhatsApp(String numero, String texto) =>
    Uri.parse('https://wa.me/$numero?text=${Uri.encodeComponent(texto)}');
