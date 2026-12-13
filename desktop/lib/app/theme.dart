import 'package:material_ui/material_ui.dart';

abstract final class RoomSenseTheme {
  static final light = _build(Brightness.light);
  static final dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xFF315DF5),
      brightness: brightness,
      primary: dark ? const Color(0xFF92B2FF) : const Color(0xFF2858E6),
      primaryContainer: dark
          ? const Color(0xFF233963)
          : const Color(0xFFE6EEFF),
      surface: dark ? const Color(0xFF151922) : const Color(0xFFFFFFFF),
      surfaceContainerLow: dark
          ? const Color(0xFF10141D)
          : const Color(0xFFF7F9FC),
      surfaceContainer: dark
          ? const Color(0xFF202633)
          : const Color(0xFFEEF1F7),
      onSurface: dark ? const Color(0xFFF3F5FC) : const Color(0xFF171E30),
      onSurfaceVariant: dark
          ? const Color(0xFFC1CBDE)
          : const Color(0xFF46536A),
      outline: dark ? const Color(0xFF9AAAC4) : const Color(0xFF66748C),
      outlineVariant: dark ? const Color(0xFF2D3545) : const Color(0xFFE3E8F0),
    );

    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      dividerColor: colors.outlineVariant,
      splashFactory: NoSplash.splashFactory,
      fontFamily: 'Inter',
      textTheme: TextTheme(
        headlineMedium: const TextStyle(
          fontSize: 30,
          fontWeight: FontWeight.w700,
          letterSpacing: -1,
          height: 1.25,
        ),
        titleLarge: const TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.75,
        ),
        titleSmall: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
        bodyLarge: TextStyle(
          fontSize: 15,
          color: colors.outline,
          height: 1.55,
          letterSpacing: -0.12,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          color: colors.onSurfaceVariant,
          height: 1.4,
          letterSpacing: -0.12,
          fontWeight: FontWeight.w500,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          color: colors.outline,
          letterSpacing: 0,
        ),
        labelMedium: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0,
        ),
        labelSmall: TextStyle(
          fontSize: 10.5,
          color: colors.outline,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.15,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          iconSize: 19,
          foregroundColor: colors.onSurfaceVariant,
          hoverColor: colors.surfaceContainer,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
      ),
      dividerTheme: DividerThemeData(
        thickness: 1,
        space: 1,
        color: colors.outlineVariant,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colors.surface,
        elevation: 3,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
