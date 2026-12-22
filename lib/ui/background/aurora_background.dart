import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';

/// The living aurora behind every screen.
///
/// Renders `shaders/aurora.frag`. If the GPU can't run the shader, it falls
/// back to drifting gradient orbs, so the app never shows a blank screen.
/// The animation stops when the system "remove animations" setting is on.
class AuroraBackground extends StatefulWidget {
  const AuroraBackground({super.key, required this.child, this.speed = 0.6, this.animate = true});

  final Widget child;

  /// False holds the aurora still (the "Living aurora" setting): no frames
  /// are drawn while nothing else moves, which saves battery.
  final bool animate;

  /// Multiplier on real time. Lower is calmer.
  final double speed;

  static Future<ui.FragmentProgram?>? _program;

  /// Starts loading the shader early (called from `main`).
  static Future<ui.FragmentProgram?> preload() {
    return _program ??= ui.FragmentProgram.fromAsset('shaders/aurora.frag')
        .then<ui.FragmentProgram?>((p) => p)
        .catchError((Object e) {
          debugPrint('Aurora shader unavailable, using fallback: $e');
          return null;
        });
  }

  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground>
    with SingleTickerProviderStateMixin {
  // Starts mid-way so the very first frame already looks composed.
  static const _startOffset = 42.0;

  late final Ticker _ticker;
  final _time = ValueNotifier<double>(_startOffset);
  ui.FragmentShader? _shader;
  Duration _lastElapsed = Duration.zero;
  double _accumulated = _startOffset;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    AuroraBackground.preload().then((program) {
      if (!mounted || program == null) return;
      setState(() => _shader = program.fragmentShader());
    });
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    _accumulated += dt * widget.speed;
    _time.value = _accumulated;
  }

  void _syncTicker() {
    final run = widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (!run && _ticker.isActive) {
      _ticker.stop();
    } else if (run && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  @override
  void didUpdateWidget(AuroraBackground old) {
    super.didUpdateWidget(old);
    if (old.animate != widget.animate) _syncTicker();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AuroraPalette.of(context);
    final painter = _shader != null
        ? _ShaderAuroraPainter(_shader!, palette, _time)
        : _FallbackAuroraPainter(palette, _time);
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: CustomPaint(painter: painter)),
        widget.child,
      ],
    );
  }
}

class _ShaderAuroraPainter extends CustomPainter {
  _ShaderAuroraPainter(this.shader, this.palette, this.time)
    : super(repaint: time);

  final ui.FragmentShader shader;
  final AuroraPalette palette;
  final ValueListenable<double> time;

  void _setColor(int index, Color c) {
    shader
      ..setFloat(index, c.r)
      ..setFloat(index + 1, c.g)
      ..setFloat(index + 2, c.b);
  }

  @override
  void paint(Canvas canvas, Size size) {
    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, time.value);
    _setColor(3, palette.background);
    _setColor(6, palette.green);
    _setColor(9, palette.blue);
    _setColor(12, palette.purple);
    shader
      ..setFloat(15, palette.isDark ? 1.0 : 0.0)
      ..setFloat(16, palette.auroraIntensity);
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_ShaderAuroraPainter old) =>
      old.palette != palette || old.shader != shader;
}

/// Gradient-orb aurora for devices that can't run the shader.
class _FallbackAuroraPainter extends CustomPainter {
  _FallbackAuroraPainter(this.palette, this.time) : super(repaint: time);

  final AuroraPalette palette;
  final ValueListenable<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.background);
    final alpha = palette.isDark ? 0.55 : 0.35;
    void orb(Color c, double x, double y, double r) {
      final center = Offset(size.width * x, size.height * y);
      final radius = size.longestSide * r;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = ui.Gradient.radial(center, radius, [
            c.withValues(alpha: alpha),
            c.withValues(alpha: 0),
          ]),
      );
    }

    orb(palette.green, 0.3 + 0.15 * math.sin(t * 0.3), 0.25, 0.55);
    orb(palette.blue, 0.1 + 0.1 * math.cos(t * 0.23), 0.08, 0.45);
    orb(palette.purple, 0.9 + 0.08 * math.sin(t * 0.27), 0.8, 0.55);
  }

  @override
  bool shouldRepaint(_FallbackAuroraPainter old) => old.palette != palette;
}
