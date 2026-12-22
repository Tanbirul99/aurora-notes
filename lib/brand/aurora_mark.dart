import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../core/theme/aurora_palette.dart';

/// Which part of the brand mark to paint. Android adaptive icons are built
/// from separate [background], [foreground] and [monochrome] layers; [full]
/// is the finished icon (as a launcher would show it).
enum MarkLayer { full, background, foreground, monochrome }

/// The Aurora Notes mark: a night sky lit by green, blue and purple aurora,
/// with a glass tile holding a glowing sparkle.
///
/// Everything is drawn on a 108×108 grid (the adaptive-icon canvas). Its
/// central 72×72 is what launchers show; [MarkLayer.full] paints just that
/// part, filling the whole canvas.
class AuroraMarkPainter extends CustomPainter {
  const AuroraMarkPainter({this.layer = MarkLayer.full, this.sparkleTurn = 0, this.glow = 1});

  final MarkLayer layer;

  /// Extra rotation of the main sparkle, in turns (for animation).
  final double sparkleTurn;

  /// 0..1+, brightness of the sparkle's halo (for animation).
  final double glow;

  static const _night = Color(0xFF05130F);
  static const _nightLow = Color(0xFF070A1C);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (layer == MarkLayer.full) {
      // Show the launcher-visible 72×72 window of the 108 grid.
      final s = size.shortestSide / 72;
      canvas.translate((size.width - 72 * s) / 2 - 18 * s, (size.height - 72 * s) / 2 - 18 * s);
      canvas.scale(s);
    } else {
      final s = size.shortestSide / 108;
      canvas.translate((size.width - 108 * s) / 2, (size.height - 108 * s) / 2);
      canvas.scale(s);
    }

    switch (layer) {
      case MarkLayer.full:
        _sky(canvas);
        _tile(canvas);
        _sparkles(canvas, mono: false);
      case MarkLayer.background:
        _sky(canvas);
      case MarkLayer.foreground:
        _tile(canvas);
        _sparkles(canvas, mono: false);
      case MarkLayer.monochrome:
        _sparkles(canvas, mono: true);
    }
    canvas.restore();
  }

  // ------------------------------------------------------------ sky

  void _sky(Canvas canvas) {
    const r = Rect.fromLTWH(0, 0, 108, 108);
    canvas.drawRect(
      r,
      Paint()..shader = ui.Gradient.linear(const Offset(0, 0), const Offset(0, 108), [_night, _nightLow]),
    );

    // Soft glows of the three hues.
    void orb(Offset c, double radius, Color color, double alpha) {
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..blendMode = BlendMode.screen
          ..shader = ui.Gradient.radial(c, radius, [color.withValues(alpha: alpha), color.withValues(alpha: 0)]),
      );
    }

    orb(const Offset(26, 30), 50, AuroraHues.green, 0.85);
    orb(const Offset(88, 46), 46, AuroraHues.blue, 0.8);
    orb(const Offset(50, 100), 54, AuroraHues.purple, 0.85);

    // Aurora ribbons: wavy bands of light drifting across the sky.
    void ribbon(double y, double amp, double thickness, double alpha, double phase) {
      final path = Path();
      const steps = 24;
      for (var i = 0; i <= steps; i++) {
        final x = -10 + 128 * i / steps;
        final yy = y + math.sin(i / steps * math.pi * 2 + phase) * amp;
        i == 0 ? path.moveTo(x, yy) : path.lineTo(x, yy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness
          ..strokeCap = StrokeCap.round
          ..blendMode = BlendMode.screen
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, thickness * 0.45)
          ..shader = ui.Gradient.linear(
            const Offset(0, 0),
            const Offset(108, 0),
            [
              AuroraHues.green.withValues(alpha: alpha),
              AuroraHues.blue.withValues(alpha: alpha * 0.9),
              AuroraHues.purple.withValues(alpha: alpha),
            ],
            const [0.1, 0.55, 0.95],
          ),
      );
    }

    ribbon(24, 7, 10, 0.85, 0.3);
    ribbon(38, 5, 5, 0.55, 2.2);
    ribbon(84, 6, 8, 0.5, 4.1);

    // A few stars.
    final star = Paint()..color = Colors.white.withValues(alpha: 0.7);
    for (final (x, y, rad) in const [(16.0, 14.0, 0.7), (90.0, 18.0, 0.9), (78.0, 88.0, 0.6), (24.0, 78.0, 0.8), (62.0, 12.0, 0.5)]) {
      canvas.drawCircle(Offset(x, y), rad, star);
    }
  }

  // ------------------------------------------------------------ glass tile

  static final _tileRect = RRect.fromRectAndRadius(const Rect.fromLTWH(31, 31, 46, 46), const Radius.circular(14));

  void _tile(Canvas canvas) {
    final rect = _tileRect.outerRect;
    // Shadow under the glass.
    canvas.drawRRect(
      _tileRect.shift(const Offset(0, 2.5)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.32)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    // Body: frosted white, brighter at the top-left.
    canvas.drawRRect(
      _tileRect,
      Paint()
        ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, [
          Colors.white.withValues(alpha: 0.30),
          Colors.white.withValues(alpha: 0.10),
          AuroraHues.blue.withValues(alpha: 0.16),
        ], const [0, 0.6, 1]),
    );
    // Sheen across the upper part.
    canvas.save();
    canvas.clipRRect(_tileRect);
    canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.top, rect.width, rect.height * 0.45),
      Paint()
        ..shader = ui.Gradient.linear(rect.topCenter, Offset(rect.center.dx, rect.top + rect.height * 0.45), [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0),
        ]),
    );
    canvas.restore();
    // Rim: bright where light hits, fading round the edge.
    canvas.drawRRect(
      _tileRect.deflate(0.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, [
          Colors.white.withValues(alpha: 0.85),
          Colors.white.withValues(alpha: 0.12),
          Colors.white.withValues(alpha: 0.45),
        ], const [0, 0.55, 1]),
    );
  }

  // ------------------------------------------------------------ sparkles

  /// Four-pointed star with curved, pinched sides.
  static Path sparklePath(Offset c, double r, {double turn = 0}) {
    final path = Path();
    const pinch = 0.18;
    for (var i = 0; i < 4; i++) {
      final a = (i / 4 + turn) * 2 * math.pi - math.pi / 2;
      final b = ((i + 1) / 4 + turn) * 2 * math.pi - math.pi / 2;
      final mid = (a + b) / 2;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      final q = c + Offset(math.cos(b), math.sin(b)) * r;
      final ctrl = c + Offset(math.cos(mid), math.sin(mid)) * r * pinch;
      if (i == 0) path.moveTo(p.dx, p.dy);
      path.quadraticBezierTo(ctrl.dx, ctrl.dy, q.dx, q.dy);
    }
    return path..close();
  }

  void _sparkles(Canvas canvas, {required bool mono}) {
    const main = Offset(52.5, 55.5);
    final big = sparklePath(main, 15.5, turn: sparkleTurn);
    final small = sparklePath(const Offset(67.5, 40.5), 5.2);

    if (mono) {
      final p = Paint()..color = Colors.white;
      canvas.drawPath(big, p);
      canvas.drawPath(small, p);
      canvas.drawCircle(const Offset(40, 69), 1.8, p);
      return;
    }

    // Soft light pooling behind the sparkle.
    final g = glow.clamp(0.0, 1.5);
    canvas.drawCircle(
      main,
      24,
      Paint()
        ..shader = ui.Gradient.radial(main, 24, [
          Colors.white.withValues(alpha: 0.42 * g),
          AuroraHues.blue.withValues(alpha: 0.30 * g),
          AuroraHues.purple.withValues(alpha: 0),
        ], const [0, 0.45, 1]),
    );
    // Halo in the aurora hues.
    canvas.drawPath(
      sparklePath(main, 17 + 3 * glow, turn: sparkleTurn),
      Paint()
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3.5 + 2 * glow)
        ..shader = ui.Gradient.linear(const Offset(38, 40), const Offset(68, 70), [
          AuroraHues.green.withValues(alpha: 0.95 * glow.clamp(0, 1)),
          AuroraHues.blue.withValues(alpha: 0.9 * glow.clamp(0, 1)),
          AuroraHues.purple.withValues(alpha: 0.95 * glow.clamp(0, 1)),
        ], const [0, 0.5, 1]),
    );
    // Body: white core with a faint mint-to-lilac cast.
    final body = Paint()
      ..shader = ui.Gradient.linear(const Offset(40, 42), const Offset(66, 70), const [
        Color(0xFFFFFFFF),
        Color(0xFFE6FFF6),
        Color(0xFFEFE6FF),
      ], const [0, 0.5, 1]);
    canvas.drawPath(big, body);
    canvas.drawPath(
      small,
      Paint()
        ..color = Colors.white
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 1.2),
    );
    canvas.drawCircle(
      const Offset(40, 69),
      1.8,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..maskFilter = const MaskFilter.blur(BlurStyle.solid, 1),
    );
  }

  @override
  bool shouldRepaint(AuroraMarkPainter old) =>
      old.layer != layer || old.sparkleTurn != sparkleTurn || old.glow != glow;
}

/// The finished mark as a widget, clipped to a rounded square or circle.
class AuroraMark extends StatelessWidget {
  const AuroraMark({super.key, this.size = 38, this.circle = false, this.sparkleTurn = 0, this.glow = 1});

  final double size;
  final bool circle;
  final double sparkleTurn;
  final double glow;

  @override
  Widget build(BuildContext context) {
    final painted = CustomPaint(
      size: Size.square(size),
      painter: AuroraMarkPainter(sparkleTurn: sparkleTurn, glow: glow),
    );
    return circle
        ? ClipOval(child: painted)
        : ClipRRect(borderRadius: BorderRadius.circular(size * 0.32), child: painted);
  }
}
