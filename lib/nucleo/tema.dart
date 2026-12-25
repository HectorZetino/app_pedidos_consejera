import 'package:material_ui/material_ui.dart';

/// Colores con significado fijo en toda la app.
abstract final class Colores {
  static const marca = Color(0xFF8E2A5B);
  static const fondo = Color(0xFFFBF7F4);
  static const debe = Color(0xFF9B2C1F);
  static const aFavor = Color(0xFF1E6B45);
  static const porLlegar = Color(0xFF35557A);
  static const porEntregar = Color(0xFF8A5200);
  static const apagado = Color(0xFF6B6266);
}

ThemeData temaDeLaApp() {
  final colores = ColorScheme.fromSeed(
    seedColor: Colores.marca,
    primary: Colores.marca,
    surface: Colores.fondo,
  );
  final base = ThemeData(
    colorScheme: colores,
    scaffoldBackgroundColor: Colores.fondo,
  );
  const alto = Size(64, 54);
  final letraBoton = base.textTheme.labelLarge?.copyWith(
    fontSize: 17,
    fontWeight: FontWeight.w600,
  );
  final forma = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

  return base.copyWith(
    // Letra grande: toda la escala sube un poco
    textTheme: base.textTheme.copyWith(
      displaySmall: base.textTheme.displaySmall?.copyWith(
        fontWeight: FontWeight.w700,
      ),
      titleLarge: base.textTheme.titleLarge?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(fontSize: 18),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(fontSize: 16),
      bodySmall: base.textTheme.bodySmall?.copyWith(fontSize: 14),
      labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 16),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colores.fondo,
      scrolledUnderElevation: 1,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE7DDD8)),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: alto,
        textStyle: letraBoton,
        shape: forma,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: alto,
        textStyle: letraBoton,
        shape: forma,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        textStyle: letraBoton,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      errorMaxLines: 3,
      helperMaxLines: 3,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
      labelTextStyle: WidgetStatePropertyAll(
        base.textTheme.labelMedium?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: const Color(0xFF3A2F34),
        ),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colores.fondo,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        fontSize: 21,
        fontWeight: FontWeight.w600,
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Colors.white,
      textStyle: base.textTheme.bodyLarge?.copyWith(fontSize: 17),
      labelTextStyle: WidgetStatePropertyAll(
        base.textTheme.bodyLarge?.copyWith(fontSize: 17),
      ),
    ),
    datePickerTheme: const DatePickerThemeData(backgroundColor: Colors.white),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      contentTextStyle: base.textTheme.bodyMedium?.copyWith(
        fontSize: 16,
        color: Colors.white,
      ),
    ),
  );
}
