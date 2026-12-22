import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/settings/theme_controller.dart';
import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';

/// Theme switch with an "aurora sweep": the new theme grows out of the
/// spot you tapped as a circle, edged by a glowing green-blue-purple ring.
///
/// How: snapshot the current frame, switch the theme underneath, then paint
/// the snapshot on top with a widening hole in it.
class AuroraThemeSweep extends ConsumerStatefulWidget {
  const AuroraThemeSweep({super.key, required this.child});

  final Widget child;

  static AuroraThemeSweepState of(BuildContext context) {
    final state = context.findAncestorStateOfType<AuroraThemeSweepState>();
    assert(state != null, 'No AuroraThemeSweep above this context');
    return state!;
  }

  /// Centre of [context]'s widget in global coordinates.
  static Offset originOf(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return Offset.zero;
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  @override
  ConsumerState<AuroraThemeSweep> createState() => AuroraThemeSweepState();
}

class AuroraThemeSweepState extends ConsumerState<AuroraThemeSweep>
    with SingleTickerProviderStateMixin {
  final _boundaryKey = GlobalKey();
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.sweep);
  late final CurvedAnimation _curve = CurvedAnimation(parent: _c, curve: Motion.sweepCurve);
  ui.Image? _snapshot;
  Offset _origin = Offset.zero;
  List<Color> _ringColors = const [];

  bool get isSweeping => _snapshot != null;

  /// Flips between light and dark, starting from [origin] (global).
  Future<void> toggle(Offset origin) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return switchTo(isDark ? ThemeMode.light : ThemeMode.dark, origin);
  }

  Future<void> switchTo(ThemeMode mode, Offset origin) async {
    if (isSweeping) return;
    final controller = ref.read(themeModeProvider.notifier);
    if (ref.read(themeModeProvider) == mode) return;

    final currentBrightness = Theme.of(context).brightness;
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final nextBrightness = switch (mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => platformBrightness,
    };

    // Nothing visible changes (e.g. dark -> system while system is dark).
    if (nextBrightness == currentBrightness || MediaQuery.disableAnimationsOf(context)) {
      controller.set(mode);
      return;
    }

    final boundary = _boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) {
      controller.set(mode);
      return;
    }

    HapticFeedback.selectionClick();
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final image = await boundary.toImage(pixelRatio: dpr);
    if (!mounted) {
      image.dispose();
      return;
    }

    final box = context.findRenderObject() as RenderBox;
    final next = nextBrightness == Brightness.dark ? AuroraPalette.dark : AuroraPalette.light;
    setState(() {
      _snapshot = image;
      _origin = box.globalToLocal(origin);
      _ringColors = next.spectrum;
    });
    controller.set(mode);

    await _c.forward(from: 0);
    if (!mounted) return;
    setState(() {
      _snapshot?.dispose();
      _snapshot = null;
    });
  }

  @override
  void dispose() {
    _curve.dispose();
    _c.dispose();
    _snapshot?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(key: _boundaryKey, child: widget.child),
        if (_snapshot != null)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SweepPainter(
                  image: _snapshot!,
                  origin: _origin,
                  progress: _curve,
                  ringColors: _ringColors,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SweepPainter extends CustomPainter {
  _SweepPainter({
    required this.image,
    required this.origin,
    required this.progress,
    required this.ringColors,
  }) : super(repaint: progress);

  final ui.Image image;
  final Offset origin;
  final Animation<double> progress;
  final List<Color> ringColors;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    final corners = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];
    final maxR = corners.map((c) => (c - origin).distance).reduce(math.max) + 40;
    final r = maxR * t;

    // Old theme, with a growing hole showing the new theme beneath.
    final hole = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addOval(Rect.fromCircle(center: origin, radius: r));
    canvas.save();
    canvas.clipPath(hole);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();

    // Aurora ring riding the edge. Fades out as it reaches the corners.
    if (r <= 0 || ringColors.isEmpty) return;
    final fade = (1 - t).clamp(0.0, 1.0);
    final opacity = math.min(1.0, t * 6) * math.pow(fade, 0.6).toDouble();
    final sweep = SweepGradient(
      colors: [...ringColors, ringColors.first]
          .map((c) => c.withValues(alpha: opacity))
          .toList(),
      transform: GradientRotation(t * math.pi * 1.5),
    ).createShader(Rect.fromCircle(center: origin, radius: r));

    canvas.drawCircle(
      origin,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26
        ..shader = sweep
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawCircle(
      origin,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..shader = sweep,
    );
  }

  @override
  bool shouldRepaint(_SweepPainter old) => old.image != image || old.origin != origin;
}
