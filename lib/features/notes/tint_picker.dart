import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/aurora_palette.dart';
import '../../core/theme/tokens.dart';
import '../../data/db/tables.dart';
import '../../ui/glass/glass_surface.dart';
import '../../ui/motion/pressable.dart';
import 'tint_x.dart';

/// Four glowing swatches: clear glass, green, blue, purple.
class TintPicker extends StatelessWidget {
  const TintPicker({super.key, required this.selected, required this.onChanged});

  final NoteTint? selected;
  final ValueChanged<NoteTint> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        for (final t in NoteTint.values)
          Pressable(
            pressedScale: 0.88,
            semanticLabel: t.label,
            onTap: () {
              HapticFeedback.selectionClick();
              onChanged(t);
            },
            child: Column(
              children: [
                AnimatedContainer(
                  duration: Motion.base,
                  curve: Motion.overshoot,
                  padding: EdgeInsets.all(t == selected ? 4 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: t == selected ? (t == NoteTint.none ? p.textPrimary : p.tint(t.aurora)) : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: _Swatch(tint: t, selected: t == selected),
                ),
                const SizedBox(height: Space.sm),
                Text(t.label, style: text.labelMedium?.copyWith(color: t == selected ? p.textPrimary : p.textSecondary)),
              ],
            ),
          ),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.tint, required this.selected});

  final NoteTint tint;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final p = AuroraPalette.of(context);
    const size = 50.0;
    if (tint == NoteTint.none) {
      return GlassSurface(
        borderRadius: Radii.pillAll,
        blur: Blur.none,
        elevated: false,
        child: SizedBox.square(
          dimension: size,
          child: Icon(selected ? Icons.check_rounded : Icons.blur_on_rounded, color: p.textSecondary, size: 22),
        ),
      );
    }
    final c = p.tint(tint.aurora);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-0.35, -0.4),
          colors: [Color.lerp(c, Colors.white, 0.35)!, c],
        ),
        boxShadow: [BoxShadow(color: c.withValues(alpha: selected ? 0.7 : 0.4), blurRadius: selected ? 20 : 12)],
      ),
      child: AnimatedSwitcher(
        duration: Motion.fast,
        transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
        child: selected
            ? const Icon(Icons.check_rounded, key: ValueKey(1), color: Colors.white, size: 24)
            : const SizedBox.shrink(key: ValueKey(0)),
      ),
    );
  }
}
