import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';

/// A floating aurora orb with a short message, for empty views.
class EmptyState extends StatefulWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message});

  final IconData icon;
  final String title;
  final String message;

  @override
  State<EmptyState> createState() => _EmptyStateState();
}

class _EmptyStateState extends State<EmptyState> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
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
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.xxl, Space.xxl, Space.xxl, 0),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _c,
            builder: (context, child) {
              final t = _c.value * 2 * math.pi;
              return Transform.translate(
                offset: Offset(0, math.sin(t) * 6),
                child: SizedBox.square(
                  dimension: 120,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // Soft halo.
                      Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [p.blue.withValues(alpha: 0.32), p.purple.withValues(alpha: 0.12), Colors.transparent],
                            stops: const [0, 0.55, 1],
                          ),
                        ),
                      ),
                      // Turning aurora ring.
                      Transform.rotate(
                        angle: t,
                        child: Container(
                          width: 82,
                          height: 82,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: SweepGradient(colors: [...p.spectrum, p.spectrum.first]),
                          ),
                        ),
                      ),
                      child!,
                    ],
                  ),
                ),
              );
            },
            child: Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(shape: BoxShape.circle, color: p.background.withValues(alpha: 0.82)),
              child: Icon(widget.icon, size: 32, color: p.textPrimary),
            ),
          ),
          const SizedBox(height: Space.lg),
          Text(widget.title, textAlign: TextAlign.center, style: text.titleLarge),
          const SizedBox(height: Space.sm),
          Text(widget.message, textAlign: TextAlign.center, style: text.bodyMedium),
        ],
      ),
    );
  }
}
