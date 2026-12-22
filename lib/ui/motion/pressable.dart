import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Makes anything feel physical: it sinks a little when pressed and springs
/// back with a soft bounce when released, with a light haptic tick on tap.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.95,
    this.haptic = true,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool haptic;
  final String? semanticLabel;

  /// How far the nearest [Pressable] above [context] is pressed (0 resting,
  /// 1 held; it overshoots a little on release). Lets a button's glow or
  /// colour react to the press. Null outside a Pressable.
  static Animation<double>? pressOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_PressScope>()?.press;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressScope extends InheritedWidget {
  const _PressScope({required this.press, required super.child});
  final Animation<double> press;

  @override
  bool updateShouldNotify(_PressScope old) => old.press != press;
}

class _PressableState extends State<Pressable> with SingleTickerProviderStateMixin {
  static const _spring = SpringDescription(mass: 1, stiffness: 420, damping: 16);

  // 0 = resting, 1 = fully pressed. Unbounded so the spring can overshoot.
  late final AnimationController _c = AnimationController.unbounded(vsync: this);

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _down(TapDownDetails _) {
    _c.animateTo(1, duration: const Duration(milliseconds: 110), curve: Curves.easeOut);
  }

  void _release() {
    _c.animateWith(SpringSimulation(_spring, _c.value, 0, 0));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final s = 1 - (1 - widget.pressedScale) * _c.value;
        return Transform.scale(scale: s, child: child);
      },
      child: _PressScope(press: _c, child: widget.child),
    );
    if (!_enabled) return content;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      // An explicit label stands for the whole control; without one the
      // children's text is read instead.
      excludeSemantics: widget.semanticLabel != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _down,
        onTapUp: (_) => _release(),
        onTapCancel: _release,
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) HapticFeedback.lightImpact();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                _release();
                widget.onLongPress!();
              },
        child: content,
      ),
    );
  }
}
