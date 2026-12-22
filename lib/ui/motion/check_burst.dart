import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';

/// When [checked] turns true, sparks of green, blue and purple burst out of
/// [child] and a ring flashes around it. Nothing happens on un-checking or
/// on first build.
class CheckBurst extends StatefulWidget {
  const CheckBurst({super.key, required this.checked, required this.child, this.radius = 22});

  final bool checked;
  final Widget child;

  /// How far the sparks fly.
  final double radius;

  @override
  State<CheckBurst> createState() => _CheckBurstState();
}

class _CheckBurstState extends State<CheckBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));

  @override
  void didUpdateWidget(CheckBurst old) {
    super.didUpdateWidget(old);
    if (widget.checked && !old.checked && !MediaQuery.disableAnimationsOf(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) => _c.isAnimating
                  ? CustomPaint(painter: _BurstPainter(t: _c.value, radius: widget.radius, colors: p.spectrum))
                  : const SizedBox.shrink(),
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.t, required this.radius, required this.colors});

  final double t;
  final double radius;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final out = Curves.easeOutCubic.transform(t);
    final fade = 1 - Curves.easeIn.transform(t);

    // Flash ring.
    canvas.drawCircle(
      c,
      size.shortestSide / 2 + radius * 0.55 * out,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 * fade
        ..color = colors[0].withValues(alpha: 0.7 * fade),
    );

    // Sparks: eight streaks, alternating long and short.
    for (var i = 0; i < 8; i++) {
      final a = i / 8 * 2 * math.pi + math.pi / 8;
      final reach = radius * (i.isEven ? 1.0 : 0.7);
      final dir = Offset(math.cos(a), math.sin(a));
      final head = c + dir * (size.shortestSide / 2 + reach * out);
      final tail = c + dir * (size.shortestSide / 2 + reach * math.max(0, out - 0.35));
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..color = colors[i % colors.length].withValues(alpha: fade),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}
