import 'package:material_ui/material_ui.dart';

/// Colores de la app. Los de estado significan siempre lo mismo.
abstract final class Colores {
  static const tinta = Color(0xFF1E1E1B);
  static const marca = Color(0xFF47502A);
  static const acento = Color(0xFFFFE74A);

  /// Tarjetas
  static const arena = Color(0xFFE0DFD3);

  /// Recuadros que se tocan
  static const salvia = Color(0xFFE4E8D9);

  /// Campos, hojas y ventanas
  static const claro = Color(0xFFF7F7F3);
  static const linea = Color(0xFFC3C4B2);
  static const aviso = Color(0xFFEBDA9C);

  static const debe = Color(0xFF8F2D1C);
  static const aFavor = Color(0xFF2A6239);
  static const porLlegar = Color(0xFF34516A);
  static const porEntregar = Color(0xFF734C08);
  static const apagado = Color(0xFF55584A);
}

/// El fondo degradado que llevan todas las pantallas.
class Fondo extends StatelessWidget {
  const Fondo({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFF6F6F4),
          Color(0xFFECEEEA),
          Color(0xFFF1F0E9),
          Color(0xFFE8EDDD),
        ],
        stops: [0, 0.35, 0.65, 1],
      ),
    ),
    child: child,
  );
}

ThemeData temaDeLaApp() {
  final colores = ColorScheme.fromSeed(
    seedColor: Colores.marca,
    primary: Colores.marca,
    onPrimary: Colors.white,
    surface: Colores.claro,
    onSurface: Colores.tinta,
    onSurfaceVariant: Colores.apagado,
    outline: const Color(0xFF7D8070),
    outlineVariant: Colores.linea,
    error: Colores.debe,
  );
  final base = ThemeData(
    colorScheme: colores,
    fontFamily: 'Figtree',
    // El fondo lo pone Fondo, para que el degradado se vea entero
    scaffoldBackgroundColor: Colors.transparent,
  );
  final letra = base.textTheme;
  const alto = Size(64, 56);
  final letraBoton = letra.labelLarge?.copyWith(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  TextStyle? titulo(TextStyle? t, double tamano) => t?.copyWith(
    fontSize: tamano,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.4,
    color: Colores.tinta,
  );
  OutlineInputBorder borde(Color color, [double ancho = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: ancho),
      );
  const redondo = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(28)),
  );

  return base.copyWith(
    // Letra grande: toda la escala sube un poco
    textTheme: letra.copyWith(
      displaySmall: titulo(letra.displaySmall, 40),
      headlineMedium: titulo(letra.headlineMedium, 30),
      headlineSmall: titulo(letra.headlineSmall, 25),
      titleLarge: titulo(letra.titleLarge, 23),
      titleMedium: letra.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
      ),
      bodyLarge: letra.bodyLarge?.copyWith(fontSize: 18, letterSpacing: 0),
      bodyMedium: letra.bodyMedium?.copyWith(fontSize: 16, letterSpacing: 0),
      bodySmall: letra.bodySmall?.copyWith(fontSize: 14, letterSpacing: 0),
      labelLarge: letra.labelLarge?.copyWith(fontSize: 16, letterSpacing: 0),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 64,
      titleTextStyle: titulo(letra.headlineMedium, 28),
    ),
    cardTheme: const CardThemeData(
      color: Colores.arena,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    dividerTheme: const DividerThemeData(color: Colores.linea, thickness: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: alto,
        textStyle: letraBoton,
        shape: const StadiumBorder(),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: alto,
        textStyle: letraBoton,
        shape: const StadiumBorder(),
        backgroundColor: Colores.claro,
        side: const BorderSide(color: Colores.linea),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: letraBoton,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Colores.marca,
      foregroundColor: Colors.white,
      elevation: 2,
      shape: const StadiumBorder(),
      extendedTextStyle: letraBoton,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: Colores.salvia,
      selectedColor: Colores.marca,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: letra.labelLarge?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        letterSpacing: 0,
        color: Colores.tinta,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colores.claro,
      border: borde(Colores.linea),
      enabledBorder: borde(const Color(0xFF8B8E7C)),
      focusedBorder: borde(Colores.marca, 2),
      errorBorder: borde(Colores.debe),
      focusedErrorBorder: borde(Colores.debe, 2),
      errorMaxLines: 3,
      helperMaxLines: 3,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colores.claro,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colores.acento,
      iconTheme: const WidgetStatePropertyAll(
        IconThemeData(color: Colores.tinta),
      ),
      labelTextStyle: WidgetStatePropertyAll(
        letra.labelMedium?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
          color: Colores.tinta,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Colores.claro,
      indicatorColor: Colores.acento,
      selectedIconTheme: const IconThemeData(color: Colores.tinta),
      unselectedIconTheme: const IconThemeData(color: Colores.tinta),
      selectedLabelTextStyle: letraBoton?.copyWith(
        fontSize: 15,
        color: Colores.tinta,
      ),
      unselectedLabelTextStyle: letraBoton?.copyWith(
        fontSize: 15,
        color: Colores.apagado,
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Color(0xFFF1F2EB),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colores.claro,
      shape: redondo,
      titleTextStyle: titulo(letra.titleLarge, 23),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colores.claro,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
      ),
      textStyle: letra.bodyLarge?.copyWith(fontSize: 17),
      labelTextStyle: WidgetStatePropertyAll(
        letra.bodyLarge?.copyWith(fontSize: 17, color: Colores.tinta),
      ),
    ),
    datePickerTheme: const DatePickerThemeData(
      backgroundColor: Colores.claro,
      shape: redondo,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Colores.tinta,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(18)),
      ),
      contentTextStyle: letra.bodyMedium?.copyWith(
        fontSize: 16,
        letterSpacing: 0,
        color: Colors.white,
      ),
    ),
  );
}
