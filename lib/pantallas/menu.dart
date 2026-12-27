import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Menú: abajo en el teléfono, al lado en pantallas anchas.
class Menu extends StatelessWidget {
  const Menu({super.key, required this.contenido});
  final StatefulNavigationShell contenido;

  static const _opciones = [
    (Icons.home_outlined, Icons.home, 'Inicio'),
    (Icons.shopping_bag_outlined, Icons.shopping_bag, 'Pedidos'),
    (Icons.calendar_month_outlined, Icons.calendar_month, 'Calendario'),
    (Icons.people_outline, Icons.people, 'Clientas'),
    (Icons.payments_outlined, Icons.payments, 'Me deben'),
  ];

  /// Hasta dónde puede crecer la letra sin que "Calendario" se parta en dos.
  static double _letraMaxima(BuildContext context) {
    final cabe = MediaQuery.sizeOf(context).width / _opciones.length - 4;
    return (cabe / 74).clamp(0.8, 1.3);
  }

  void _ir(int i) =>
      contenido.goBranch(i, initialLocation: i == contenido.currentIndex);

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width >= 800) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: contenido.currentIndex,
              onDestinationSelected: _ir,
              labelType: NavigationRailLabelType.all,
              minWidth: 104,
              destinations: [
                for (final (icono, elegido, texto) in _opciones)
                  NavigationRailDestination(
                    icon: Icon(icono),
                    selectedIcon: Icon(elegido),
                    label: Text(texto),
                    padding: const EdgeInsets.symmetric(vertical: 6),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: contenido),
          ],
        ),
      );
    }
    return Scaffold(
      body: contenido,
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: _letraMaxima(context),
        child: NavigationBar(
          selectedIndex: contenido.currentIndex,
          onDestinationSelected: _ir,
          destinations: [
            for (final (icono, elegido, texto) in _opciones)
              NavigationDestination(
                icon: Icon(icono),
                selectedIcon: Icon(elegido),
                label: texto,
              ),
          ],
        ),
      ),
    );
  }
}
