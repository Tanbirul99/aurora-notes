import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../motion/pressable.dart';
import 'glass_button.dart';

/// The "new note" button: a luminous blue tile wrapped in a slowly turning
/// green-blue-purple aurora halo.
class GlassFab extends StatefulWidget {
  const GlassFab({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.icon = Icons.add_rounded,
    this.size = 64,
    this.tooltip = 'New note',
  });

  final VoidCallback onPressed;

  /// Optional second action (hold), e.g. "new checklist".
  final VoidCallback? onLongPress;
  final IconData icon;
  final double size;
  final String tooltip;

  @override
  State<GlassFab> createState() => _GlassFabState();
}

class _GlassFabState extends State<GlassFab> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _spin.stop();
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  /// True briefly after a long press: the + becomes a checklist icon.
  bool _morphed = false;

  void _longPress() {
    final action = widget.onLongPress;
    if (action == null) return;
    setState(() => _morphed = true);
    Future.delayed(const Duration(milliseconds: 220), action);
    Future.delayed(const Duration(milliseconds: 1100), () {
      if (mounted) setState(() => _morphed = false);
    });
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final s = widget.size;
    final radius = BorderRadius.circular(s * 0.34);
    final haloRadius = BorderRadius.circular(s * 0.34 + 4);

    return Pressable(
      onTap: widget.onPressed,
      onLongPress: widget.onLongPress == null ? null : _longPress,
      pressedScale: 0.9,
      semanticLabel: widget.tooltip,
      child: SizedBox.square(
        dimension: s + 24,
        child: AnimatedBuilder(
          animation: _spin,
          builder: (context, child) {
            final sweep = SweepGradient(
              colors: [p.green, p.blue, p.purple, p.green],
              transform: GradientRotation(_spin.value * 2 * math.pi),
            );
            final press = (Pressable.pressOf(context)?.value ?? 0).clamp(0.0, 1.2);
            return Stack(
              alignment: Alignment.center,
              children: [
                // Soft glow halo; it swells while pressed.
                ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 10 + 6 * press, sigmaY: 10 + 6 * press),
                  child: Container(
                    width: s + 6 + 10 * press,
                    height: s + 6 + 10 * press,
                    decoration: BoxDecoration(
                      borderRadius: haloRadius,
                      gradient: sweep,
                    ),
                  ),
                ),
                // Crisp aurora rim.
                Container(
                  width: s + 5,
                  height: s + 5,
                  decoration: BoxDecoration(borderRadius: haloRadius, gradient: sweep),
                ),
                child!,
              ],
            );
          },
          child: PressGlow(
            radius: radius,
            child: SizedBox.square(
              dimension: s,
              child: Builder(
                builder: (context) {
                  final press = Pressable.pressOf(context) ?? const AlwaysStoppedAnimation(0.0);
                  return AnimatedBuilder(
                    animation: press,
                    builder: (context, child) => Transform.rotate(
                      angle: press.value.clamp(0.0, 1.2) * math.pi / 4,
                      child: child,
                    ),
                    child: AnimatedSwitcher(
                      duration: Motion.base,
                      switchInCurve: Motion.overshoot,
                      transitionBuilder: (child, a) => RotationTransition(
                        turns: Tween(begin: -0.25, end: 0.0).animate(a),
                        child: ScaleTransition(scale: a, child: child),
                      ),
                      child: Icon(
                        _morphed ? Icons.checklist_rounded : widget.icon,
                        key: ValueKey(_morphed),
                        color: p.onBlue,
                        size: s * 0.46,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
