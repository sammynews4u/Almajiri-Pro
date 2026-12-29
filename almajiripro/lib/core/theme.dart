import 'package:material_ui/material_ui.dart';
import 'util.dart';

/// Light and dark themes. [highContrast] swaps in a stricter palette.
ThemeData buildTheme(Brightness br, {bool highContrast = false}) {
  final dark = br == Brightness.dark;
  var scheme = ColorScheme.fromSeed(seedColor: kGreen, brightness: br).copyWith(primary: kGreen, secondary: kYellow);
  if (highContrast) {
    scheme = scheme.copyWith(
      primary: dark ? const Color(0xFF2BE07F) : const Color(0xFF00632F),
      onSurface: dark ? Colors.white : Colors.black,
      surface: dark ? Colors.black : Colors.white,
      outline: dark ? Colors.white : Colors.black,
    );
  }
  final bg = highContrast ? scheme.surface : (dark ? const Color(0xFF0B130E) : const Color(0xFFF2F7F4));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(backgroundColor: bg, elevation: 0, scrolledUnderElevation: 0, foregroundColor: scheme.onSurface),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    ),
    materialTapTargetSize: MaterialTapTargetSize.padded,
  );
}
