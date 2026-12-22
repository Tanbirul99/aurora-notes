import 'package:material_ui/material_ui.dart';

/// Sora (display, headings) + Plus Jakarta Sans (body, labels).
/// Both are bundled variable fonts, so they work offline. Weight is set on
/// the variable `wght` axis as well as [FontWeight] so it renders the same
/// on every engine.
abstract final class AuroraType {
  static const display = 'Sora';
  static const body = 'PlusJakartaSans';

  static TextStyle style(
    String family,
    double size,
    FontWeight weight, {
    double? height,
    double letterSpacing = 0,
    Color? color,
  }) {
    return TextStyle(
      fontFamily: family,
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation.weight(weight.value.toDouble())],
      height: height,
      letterSpacing: letterSpacing,
      color: color,
    );
  }

  static TextTheme textTheme({
    required Color primary,
    required Color secondary,
  }) {
    return TextTheme(
      displayLarge: style(display, 48, FontWeight.w700, height: 1.05, letterSpacing: -1.2, color: primary),
      displayMedium: style(display, 38, FontWeight.w700, height: 1.08, letterSpacing: -0.9, color: primary),
      displaySmall: style(display, 32, FontWeight.w700, height: 1.1, letterSpacing: -0.6, color: primary),
      headlineLarge: style(display, 28, FontWeight.w700, height: 1.15, letterSpacing: -0.5, color: primary),
      headlineMedium: style(display, 24, FontWeight.w600, height: 1.2, letterSpacing: -0.3, color: primary),
      headlineSmall: style(display, 20, FontWeight.w600, height: 1.25, letterSpacing: -0.2, color: primary),
      titleLarge: style(display, 18, FontWeight.w600, height: 1.3, letterSpacing: -0.1, color: primary),
      titleMedium: style(display, 16, FontWeight.w600, height: 1.3, color: primary),
      titleSmall: style(display, 14, FontWeight.w600, height: 1.3, color: primary),
      bodyLarge: style(body, 16, FontWeight.w400, height: 1.5, color: primary),
      bodyMedium: style(body, 14, FontWeight.w400, height: 1.5, color: secondary),
      bodySmall: style(body, 12, FontWeight.w500, height: 1.4, color: secondary),
      labelLarge: style(body, 15, FontWeight.w700, height: 1.2, letterSpacing: 0.1, color: primary),
      labelMedium: style(body, 13, FontWeight.w600, height: 1.2, letterSpacing: 0.2, color: secondary),
      labelSmall: style(body, 11, FontWeight.w700, height: 1.2, letterSpacing: 0.8, color: secondary),
    );
  }
}
