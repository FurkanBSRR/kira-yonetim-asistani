import 'package:material_ui/material_ui.dart';

/// Uygulamanın ana renk paleti (lacivert / turkuaz).
class AppColors {
  AppColors._();

  static const Color navy = Color(0xFF0B2545);
  static const Color navyLight = Color(0xFF13315C);
  static const Color turquoise = Color(0xFF00A6A6);
  static const Color turquoiseLight = Color(0xFF4FD1C5);

  static const Color success = Color(0xFF2E7D32);
  static const Color warning = Color(0xFFF9A825);
  static const Color error = Color(0xFFC62828);

  static const Color lightBackground = Color(0xFFF5F7FA);
  static const Color darkBackground = Color(0xFF0A1628);

  /// Durum renklerinin (yeşil, kırmızı, sarı, gri…) temaya uygun, okunabilir
  /// tonu. Koyu temada koyu lacivert zeminde soluk kalan renkler beyaza
  /// doğru açılır; açık temada beyaz zeminde soluk kalan açık renkler
  /// (ör. sarı) koyulaştırılır.
  static Color adaptive(BuildContext context, Color color) {
    if (Theme.of(context).brightness == Brightness.dark) {
      return Color.lerp(color, Colors.white, 0.45)!;
    }
    return color.computeLuminance() > 0.35
        ? Color.lerp(color, Colors.black, 0.35)!
        : color;
  }

  /// Sözleşme durumlarına göre renk (draft, pending, active, expired).
  static Color contractStatusColor(String status) {
    switch (status) {
      case 'draft':
        return Colors.blueGrey;
      case 'pending':
        return warning;
      case 'active':
        return success;
      case 'expired':
        return error;
      default:
        return Colors.grey;
    }
  }
}

/// Material 3 açık ve koyu tema tanımları.
class AppTheme {
  AppTheme._();

  static final ColorScheme _lightScheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.navy,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.navy,
        onPrimary: Colors.white,
        secondary: AppColors.turquoise,
        onSecondary: Colors.white,
        error: AppColors.error,
        surface: Colors.white,
      );

  static final ColorScheme _darkScheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.navy,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.turquoiseLight,
        onPrimary: AppColors.navy,
        secondary: AppColors.turquoise,
        onSecondary: Colors.white,
        surface: AppColors.navyLight,
      );

  static ThemeData get lightTheme =>
      _buildTheme(_lightScheme, AppColors.lightBackground);

  static ThemeData get darkTheme =>
      _buildTheme(_darkScheme, AppColors.darkBackground);

  static ThemeData _buildTheme(ColorScheme scheme, Color background) {
    final bool isDark = scheme.brightness == Brightness.dark;
    final OutlineInputBorder baseBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 1,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.darkBackground : Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: baseBorder,
        enabledBorder: baseBorder,
        focusedBorder: baseBorder.copyWith(
          borderSide: BorderSide(color: scheme.secondary, width: 2),
        ),
        errorBorder: baseBorder.copyWith(
          borderSide: BorderSide(color: scheme.error),
        ),
        focusedErrorBorder: baseBorder.copyWith(
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.primary,
          minimumSize: const Size.fromHeight(52),
          side: BorderSide(color: scheme.primary),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.secondary,
        foregroundColor: scheme.onSecondary,
      ),
      chipTheme: ChipThemeData(
        selectedColor: scheme.secondary.withValues(alpha: 0.2),
        checkmarkColor: scheme.secondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
