import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// The only three hues in Aurora Notes: green (vibe), blue (action) and
/// purple (mix / effect). Every neutral is a tinted version of these.
abstract final class AuroraHues {
  // Luminous variants, used on the dark theme.
  static const green = Color(0xFF2EE6A6);
  static const blue = Color(0xFF3D7BFF);
  static const purple = Color(0xFF9B5CFF);

  // Deeper variants, used on the light theme for contrast on bright glass.
  static const greenDeep = Color(0xFF0E9F6E);
  static const blueDeep = Color(0xFF2563EB);
  static const purpleDeep = Color(0xFF7C3AED);
}

/// Which of the three hues a surface is tinted with.
enum AuroraTint { none, green, blue, purple }

/// All colours a screen needs, resolved for the current brightness.
@immutable
class AuroraPalette extends ThemeExtension<AuroraPalette> {
  const AuroraPalette({
    required this.brightness,
    required this.green,
    required this.blue,
    required this.purple,
    required this.background,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.glassFillTop,
    required this.glassFillBottom,
    required this.glassBorderLight,
    required this.glassBorderDark,
    required this.glassSheen,
    required this.shadow,
    required this.onBlue,
    required this.auroraIntensity,
  });

  final Brightness brightness;
  final Color green;
  final Color blue;
  final Color purple;

  /// The deepest layer, painted under the aurora.
  final Color background;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  final Color glassFillTop;
  final Color glassFillBottom;
  final Color glassBorderLight;
  final Color glassBorderDark;
  final Color glassSheen;
  final Color shadow;

  /// Text and icons on a solid blue button.
  final Color onBlue;

  /// How strongly the aurora glows (0..1).
  final double auroraIntensity;

  bool get isDark => brightness == Brightness.dark;

  Color tint(AuroraTint t) => switch (t) {
    AuroraTint.none => textPrimary,
    AuroraTint.green => green,
    AuroraTint.blue => blue,
    AuroraTint.purple => purple,
  };

  /// Green to blue to purple, the signature aurora gradient.
  List<Color> get spectrum => [green, blue, purple];

  static const dark = AuroraPalette(
    brightness: Brightness.dark,
    green: AuroraHues.green,
    blue: AuroraHues.blue,
    purple: AuroraHues.purple,
    background: Color(0xFF03100C),
    textPrimary: Color(0xFFEAF7F1),
    textSecondary: Color(0xFFA3BFB5),
    textTertiary: Color(0xFF6C8A80),
    glassFillTop: Color(0x1CFFFFFF),
    glassFillBottom: Color(0x08FFFFFF),
    glassBorderLight: Color(0x5CFFFFFF),
    glassBorderDark: Color(0x0FFFFFFF),
    glassSheen: Color(0x17FFFFFF),
    shadow: Color(0x73000000),
    onBlue: Color(0xFFFFFFFF),
    auroraIntensity: 1.0,
  );

  static const light = AuroraPalette(
    brightness: Brightness.light,
    green: AuroraHues.greenDeep,
    blue: AuroraHues.blueDeep,
    purple: AuroraHues.purpleDeep,
    background: Color(0xFFEAF6F1),
    textPrimary: Color(0xFF0A1F18),
    textSecondary: Color(0xFF3D5B51), // 6.8:1 on the light base
    textTertiary: Color(0xFF5A7269), // 4.7:1 on the light base
    glassFillTop: Color(0xA6FFFFFF),
    glassFillBottom: Color(0x59FFFFFF),
    glassBorderLight: Color(0xF2FFFFFF),
    glassBorderDark: Color(0x40FFFFFF),
    glassSheen: Color(0x66FFFFFF),
    shadow: Color(0x2E0B3D2E),
    onBlue: Color(0xFFFFFFFF),
    auroraIntensity: 1.0,
  );

  static AuroraPalette of(BuildContext context) =>
      Theme.of(context).extension<AuroraPalette>()!;

  @override
  AuroraPalette copyWith({double? auroraIntensity}) => AuroraPalette(
    brightness: brightness,
    green: green,
    blue: blue,
    purple: purple,
    background: background,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    textTertiary: textTertiary,
    glassFillTop: glassFillTop,
    glassFillBottom: glassFillBottom,
    glassBorderLight: glassBorderLight,
    glassBorderDark: glassBorderDark,
    glassSheen: glassSheen,
    shadow: shadow,
    onBlue: onBlue,
    auroraIntensity: auroraIntensity ?? this.auroraIntensity,
  );

  @override
  AuroraPalette lerp(AuroraPalette? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AuroraPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      green: c(green, other.green),
      blue: c(blue, other.blue),
      purple: c(purple, other.purple),
      background: c(background, other.background),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textTertiary: c(textTertiary, other.textTertiary),
      glassFillTop: c(glassFillTop, other.glassFillTop),
      glassFillBottom: c(glassFillBottom, other.glassFillBottom),
      glassBorderLight: c(glassBorderLight, other.glassBorderLight),
      glassBorderDark: c(glassBorderDark, other.glassBorderDark),
      glassSheen: c(glassSheen, other.glassSheen),
      shadow: c(shadow, other.shadow),
      onBlue: c(onBlue, other.onBlue),
      auroraIntensity: lerpDouble(auroraIntensity, other.auroraIntensity, t)!,
    );
  }
}
