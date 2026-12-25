import 'package:web/web.dart' as web;

bool get esAppleMovil {
  final n = web.window.navigator;
  return RegExp('iPhone|iPad|iPod').hasMatch(n.userAgent) ||
      // El iPad se presenta como una Mac, pero con pantalla táctil
      (n.userAgent.contains('Macintosh') && n.maxTouchPoints > 1);
}

/// Abierta desde la pantalla de inicio, como una app.
bool get estaInstalada =>
    web.window.matchMedia('(display-mode: standalone)').matches;
