import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../brand/aurora_mark.dart';
import '../core/theme/aurora_palette.dart';

/// Plays once per cold start, right after Android's own splash (which shows
/// the same mark, centred, on the same colour): the sparkle turns and
/// flares, then the app is revealed through a widening ring of aurora.
class AuroraIntro extends StatefulWidget {
  const AuroraIntro({super.key, required this.child});

  final Widget child;

  @override
  State<AuroraIntro> createState() => _AuroraIntroState();
}

class _AuroraIntroState extends State<AuroraIntro> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1250));
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isAnimating || _done || _c.value > 0) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _done = true;
      return;
    }
    _c.forward().whenComplete(() {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final bg = dark ? const Color(0xFF03100C) : const Color(0xFFEAF6F1);
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        IgnorePointer(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              // 0 → .42: the sparkle turns and flares. .38 → 1: reveal.
              final spin = Curves.easeInOutCubic.transform((t / 0.42).clamp(0.0, 1.0));
              final reveal = Curves.easeInCubic.transform(((t - 0.38) / 0.62).clamp(0.0, 1.0));
              final markFade = 1 - Curves.easeIn.transform(((t - 0.40) / 0.25).clamp(0.0, 1.0));
              final scale = 1 + 0.06 * math.sin(spin * math.pi) - 0.25 * (1 - markFade);
              return CustomPaint(
                painter: _RevealPainter(color: bg, progress: reveal),
                child: Center(
                  child: Opacity(
                    opacity: markFade,
                    child: Transform.scale(
                      scale: scale,
                      child: AuroraMark(size: 160, circle: true, sparkleTurn: spin * 0.25, glow: 1 + 0.6 * math.sin(spin * math.pi)),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _RevealPainter extends CustomPainter {
  _RevealPainter({required this.color, required this.progress});

  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxR = math.sqrt(size.width * size.width + size.height * size.height) / 2 + 40;
    final r = maxR * progress;
    final cover = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    if (r > 0) cover.addOval(Rect.fromCircle(center: center, radius: r));
    canvas.drawPath(cover, Paint()..color = color);

    if (progress > 0 && progress < 1) {
      final fade = math.sin(progress * math.pi);
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 + 26 * (1 - progress)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 + 8 * progress)
        ..shader = SweepGradient(
          colors: [
            AuroraHues.green.withValues(alpha: fade),
            AuroraHues.blue.withValues(alpha: fade),
            AuroraHues.purple.withValues(alpha: fade),
            AuroraHues.green.withValues(alpha: fade),
          ],
          transform: GradientRotation(progress * math.pi),
        ).createShader(Rect.fromCircle(center: center, radius: r));
      canvas.drawCircle(center, r, ring);
    }
  }

  @override
  bool shouldRepaint(_RevealPainter old) => old.progress != progress || old.color != color;
}
