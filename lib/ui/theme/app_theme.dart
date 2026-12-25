import 'package:material_ui/material_ui.dart';

class ScoreboardColors {
  const ScoreboardColors({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.amber,
    required this.emerald,
    required this.rose,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color amber;
  final Color emerald;
  final Color rose;

  static const ScoreboardColors dark = ScoreboardColors(
    background: Color(0xFF070B14),
    surface: Color(0xFF101828),
    surfaceElevated: Color(0xFF172238),
    border: Color(0xFF24324D),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    amber: Color(0xFFF59E0B),
    emerald: Color(0xFF10B981),
    rose: Color(0xFFF43F5E),
  );

  static const ScoreboardColors light = ScoreboardColors(
    background: Color(0xFFF1F5F9),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFE2E8F0),
    border: Color(0xFFCBD5E1),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    amber: Color(0xFFD97706),
    emerald: Color(0xFF059669),
    rose: Color(0xFFE11D48),
  );

  static ScoreboardColors of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }
}

class AppTheme {
  const AppTheme._();

  static ThemeData dark() {
    const colors = ScoreboardColors.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: colors.background,
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF0EA5E9),
        secondary: Color(0xFFF59E0B),
        surface: Color(0xFF101828),
        error: Color(0xFFF43F5E),
        onPrimary: Colors.white,
        onSecondary: Color(0xFF0B1220),
        onSurface: Color(0xFFF8FAFC),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF24324D)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFF24324D)),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF0F172A),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dividerColor: colors.border,
      textTheme: const TextTheme(
        bodyMedium: TextStyle(color: Color(0xFFF8FAFC)),
        bodySmall: TextStyle(color: Color(0xFF94A3B8)),
      ),
    );
  }

  static ThemeData light() {
    const colors = ScoreboardColors.light;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: colors.background,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF0284C7),
        secondary: Color(0xFFD97706),
        surface: Color(0xFFFFFFFF),
        error: Color(0xFFE11D48),
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: Color(0xFF0F172A),
      ),
      cardTheme: CardThemeData(
        color: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFFFFFFFF),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      dividerColor: colors.border,
    );
  }
}
