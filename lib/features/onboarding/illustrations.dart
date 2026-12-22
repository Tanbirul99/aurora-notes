import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../brand/aurora_mark.dart';
import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../ui/glass/glass.dart';

/// Shared scaffold for the welcome illustrations: a looping clock [t]
/// (0..1), the page's distance from centre [d] (-1..1, for parallax) and
/// a square stage that fits the space.
class _Stage extends StatefulWidget {
  const _Stage({required this.offset, required this.page, required this.builder, this.period = 6});

  final ValueListenable<double> offset;
  final int page;
  final double period;
  final Widget Function(BuildContext context, double t, double d, double size) builder;

  @override
  State<_Stage> createState() => _StageState();
}

class _StageState extends State<_Stage> with SingleTickerProviderStateMixin {
  static const _canvas = 320.0;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (widget.period * 1000).round()),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 0.2;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final size = math.min(c.maxWidth * 0.86, c.maxHeight * 0.92).clamp(0.0, 340.0).toDouble();
        // Drawn on a fixed canvas and scaled to fit, so the art keeps its
        // proportions on small screens and with large text. It is decoration,
        // so screen readers skip it (the page text says the same).
        return ExcludeSemantics(
          child: MediaQuery.withNoTextScaling(
            child: SizedBox.square(
              dimension: size,
              child: FittedBox(
                child: SizedBox.square(
                  dimension: _canvas,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_c, widget.offset]),
                    builder: (context, _) {
                      final d = (widget.offset.value - widget.page).clamp(-1.0, 1.0);
                      return widget.builder(context, _c.value, d, _canvas);
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A coloured light pooled behind an illustration.
Widget _glow(Color color, double size, {double alpha = 0.45}) => IgnorePointer(
  child: Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)]),
    ),
  ),
);

/// Rounded placeholder line, like text on a tiny card.
Widget _line(BuildContext context, double width, {double height = 7, Color? color}) {
  final p = AuroraPalette.of(context);
  return Container(
    width: width,
    height: height,
    margin: const EdgeInsets.only(bottom: 7),
    decoration: BoxDecoration(
      borderRadius: Radii.pillAll,
      color: color ?? p.textPrimary.withValues(alpha: p.isDark ? 0.28 : 0.2),
    ),
  );
}

Widget _dot(BuildContext context, {required bool done}) {
  final p = AuroraPalette.of(context);
  return Container(
    width: 14,
    height: 14,
    margin: const EdgeInsets.only(right: 8),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: done ? LinearGradient(colors: [p.green, Color.lerp(p.green, p.blue, 0.45)!]) : null,
      border: done ? null : Border.all(color: p.textTertiary, width: 1.4),
      boxShadow: done ? [BoxShadow(color: p.green.withValues(alpha: 0.6), blurRadius: 8)] : null,
    ),
    child: done ? const Icon(Icons.check_rounded, size: 10, color: Colors.white) : null,
  );
}

/// Positions [child] at stage-relative centre ([x], [y] in -1..1).
Widget _at(double size, double x, double y, Widget child, {double angle = 0}) => Positioned.fill(
  child: Align(
    alignment: Alignment(x, y),
    child: Transform.rotate(angle: angle, child: child),
  ),
);

// ------------------------------------------------------------ 1. capture

class CaptureArt extends StatelessWidget {
  const CaptureArt({super.key, required this.offset, required this.page});
  final ValueListenable<double> offset;
  final int page;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    return _Stage(
      offset: offset,
      page: page,
      builder: (context, t, d, s) {
        final w = 2 * math.pi * t;
        double float(double phase, double amount) => math.sin(w + phase) * amount;
        final u = s / 300; // design units
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: Center(child: _glow(p.green, s * 0.9, alpha: 0.35))),
            // Back card: a purple text note.
            _at(
              s,
              -0.55 + d * 0.5,
              -0.45 + float(0, 0.03),
              GlassSurface(
                borderRadius: Radii.lgAll,
                tint: AuroraTint.purple,
                tintStrength: 0.3,
                padding: EdgeInsets.all(16 * u),
                child: SizedBox(
                  width: 120 * u,
                  height: 132 * u,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(context, 70 * u, height: 10, color: p.purple.withValues(alpha: 0.8)),
                      SizedBox(height: 6 * u),
                      _line(context, 110 * u),
                      _line(context, 96 * u),
                      _line(context, 104 * u),
                      _line(context, 60 * u),
                    ],
                  ),
                ),
              ),
              angle: -0.18 + float(1, 0.02),
            ),
            // Middle card: a blue checklist.
            _at(
              s,
              0.6 + d * 0.9,
              -0.2 + float(2, 0.035),
              GlassSurface(
                borderRadius: Radii.lgAll,
                tint: AuroraTint.blue,
                tintStrength: 0.3,
                padding: EdgeInsets.all(16 * u),
                child: SizedBox(
                  width: 126 * u,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _line(context, 64 * u, height: 10, color: p.blue.withValues(alpha: 0.85)),
                      SizedBox(height: 8 * u),
                      for (final (done, len) in [(true, 70.0), (t > 0.5, 84.0), (false, 56.0)])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(children: [_dot(context, done: done), _line(context, len * u)]),
                        ),
                    ],
                  ),
                ),
              ),
              angle: 0.12 + float(3, 0.02),
            ),
            // Front card: green, with a glowing sparkle.
            _at(
              s,
              -0.1 + d * 1.4,
              0.62 + float(4, 0.03),
              GlassSurface(
                borderRadius: Radii.lgAll,
                tint: AuroraTint.green,
                tintStrength: 0.32,
                padding: EdgeInsets.all(16 * u),
                child: SizedBox(
                  width: 170 * u,
                  child: Row(
                    children: [
                      CustomPaint(
                        size: Size.square(34 * u),
                        painter: _SparklePainter(color: p.green, turn: t),
                      ),
                      SizedBox(width: 12 * u),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _line(context, 90 * u, height: 10, color: p.green.withValues(alpha: 0.85)),
                            _line(context, 110 * u),
                            _line(context, 70 * u),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              angle: -0.04 + float(5, 0.015),
            ),
          ],
        );
      },
    );
  }
}

class _SparklePainter extends CustomPainter {
  _SparklePainter({required this.color, required this.turn});
  final Color color;
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final pulse = 0.85 + 0.15 * math.sin(turn * 2 * math.pi * 2);
    canvas.drawPath(
      AuroraMarkPainter.sparklePath(c, r * pulse, turn: turn * 0.25),
      Paint()
        ..color = color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.35),
    );
    canvas.drawPath(AuroraMarkPainter.sparklePath(c, r * 0.8 * pulse, turn: turn * 0.25), Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_SparklePainter old) => old.turn != turn || old.color != color;
}

// ------------------------------------------------------------ 2. organise

class OrganiseArt extends StatelessWidget {
  const OrganiseArt({super.key, required this.offset, required this.page});
  final ValueListenable<double> offset;
  final int page;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    return _Stage(
      offset: offset,
      page: page,
      period: 8,
      builder: (context, t, d, s) {
        final u = s / 300;
        // The card's colour drifts green → blue → purple → green.
        final hues = [p.green, p.blue, p.purple, p.green];
        final seg = (t * 3).floor().clamp(0, 2);
        final cardHue = Color.lerp(hues[seg], hues[seg + 1], Curves.easeInOut.transform(t * 3 - seg))!;

        // Three orbs on a tilted ellipse; those "behind" the card draw first.
        final orbs = [
          for (var i = 0; i < 3; i++)
            () {
              final a = 2 * math.pi * (t + i / 3);
              return (
                color: [p.green, p.blue, p.purple][i],
                x: math.cos(a) * 0.82,
                y: math.sin(a) * 0.3 - 0.05,
                depth: math.sin(a),
              );
            }(),
        ];
        Widget orb(({Color color, double x, double y, double depth}) o) {
          final size = (30 + 10 * o.depth) * u;
          return _at(
            s,
            o.x + d * 0.6,
            o.y,
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  center: const Alignment(-0.35, -0.4),
                  colors: [Color.lerp(o.color, Colors.white, 0.45)!, o.color],
                ),
                boxShadow: [BoxShadow(color: o.color.withValues(alpha: 0.7), blurRadius: 18 * u)],
              ),
            ),
          );
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: Center(child: _glow(cardHue, s, alpha: 0.4))),
            for (final o in orbs.where((o) => o.depth < 0)) orb(o),
            // The note card with a live search highlight.
            _at(
              s,
              d * 0.3,
              0.05,
              GlassSurface(
                borderRadius: Radii.xlAll,
                padding: EdgeInsets.all(18 * u),
                child: DecoratedBox(
                  decoration: const BoxDecoration(),
                  child: SizedBox(
                    width: 150 * u,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: cardHue,
                                boxShadow: [BoxShadow(color: cardHue.withValues(alpha: 0.8), blurRadius: 10)],
                              ),
                            ),
                            SizedBox(width: 8 * u),
                            _line(context, 80 * u, height: 10, color: cardHue.withValues(alpha: 0.85)),
                          ],
                        ),
                        SizedBox(height: 10 * u),
                        Text.rich(
                          TextSpan(
                            style: text.bodySmall?.copyWith(color: p.textSecondary, height: 1.5),
                            children: [
                              const TextSpan(text: 'Northern lights trip — check the '),
                              TextSpan(
                                text: 'aurora',
                                style: TextStyle(
                                  color: p.textPrimary,
                                  backgroundColor: p.green.withValues(alpha: p.isDark ? 0.34 : 0.24),
                                ),
                              ),
                              const TextSpan(text: ' forecast.'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            for (final o in orbs.where((o) => o.depth >= 0)) orb(o),
            // Floating label chips.
            _at(s, -0.62 + d * 1.2, -0.78 + math.sin(2 * math.pi * t) * 0.03,
                const GlassChip(label: 'Ideas', tint: AuroraTint.green, showDot: true, selected: true)),
            _at(s, 0.66 + d * 1.5, 0.8 + math.cos(2 * math.pi * t) * 0.03,
                const GlassChip(label: 'Travel', tint: AuroraTint.purple, showDot: true)),
          ],
        );
      },
    );
  }
}

// ------------------------------------------------------------ 3. remind

class RemindArt extends StatelessWidget {
  const RemindArt({super.key, required this.offset, required this.page});
  final ValueListenable<double> offset;
  final int page;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    return _Stage(
      offset: offset,
      page: page,
      period: 3.2,
      builder: (context, t, d, s) {
        final u = s / 300;
        // The bell rings in a short burst, then rests.
        final ring = t < 0.35 ? math.sin(t / 0.35 * math.pi * 6) * (1 - t / 0.35) * 0.35 : 0.0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: CustomPaint(painter: _PulsePainter(t: t, colors: p.spectrum))),
            _at(
              s,
              d * 0.4,
              -0.12,
              GlassSurface(
                borderRadius: Radii.pillAll,
                blur: Blur.strong,
                tint: AuroraTint.blue,
                tintStrength: 0.22,
                child: SizedBox.square(
                  dimension: 118 * u,
                  child: Transform.rotate(
                    angle: ring,
                    alignment: const Alignment(0, -0.6),
                    child: Icon(Icons.notifications_active_rounded, size: 54 * u, color: p.textPrimary),
                  ),
                ),
              ),
            ),
            // The notification it sends.
            _at(
              s,
              d * 1.3,
              0.78 + math.sin(2 * math.pi * t) * 0.02,
              GlassSurface(
                borderRadius: Radii.lgAll,
                blur: Blur.strong,
                padding: EdgeInsets.fromLTRB(12 * u, 10 * u, 18 * u, 10 * u),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AuroraMark(size: 34 * u),
                    SizedBox(width: 10 * u),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Call the dentist', style: text.titleSmall),
                        Text('Tomorrow, 8:00 AM', style: text.bodySmall?.copyWith(color: p.textTertiary)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Rings of aurora light spreading from the bell.
class _PulsePainter extends CustomPainter {
  _PulsePainter({required this.t, required this.colors});
  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height * 0.44);
    final maxR = size.shortestSide * 0.5;
    for (var i = 0; i < 3; i++) {
      final k = (t + i / 3) % 1;
      final r = maxR * (0.3 + 0.7 * k);
      final alpha = (1 - k) * 0.55;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 + 6 * (1 - k)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
          ..color = colors[i].withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_PulsePainter old) => old.t != t;
}
