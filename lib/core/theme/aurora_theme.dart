import 'package:material_ui/material_ui.dart';

import 'aurora_palette.dart';
import 'typography.dart';

/// Builds the Material theme from the Aurora palette. Blue is the primary
/// (every button), green the secondary, purple the tertiary. Purple also
/// stands in for "error" because the app uses no other hues.
abstract final class AuroraTheme {
  static ThemeData light() => _build(AuroraPalette.light);
  static ThemeData dark() => _build(AuroraPalette.dark);

  static ThemeData _build(AuroraPalette p) {
    final scheme = ColorScheme(
      brightness: p.brightness,
      primary: p.blue,
      onPrimary: p.onBlue,
      secondary: p.green,
      onSecondary: p.isDark ? const Color(0xFF02140D) : Colors.white,
      tertiary: p.purple,
      onTertiary: Colors.white,
      error: p.purple,
      onError: Colors.white,
      surface: p.background,
      onSurface: p.textPrimary,
      onSurfaceVariant: p.textSecondary,
      outline: p.textTertiary,
      outlineVariant: p.glassBorderDark,
      shadow: p.shadow,
      scrim: p.shadow,
    );

    final text = AuroraType.textTheme(
      primary: p.textPrimary,
      secondary: p.textSecondary,
    );

    return ThemeData(
      brightness: p.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: Colors.transparent,
      fontFamily: AuroraType.body,
      textTheme: text,
      primaryTextTheme: text,
      iconTheme: IconThemeData(color: p.textPrimary, size: 22),
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.green,
        selectionColor: p.purple.withValues(alpha: 0.32),
        selectionHandleColor: p.green,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
      ),
      extensions: [p],
    );
  }
}
