import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import 'glass_noise.dart';

/// The base of every glass element: backdrop blur, a light-catching
/// gradient fill, a hue tint, fine grain, a gradient rim and a soft outer
/// shadow that is drawn only outside the shape (so it never muddies the
/// glass itself).
///
/// Inside a [BackdropGroup], all surfaces share one backdrop read, which
/// keeps scrolling smooth even with many cards on screen.
class GlassSurface extends StatelessWidget {
  const GlassSurface({
    super.key,
    required this.child,
    this.borderRadius = Radii.lgAll,
    this.blur = Blur.medium,
    this.tint = AuroraTint.none,
    this.tintStrength = 0.16,
    this.padding,
    this.elevated = true,
    this.rimWidth = 1.2,
    this.glowColor,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final double blur;
  final AuroraTint tint;

  /// 0..1, how strongly [tint] colours the glass.
  final double tintStrength;
  final EdgeInsetsGeometry? padding;
  final bool elevated;
  final double rimWidth;

  /// Optional coloured halo around the surface (selected / focused states).
  final Color? glowColor;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final tintColor = tint == AuroraTint.none ? null : p.tint(tint);

    Widget content = padding == null ? child : Padding(padding: padding!, child: child);

    content = CustomPaint(
      painter: _GlassFillPainter(
        palette: p,
        borderRadius: borderRadius,
        tintColor: tintColor,
        tintStrength: tintStrength,
      ),
      foregroundPainter: _GlassRimPainter(
        palette: p,
        borderRadius: borderRadius,
        tintColor: tintColor,
        width: rimWidth,
      ),
      child: content,
    );

    if (blur > 0) {
      final filter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur, tileMode: TileMode.mirror);
      content = BackdropGroup.of(context) != null
          ? BackdropFilter.grouped(filter: filter, child: content)
          : BackdropFilter(filter: filter, child: content);
    }

    content = ClipRRect(borderRadius: borderRadius, child: content);

    if (elevated || glowColor != null) {
      content = CustomPaint(
        painter: _OuterShadowPainter(
          borderRadius: borderRadius,
          shadow: elevated ? p.shadow : null,
          glow: glowColor,
        ),
        child: content,
      );
    }
    return content;
  }
}

class _GlassFillPainter extends CustomPainter {
  _GlassFillPainter({
    required this.palette,
    required this.borderRadius,
    required this.tintColor,
    required this.tintStrength,
  });

  final AuroraPalette palette;
  final BorderRadius borderRadius;
  final Color? tintColor;
  final double tintStrength;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect);

    // 1. Base frosted fill, brighter where light hits (top-left).
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.glassFillTop, palette.glassFillBottom],
        ).createShader(rect),
    );

    // 2. Hue tint, strongest at the top-left, fading across the surface.
    final tint = tintColor;
    if (tint != null && tintStrength > 0) {
      final a = tintStrength * (palette.isDark ? 1.0 : 0.75);
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              tint.withValues(alpha: a * 1.6),
              tint.withValues(alpha: a * 0.5),
            ],
          ).createShader(rect),
      );
    }

    // 3. Sheen: a soft light band across the top third.
    canvas.drawRRect(
      rrect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: const Alignment(0, -0.2),
          colors: [palette.glassSheen, palette.glassSheen.withValues(alpha: 0)],
        ).createShader(rect),
    );

    // 4. Grain.
    final noise = GlassNoise.image;
    if (noise != null) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..shader = ImageShader(
            noise,
            TileMode.repeated,
            TileMode.repeated,
            Matrix4.identity().storage,
          )
          ..color = Color.fromRGBO(0, 0, 0, palette.isDark ? 0.045 : 0.06)
          ..blendMode = BlendMode.overlay,
      );
    }
  }

  @override
  bool shouldRepaint(_GlassFillPainter old) =>
      old.palette != palette ||
      old.borderRadius != borderRadius ||
      old.tintColor != tintColor ||
      old.tintStrength != tintStrength;
}

class _GlassRimPainter extends CustomPainter {
  _GlassRimPainter({
    required this.palette,
    required this.borderRadius,
    required this.tintColor,
    required this.width,
  });

  final AuroraPalette palette;
  final BorderRadius borderRadius;
  final Color? tintColor;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = borderRadius.toRRect(rect).deflate(width / 2);
    final light = palette.glassBorderLight;
    final dark = palette.glassBorderDark;
    final tint = tintColor;
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            light,
            dark,
            tint != null ? tint.withValues(alpha: 0.55) : light.withValues(alpha: light.a * 0.5),
          ],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_GlassRimPainter old) =>
      old.palette != palette ||
      old.borderRadius != borderRadius ||
      old.tintColor != tintColor ||
      old.width != width;
}

class _OuterShadowPainter extends CustomPainter {
  _OuterShadowPainter({required this.borderRadius, this.shadow, this.glow});

  final BorderRadius borderRadius;
  final Color? shadow;
  final Color? glow;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = borderRadius.toRRect(Offset.zero & size);
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(80))
      ..addRRect(rrect);
    canvas.save();
    canvas.clipPath(outside);
    if (shadow != null) {
      canvas.drawRRect(
        rrect.shift(const Offset(0, 10)),
        Paint()
          ..color = shadow!
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
      );
    }
    if (glow != null) {
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = glow!
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OuterShadowPainter old) =>
      old.borderRadius != borderRadius || old.shadow != shadow || old.glow != glow;
}
