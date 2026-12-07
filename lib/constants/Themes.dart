import 'package:flutter/material.dart';

/// Bảng màu theo giao diện (sáng / tối). Truy cập qua `context.palette`.
@immutable
class AppPalette {
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;

  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
  });

  static const AppPalette dark = AppPalette(
    background: Color(0xFF0B1220),
    surface: Color(0xFF111C2E),
    surfaceAlt: Color(0xFF17243A),
    border: Color(0xFF263449),
    textPrimary: Color(0xFFF5F7FA),
    textSecondary: Color(0xFF8996A8),
  );

  static const AppPalette light = AppPalette(
    background: Color(0xFFF5F7FA),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEEF2F7),
    border: Color(0xFFDDE4EE),
    textPrimary: Color(0xFF0B1220),
    textSecondary: Color(0xFF5B6B80),
  );
}

/// Màu ngữ nghĩa dùng chung cho cả hai giao diện.
class AppColors {
  AppColors._();

  static const Color accent = Color(0xFF1677FF);
  static const Color success = Color(0xFF00B386);
  static const Color danger = Color(0xFFEA3943);
  static const Color warning = Color(0xFFE5A100);

  /// Xanh khi tăng (hoặc bằng 0), đỏ khi giảm.
  static Color change(double? value) =>
      (value ?? 0) >= 0 ? success : danger;
}

/// Khoảng cách và bo góc thống nhất.
class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double s = 8;
  static const double m = 12;
  static const double l = 16;
  static const double xl = 24;
}

class AppRadius {
  AppRadius._();

  static const double small = 8;
  static const double card = 12;
  static const double pill = 20;
}

/// Kiểu chữ. Chỉ dùng 3 độ đậm: 400 / 600 / 700.
class AppText {
  AppText._();

  static const List<FontFeature> _tabular = [FontFeature.tabularFigures()];

  static TextStyle price(BuildContext context, {double size = 28}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: context.palette.textPrimary,
        fontFeatures: _tabular,
        height: 1.15,
      );

  static TextStyle title(BuildContext context, {double size = 16}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: context.palette.textPrimary,
      );

  static TextStyle body(BuildContext context, {double size = 14}) => TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w400,
        color: context.palette.textPrimary,
        height: 1.4,
      );

  static TextStyle caption(BuildContext context, {double size = 12}) =>
      TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w400,
        color: context.palette.textSecondary,
      );

  /// Số liệu (giá, %, vốn hóa) dùng chữ số đều để cột thẳng hàng.
  static TextStyle number(BuildContext context,
          {double size = 14,
          FontWeight weight = FontWeight.w600,
          Color? color}) =>
      TextStyle(
        fontSize: size,
        fontWeight: weight,
        color: color ?? context.palette.textPrimary,
        fontFeatures: _tabular,
      );
}

extension AppThemeContext on BuildContext {
  AppPalette get palette => Theme.of(this).brightness == Brightness.dark
      ? AppPalette.dark
      : AppPalette.light;
}

ThemeData _buildTheme(Brightness brightness) {
  final bool isDark = brightness == Brightness.dark;
  final AppPalette p = isDark ? AppPalette.dark : AppPalette.light;
  final OutlineInputBorder inputBorder = OutlineInputBorder(
    borderRadius: BorderRadius.circular(AppRadius.card),
    borderSide: BorderSide(color: p.border),
  );

  final ColorScheme scheme = ColorScheme(
    brightness: brightness,
    primary: AppColors.accent,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    onSecondary: Colors.white,
    error: AppColors.danger,
    onError: Colors.white,
    surface: p.surface,
    onSurface: p.textPrimary,
    outline: p.border,
    surfaceContainerHighest: p.surfaceAlt,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    primaryColor: AppColors.accent,
    scaffoldBackgroundColor: p.background,
    canvasColor: p.background,
    cardColor: p.surface,
    dividerColor: p.border,
    splashFactory: InkRipple.splashFactory,
    appBarTheme: AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      backgroundColor: p.background,
      foregroundColor: p.textPrimary,
      surfaceTintColor: Colors.transparent,
      iconTheme: IconThemeData(color: p.textPrimary),
      titleTextStyle: TextStyle(
        color: p.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
    dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 64,
      indicatorColor: AppColors.accent.withValues(alpha: 0.14),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final bool selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 11,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? AppColors.accent : p.textSecondary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final bool selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? AppColors.accent : p.textSecondary,
        );
      }),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: TextStyle(color: p.textSecondary, fontSize: 14),
      border: inputBorder,
      enabledBorder: inputBorder,
      focusedBorder: inputBorder.copyWith(
        borderSide: const BorderSide(color: AppColors.accent, width: 1.4),
      ),
      errorBorder: inputBorder.copyWith(
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: inputBorder.copyWith(
        borderSide: const BorderSide(color: AppColors.danger, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.textPrimary,
        minimumSize: const Size(0, 48),
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected) ? Colors.white : p.textSecondary),
      trackColor: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.selected)
              ? AppColors.accent
              : p.surfaceAlt),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.surfaceAlt,
      contentTextStyle: TextStyle(color: p.textPrimary, fontSize: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
    ),
    progressIndicatorTheme:
        const ProgressIndicatorThemeData(color: AppColors.accent),
  );
}

final ThemeData lightTheme = _buildTheme(Brightness.light);
final ThemeData darkTheme = _buildTheme(Brightness.dark);
